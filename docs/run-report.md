# Aegis: the run on record

Generated 2026-12-16 19:06 UTC by `factory report` from the sessions' records, the verifications' evidence and the port's state in `/home/francesco/Desktop/oniro/oniro_apps/aegis-OH`. Every figure is read from a record; what no record holds is listed at the end. Times are UTC.

## Sessions (1)

**$0.86; 1 h 56 min of work, and 14 s of a turn still running; 497 model call(s), and 125 by sub-agents.**

| Session | Started | Worked | Model calls | Sub-agents | Cost | In the model | In tools | Lines |
|---|---|---|---|---|---|---|---|---|
| cfJIGrxk | 2026-12-16 14:44 | 1 h 56 min in 33 turn(s), 14 s running | 497 | 3 (125 calls) | $0.86 | 2 h 15 min | 1 h 10 min | +0 −0 |

| Model | Calls | Read from cache | Written to cache | Input | Output | Cost |
|---|---|---|---|---|---|---|
| openrouter/deepseek/deepseek-v4.1-flash | 622 | 187.8 M | 0 | 1.23 M | 546 k | $0.86 |

Cost, tokens and the time in the model and in tools are OpenCode's own account of each session, sub-agents included. Calls are counted from the sessions' records, each reply once. "Worked" is the turns the harness timed: the time the agent waited for a person is not in it. Of an OpenCode session, the reasoning tokens are counted with the output.

## Verifications (36)

**9 whole, 17 of some flows, 9 of the unit tests alone, 1 that did not finish; 3 h 14 min on the device.**

| Run | Kind | Result | Time | Failed | Score |
|---|---|---|---|---|---|
| 20261216-152238 | whole | FAILED | 4 min | 15 | 0.147 |
| 20261216-152713 | some flows | FAILED | 1 min | 1 |  |
| 20261216-152951 | unit tests | FAILED | 1 min | 1 |  |
| 20261216-153052 | some flows | FAILED | 1 min | 1 |  |
| 20261216-153240 | some flows | FAILED | 1 min | 1 |  |
| 20261216-153356 | unit tests | FAILED | 1 min | 1 |  |
| 20261216-153446 | unit tests | FAILED | 1 min | 1 |  |
| 20261216-153546 | unit tests | FAILED | 1 min | 1 |  |
| 20261216-153711 | unit tests | FAILED | 1 min | 1 |  |
| 20261216-153902 | unit tests | FAILED | 1 min | 1 |  |
| 20261216-154006 | some flows | nothing failed | 1 min | 0 |  |
| 20261216-154135 | unit tests | FAILED | 1 min | 1 |  |
| 20261216-154225 | unit tests | FAILED | 30 s | 1 |  |
| 20261216-154316 | unit tests | nothing failed | 30 s | 0 |  |
| 20261216-154351 | whole | FAILED | 5 min | 14 | 0.369 |
| 20261216-155010 | some flows | nothing failed | 5 min | 0 |  |
| 20261216-155506 | whole | FAILED | 12 min | 4 | 0.595 |
| 20261216-160818 | some flows | FAILED | 7 min | 4 |  |
| 20261216-161521 | some flows | FAILED | 7 min | 4 |  |
| 20261216-162329 | some flows | FAILED | 7 min | 4 |  |
| 20261216-163102 | some flows | FAILED | 5 min | 1 |  |
| 20261216-163643 | some flows | nothing failed | 5 min | 0 |  |
| 20261216-164244 | whole (14 of 15 flows replayed) | FAILED | 11 min | 2 | 0.719 |
| 20261216-165518 | some flows | FAILED | 6 min | 1 |  |
| 20261216-170322 | some flows | nothing failed | 5 min | 0 |  |
| 20261216-170859 | whole | nothing failed | 11 min | 0 | 0.745 |
| 20261216-172122 | some flows | nothing failed | 10 min | 0 |  |
| 20261216-173214 | some flows | nothing failed | 10 min | 0 |  |
| 20261216-174244 | did not finish | ? | ? | ? |  |
| 20261216-174428 | whole | FAILED | 5 min | 13 | 0.371 |
| 20261216-175002 | some flows | nothing failed | 10 min | 0 |  |
| 20261216-180037 | whole | nothing failed | 13 min | 0 | 0.755 |
| 20261216-181628 | some flows | nothing failed | 11 min | 0 |  |
| 20261216-182834 | some flows | nothing failed | 11 min | 0 |  |
| 20261216-183939 | whole | nothing failed | 13 min | 0 | 0.757 |
| 20261216-185418 | whole | nothing failed | 12 min | 0 | 0.761 |

Now: green: verified 2026-12-16T18:54:18.134Z: nothing failed

## Result

- Score of the last whole verification (2026-12-16 18:54): deterministic 0.761 (M1 0.75, M2 1.00, M3 1.00, M4 1.00, M5 0.22, M6 n/a, M7 0.39), as that run recorded it.
- Quality: Q 0.965 (identity 1.00, strings 1.00, style 1.00, dark 1.00, contrast 1.00, labels 0.67, tests n/a, size 1.00, visual n/a).
- Unit tests: 13 of 13 cases passed in 3 suite(s).
- Scope: 2 of 25 features in scope verified, 3 in part (84 of 91 parts not accounted for) (20 with no F-point yet); 4 later, 1 never.

## Questions to the developer (4)

2 answered, 2 open (the work went on with each default); the agent stopped to wait for 0.

- **Q1** (answered): The recording of the original ends at s04: the app asks to sign in: sign in on the device with the account made for this port, up to the first screen behind it. A person can do that step on the device… Answer: done: 16 state(s) recorded after it.
- **Q2** (answered): The recording of the original ends at s05: the app asks to sign in: sign in on the device with the account made for this port, up to the first screen behind it. A person can do that step on the device… Answer: done: 16 state(s) recorded after it.
- **Q3** (open): The recording of the original ends at s10: the system asks for a permission ("Allow Aegis to take pictures and record video?"): grant it on the device, as a user would. A person can do that step on th… Meanwhile: what is behind that screen is not recorded: its screens are built from the original's code alone, with no picture to compare them to.
- **Q4** (open): The recording of the original ends at s21: the app asks to sign in: sign in on the device with the account made for this port, up to the first screen behind it. A person can do that step on the device… Meanwhile: what is behind that screen is not recorded: its screens are built from the original's code alone, with no picture to compare them to.

## The vision judge

3 session(s), $0.56 (not part of the sessions' cost above).

## Not on record

- The time of 1 verification(s) that left no record (stopped, or ended before the walk): 20261216-174244.
- How long the agent waited for something (a build, a walk, a person): the sessions record the time in the model and in tools, not what a tool call waited for.

---

## The session's own account

### Where it stands

**Slice 1 is built, verified on the phone and committed**: the intro wizard, the password lock, the
entry list with its live codes, and adding, editing and acting on accounts by hand, on the Aegis
vault format (scrypt + AES-256-GCM) with the OTP algorithms, proven by unit tests against the RFC
vectors and the original's own test vaults. Slice 2 (the settings, export/import, backups), slice 3
(camera, groups, icons, search) and slice 4 (biometrics, appearance) are scoped, with their rows and
reasons on `factory scope`, and are not built.

### The vision judge

All three allowed sessions were spent on the list ($0.30 for the four pages first, then $0.13 twice on
the EntryList). It found, and this is what was done with each:

- **V1 (blocker), a long issuer running into the refresh icon** — fixed (the issuer is bounded and the
  account name truncates first).
- **V2/V5/V7 (major), the list looking clipped above the bottom edge** — partly fixed (the bottom
  padding clears the add button) and partly left: a still frame of a list whose content is shorter
  than the screen shows the empty strip below the last card, which is the list filling its box, not a
  clipped container. With the banner made compact the rows fit on the screen again.
- **V3 (major), the missing "Changes are not backed up" bar and sort action** — fixed (both were built,
  the bar's condition is honest: nothing is backed up until the backups slice exists).
- **V4/V6 (major), in selection mode the boxes disagreed with the count and the cards were untinted** —
  fixed (the selection mark is display-only, the row's own touch decides, select-all builds its list
  plainly).
- **V8 (major), the banner too tall** — fixed (one line, as the original's bar is).
- **V9 (minor), the longest account name truncated in selection mode** — reduced (the refresh icon's
  space is not reserved while selecting); a very long name can still ellipsise.

### What was done

Aegis Authenticator v3.4.3 was recorded on an Android emulator (two passes: the fresh intro, and a
deep pass with the original's own test vault loaded), scoped into 30 rows (25 in scope, 4 later, 1
never), look-derived, and ported as far as **slice 1**: the intro wizard, the password lock, the
entry list with its live codes, and adding/editing/acting on accounts by hand — with the vault file
format, the OTP algorithms and scrypt written and unit-tested against the original's own vaults and
the RFC vectors, and every route and F-point replayed green on the phone.

### What cost the most

1. **The recording, before a single line of the port existed.** The factory's static analyzer read
   Aegis' `applicationId "${packageName}"` (a Groovy variable) as the literal `${packageName}`, so
   `factory capture` ran `pm clear ${packageName}` and `am start -n ${packageName}/.ui.MainActivity`
   and recorded **the launcher**, twice, with no error to say why (`[capture] 0 state(s) of the app
   added` reads like success). Finding that cost an hour of my own calls. (Worked around with a
   byte-identical checkout copy whose `build.gradle` spells the package out.)
2. **Scrypt in ArkTS.** `cryptoFramework` has no scrypt, so it had to be written here; on the debug
   HAP this runtime is ~180× slower than node's JIT for that loop — 22 s for one unlock at Aegis'
   parameters, which the system answered by killing the app (`APP_INPUT_BLOCK`). Four rounds of
   optimization (no per-call allocation, unrolled Salsa rounds with the rotations inlined, BlockMix
   in locals, buffers rotated instead of copied) and a task pool worker brought it to ~9 s. Every
   round was a verify cycle (≈5 min each because the seed re-runs).
3. **The seed is the tax on every verify.** It types the original's seven accounts by hand and takes
   ~215 s; any single-flow check pays it. Twelve verification runs × ~4-5 min = an hour of wall time.
4. **The touch/selection bug.** The list's ticker put the current time into the `Repeat` key, so every
   row was rebuilt every second; under the walker's long press the stale handlers of several rows
   fired (four row taps in a second, on two different rows), the selection was built and torn down
   before its action could be tapped, and the log showed one row copying another's code. Three
   instrumented runs to see it.

### What the factory said least, or got wrong

- **`factory capture` records nothing, quietly, when the static model's package name is wrong.** The
  only sign is `0 state(s) … added`, which reads like a completed pass.
- **`packages/factory-android/src/capture.ts:208`** prints `traversing ${packageName} from …` — a
  `${pkg}` template in a string that is not one; the log line lies about which app is being recorded.
- **The traversal's sample text is not a flag.** The intro's password had to become `test` by
  rewriting `input text` inside a wrapper `adb`, which is the kind of workaround a `--sample-text`
  would have removed.
- **One `uiautomator dump` failure aborts a whole recording**, and any screen that ticks (every 2FA
  app's list, a clock, a progress bar) makes dumps fail ~25 % of the time. The recording only exists
  because the same wrapper retries the dump.
- **`--continue` cannot get past a password-protected vault** (`reach()` restarts the app, which then
  shows the lock), and nothing says so; the deep recording had to use a *plain* vault, which is a
  deliberate difference from the app's own security setup and had to be written down for the reader.
- **Nothing warns that the debug HAP is ~100× slower than node for a numeric loop.** A line in the
  scaffold guide ("a heavy computation goes in a task pool, and measure it before you build on it")
  would have saved the biggest single detour here.
- **The spec's `mustShow` is checked with the app's data cleared**, so a list screen that shows an
  empty state rather than the list cannot name the list's id — the failure is `must_show_missing … id
  must show id=entry_list`, which reads like the screen is wrong rather than the check being about
  the empty app.
- **The kit's `IconButton` does `.accessibilityText(this.label as string)`** — a `Resource` cast to a
  string, which is not a label — so every icon-only button in the app is reported as unlabelled
  (`#editor_close` on EntryEditor, a Stack on Unlock). The kit cannot be taken by a port, so the
  finding is unfixable from here.
- **There is no `timeoutMs` (or accepted `wait` timeout) on a spec step**, so an operation that
  legitimately takes longer than the walker's 10 s default (a real scrypt unlock) can only pass by
  being made fast enough — the wrong pressure for a security parameter.

### What I would change in them first

1. Resolve `def name = "…"` variables in `applicationId`/`namespace` (a dozen lines in
   `analyzer`/`static.ts`), and **fail loudly** when a capture records zero states of the app.
2. Retry `uiautomator dump` a few times inside the traversal, and add `--sample-text`.
3. Say, in the scaffold guide, that heavy CPU work must go in a task pool on this runtime, with the
   measured factor.
4. Let a spec step carry a timeout (and say the 10 s default prominently), so a slow-but-correct
   operation is not forced to be fast.
5. Fix `accessibilityText` in the kit (`$r(...)` kept as a Resource), since no port can.
