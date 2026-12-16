/**
 * The factory's hooks for OpenCode (docs/port-loop.md, gate ownership), written into a port by
 * `factory init --agent opencode` as `.opencode/plugins/factory-guard.js`. It asks the same rulings Claude Code's
 * hooks ask, of the same command (`.factory/bin/factory-hook`, which answers with its exit code: 2 refuses, with
 * the reason on stderr):
 *
 * - before a shell command or a write (`shell`, `write`, `edit`, `patch`, and any other tool that asks for the
 *   permission to edit), in a sub-agent's session as well: a refusal fails the call, with the reason as its error.
 *   The hook is told whether the call is a sub-agent's and how many sub-agents of the session are at work: a
 *   session that polls for them, or for a verification it started, is refused its third call that only waits;
 * - when a session's turn ends: a session that may not stop yet is sent the reason and works on. A sub-agent's
 *   session is not asked, and neither is a turn that failed or that a person interrupted.
 *
 * A turn that ends while a sub-agent of the session is at work is a wait, not a stop: OpenCode runs sub-agents in
 * the background and wakes the session with each one's report. Such a turn is not ruled on. The turn that ends
 * with none at work is, so a session that stops over its sub-agents' heads is told when the last one reports.
 *
 * OpenCode waits for no plugin when a turn ends, and `opencode run` leaves within milliseconds of it, while the
 * ruling takes a second. So the ruling is asked ahead (`stop-check`: what a stop would be told now) each time the
 * session is about to call its model, and the model's response is held until the ruling is in: it is then at hand
 * when the call turns out to be the turn's last. A call that takes longer than the ruling, as nearly all do, is
 * not held at all. A turn that a tool of a sub-agent ran into during its last call is ruled on late.
 *
 * The reason is sent as a synthetic message, not a prompt: it is the harness's word, and never reads as something
 * the developer typed (`factory relay` checks an answer against what they did type).
 *
 * OpenCode's events reach every plugin of its server, whatever project a session belongs to: only the sessions
 * started in this project's directory are ruled on. Written for OpenCode 2.5 (the V2 plugin API). A hook that
 * fails lets the call through: it must not take the session down.
 */
import { Plugin } from "@opencode/plugin"
import { spawn } from "node:child_process"
import { existsSync } from "node:fs"
import * as path from "node:path"

/** Run the hook with its JSON on stdin. Resolves to its exit code and what it wrote to stderr; never rejects. */
function ask(hook, event, projectDir, input, timeoutMs) {
  return new Promise((resolve) => {
    let err = ""
    let done = false
    const finish = (code) => { if (!done) { done = true; resolve({ code, err: err.trim() }) } }
    try {
      const child = spawn(hook, [event, "--project", projectDir], { cwd: projectDir, stdio: ["pipe", "ignore", "pipe"] })
      const timer = setTimeout(() => { child.kill(); finish(0) }, timeoutMs)
      child.stderr.on("data", (d) => { err += String(d) })
      child.on("error", () => { clearTimeout(timer); finish(0) })
      child.on("close", (code) => { clearTimeout(timer); finish(code ?? 0) })
      child.stdin.on("error", () => {})
      child.stdin.end(JSON.stringify(input))
    } catch { finish(0) }
  })
}

const WRITES = new Set(["shell", "write", "edit", "patch"])

export default Plugin.define({
  id: "factory.guard",
  async setup(ctx) {
    const projectDir = ctx.location.directory
    const hook = path.join(projectDir, ".factory", "bin", "factory-hook")
    if (!existsSync(hook)) return
    const base = (sessionID) => ({ cwd: projectDir, harness: "opencode", transcript_path: `opencode:${sessionID}` })

    // A session, once known: whether it was started in this project, and the session that started it where it is a
    // sub-agent's.
    const sessions = new Map()
    const note = (sessionID, directory, parentID) => {
      const s = { ours: !directory || path.resolve(directory) === path.resolve(projectDir), child: !!parentID, parent: parentID || undefined }
      sessions.set(sessionID, s)
      return s
    }
    const known = async (sessionID) => {
      if (sessions.has(sessionID)) return sessions.get(sessionID)
      try { const info = await ctx.session.get({ sessionID }); return note(sessionID, info?.location?.directory, info?.parentID) } catch { return { ours: true, child: false } }
    }

    // What a stop would be told, asked ahead. An answer holds until a tool runs (the project may have changed), and
    // is asked again before a model call unless it came in the last seconds (the call a reminder starts): what a
    // developer answers, or a verification run elsewhere, is then seen by the next call at the latest.
    const REUSE_MS = 5_000
    const ahead = { answer: undefined, at: 0, stale: true, asking: undefined }
    const settle = (asking) => {
      ahead.asking = asking
      ahead.stale = false
      asking.then((r) => { if (ahead.asking === asking) { ahead.answer = r; ahead.at = Date.now(); ahead.asking = undefined } })
      return asking
    }
    const askAhead = () => settle(ask(hook, "stop-check", projectDir, { cwd: projectDir, harness: "opencode" }, 60_000))
    const atHand = () => !ahead.stale && !ahead.asking && !!ahead.answer
    const underWay = () => !!ahead.asking && !ahead.stale
    const leads = async (sessionID) => { const s = await known(sessionID); return s.ours && !s.child }

    // The sub-agents at work: from the start of a sub-agent's turn to its end, however it ends.
    const working = new Set()
    const atWork = (sessionID) => {
      let count = 0
      for (const id of working) {
        for (let up = sessions.get(id)?.parent, n = 0; up && n < 16; up = sessions.get(up)?.parent, n++) if (up === sessionID) { count++; break }
      }
      return count
    }
    const waitsFor = (sessionID) => atWork(sessionID) > 0

    await ctx.tool.hook("execute.before", async (event) => {
      const s = await known(event.sessionID)
      if (!s.ours) return
      ahead.stale = true
      if (!WRITES.has(event.tool) && event.info?.options?.permission !== "edit") return
      const r = await ask(hook, "pre-tool", projectDir, { ...base(event.sessionID), tool_name: event.tool, tool_input: event.input ?? {}, subagent: !!s.child, waiting: s.child ? 0 : atWork(event.sessionID) }, 30_000)
      if (r.code === 2) throw new Error(r.err || "refused by the factory's guard")
    })
    // Before a model call of the session that leads: ask, unless the answer at hand still holds.
    await ctx.session.hook("context", async (event) => {
      if ((await leads(event.sessionID)) && !underWay() && !(atHand() && Date.now() - ahead.at < REUSE_MS)) askAhead()
    })
    // Its response waits for the answer.
    await ctx.session.hook("http.response", async (event) => {
      if (event.kind !== "primary" || !ahead.asking || !(await leads(event.sessionID))) return
      await ahead.asking
    })

    const remind = (sessionID, r) => {
      if (r.code !== 2 || !r.err) return
      // The reminder is counted where the ruling is kept (after three on the same state a stop is let through); the
      // count answers what the next stop would be told.
      settle(ask(hook, "stop-count", projectDir, base(sessionID), 60_000))
      ctx.session.synthetic({ sessionID, text: r.err }).catch(() => {})
    }

    const controller = new AbortController()
    ;(async () => {
      try {
        for await (const event of ctx.event.subscribe({ signal: controller.signal })) {
          const type = event.type
          if (type !== "session.created" && !type.startsWith("session.execution.")) continue
          const sessionID = event.data?.sessionID
          if (!sessionID) continue
          if (type === "session.created") { note(sessionID, event.data.location?.directory ?? event.location?.directory, event.data.parentID); continue }
          const s = sessions.get(sessionID) ?? (await known(sessionID))
          if (s.child) { if (type === "session.execution.started") working.add(sessionID); else working.delete(sessionID); continue }
          if (type !== "session.execution.succeeded" || !s.ours || waitsFor(sessionID)) continue
          if (atHand()) remind(sessionID, ahead.answer)
          else void (underWay() ? ahead.asking : askAhead()).then((r) => remind(sessionID, r))
        }
      } catch { /* the plugin was unloaded */ }
    })()
    return () => controller.abort()
  },
})
