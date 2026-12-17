---
name: port-loop
description: Port an Android app to OpenHarmony on your own with the app factory's commands (capture, scope, look, verify, review, ask), asking the developer only where the answer is worth their time. Use when working in a project that has a `.factory/` directory, or when asked to port an Android app, continue a port, add a slice of features to one, or fix what its review found.
---

# Porting on your own, and asking when it is worth it

You take the port from the original to an app that verifies on a device: you record the original, decide what is
built and in which order, build it, verify it, have it judged beside the original, and fix what is found. No step
needs a developer's approval. Where their answer is worth their time, you ask and go on with a default.

Run every command from the project's root as `.factory/bin/factory <command>` (below: `factory`). The port's state
is in `.factory/` and only these commands write it, except `appspec.json` (the spec, yours to write) and
`brief.md` (standing notes). For the app's code itself (writing, building, running, debugging) use the skill
`ohos-app-dev`, which is beside this one.

## Before anything else

```
factory decisions        # what the developer decided: holds for every run, never ask it again
factory questions        # answers not taken up yet (do them first), and what is open with what holds meanwhile
factory scope            # the features: in, later, never, who placed each and why; how complete the port is
factory review notes     # what the developer said must be fixed
```

An answer listed as **not taken up** is the developer's word, which the port does not follow yet: do what it says
(place the rows again, change the code), then `factory questions --took <id>`.

## The loop

1. **Record the original.** `factory capture --repo <android checkout> --apk <file> --android-serial <serial>`.
   Where only a person gets further (a sign-in, a code sent to a phone, a permission, a list that is empty until
   something is added) it says where it ended, leaves the original open on that screen and records a question.
   With a developer at hand this is the one place where waiting is usually right, since every screen behind a
   sign-in is otherwise built from the code and compared with nothing: say what you need,
   `factory questions --wait <id>`, and stop; after their step, `factory capture --continue --did "<what they
   did>"`. With nobody there, go on.

   What you were not given, you can get yourself. The checkout: clone the original beside the project, not
   inside it. The APK: the build of the release you cloned (the project's releases, F-Droid), so that what you
   read and what you record are one version, which you name when you report. A device: one that is connected
   (`adb devices`), or an Android emulator of this machine that you start (`emulator -list-avds`) and stop when
   the port is done. Which device is right depends on the app:
   - A person can only act on a device they can see. Where the recording will need them (a sign-in, a code),
     start the emulator with its window, or record on a phone they hold.
   - An emulator lacks what some apps live on (a camera, NFC, Bluetooth, a SIM, Google's services, real
     sensors). An original that needs one of these to show its screens takes a physical phone: ask for one.
   - A recording installs the APK and starts from the app's empty data. On a phone where the app is in use,
     that is a person's data: ask before you record there.

   Read the lines the recording prints as `NOTE:`. They say what in the pictures is the device's or the
   recording's doing and not the app's. Where screens are noted as dark and are not dark by themselves (a
   camera, a picture), say so and ask before you build against those pictures.
2. **Scope.** `factory scope seed --repo <checkout>` reads the original into seeds. Place one row per feature a
   user would name, each covering its seeds (`factory scope propose --title … --in|--later|--never --why … --ref …`,
   or `--from rows.json`), and dismiss only seeds that are no feature (`factory scope dismiss <seed> --why …`).
   Every row stands as you place it, with your reason on it:
   - `--in --slice <n>`: built in that slice. The app's main purpose is in the first slice.
   - `--later`: in no slice yet. It stays in the list and in the completeness line.
   - `--never`: with `--lacks "<what the SDK does not have>"` when the platform cannot carry it, and `--alt` for
     each other way there was. Without `--lacks` it is a preference of yours, which a developer may see
     otherwise.

   `factory scope check` must pass before a slice is built: every seed is in a row or dismissed.

   A row that covers several things of the original (a settings screen's settings, a menu's entries) has them
   as its **parts**, which `factory scope` lists. It counts as verified only when every part is proven by an
   F-point that names it in `parts`, or left out with the reason
   (`factory scope without <row> <part>… --why "…"`). One flow that opens the settings screen proves none of
   its settings.
3. **The look.** `factory look derive --repo <checkout>` proposes the original's type sizes, side padding, radii
   and icon size. Build the screens that carry the look first and have them judged beside the original before
   the rest. What is off there is corrected once, in the theme: `factory look correct <token> <value> --why "…"`.
   A value the developer set holds over yours.
4. **Build a slice.** `factory scope brief --slice <n>` is what to build and what not to. Write the spec first,
   then the code it describes:
   - `factory spec guide`: how `.factory/appspec.json` is written and how the walker reads it. Read it before
     your first spec.
   - One F-point per behaviour of the slice, with the `feature` of the row it proves (a feature without one
     counts as not built) and, in `parts`, the parts of that row it uses.
   - `factory spec check` after every change of the spec (seconds, no device): what keeps the spec from being
     verified, and which ids it names that the code does not have.
   - Where the recording holds data (a list with entries, an item that is open), give the spec a `seed` that
     makes that data, and mark the step that reaches a recorded state with `shows`. The port is then compared
     with the original in that state and on the same data, and a flow `given` the seed starts with the data
     there instead of typing it again. `factory spec check` names the recorded states that lack one.
   - What an F-point says of the system (a reminder set, a notification up, a card on a home screen) is proved
     by asking the system (`"with": "system"`). The app's own log says what the app believes, and an app can log
     a reminder that the system refused.
   - In a directory that holds no project yet, `factory scaffold` creates it from the spec: the navigation
     host, a page per screen, the theme with the agreed look, the kit of components. Give it the original's icon
     (`--icon <png>` or `--repo <checkout>`). Run it again whenever the spec gains a screen, a route, an entity,
     a store or a permission: it adds what is new and never writes over what you wrote.
   - `factory scaffold guide`: how the code of such a project is written, and which files are whose. Read it
     before your first screen. The generated files (navigation host, entry ability, theme, kit) are changed
     through the spec or the look; where the app needs what one cannot give, take it as the project's own
     (`factory scaffold own <file> --why "…"`).
   - `factory lessons`: what earlier ports got wrong and fixed, one line each. Read them before your first
     screen; `factory lessons <word>` gives those on one thing (`preferences`, `list`, `dialog`, `test`).

   In a project that has its own structure, use its theme tokens and shared components. Platform chrome comes
   from the SDK or the kit, never hand-drawn copies of Android's.

   **Write the first screen yourself, then hand out the rest.** Write the spec, the data layer and one screen
   (the home screen, or the one most others resemble) and verify it on the device: what is wrong in it would be
   wrong in every screen. `factory brief` then lists the screens still to write, and `factory brief <Screen>`
   prints one screen's whole task: its spec and flows, the original's files and pictures, whose files are
   whose, the rules, the lessons, what to return. Give each remaining screen to a sub-agent with the prompt "Run
   `.factory/bin/factory brief <Screen>` in <project> and do what it says", all in one message so that they run
   side by side, on a cheaper model where your harness lets you choose one. They have no device. Do not read
   the original for their screens yourself: the brief is there to keep that reading out of your context. When
   they return, add once what they reported missing outside their files (a store method, a route, a string),
   run `factory check`, and verify what came back: `factory verify --device <serial> --screens <A>,<B>`.
5. **Verify.** `factory check` reads the code (seconds). `factory verify --device <serial>` is the run that
   counts: it builds, installs from empty data, replays the flows, runs the unit tests and scores the result.
   Every run ends with "Next:", the command to run after it.
   - The first run replays every flow (minutes). A later one replays the flows that what changed since can
     reach, and those that did not pass. A change in one screen's page costs that screen's flows. A change in
     what every page imports (the store, the theme), in a resource or in the module's configuration costs every
     flow: finish such a change before you verify it.
   - After a fix, `--failed` replays only what failed in the last run. `--only F3,F7` and `--screens A,B` replay
     what you name. `--tests-only` runs the unit tests alone, after a change of test code.
   - `--full` replays every flow whatever changed, about half a minute a flow on one device (an hour for a
     port of a hundred flows): run it once, on the state you report as done. On an app that already stands
     verified by such a run it is refused.
   - `--device a,b` shares the flows out over the devices, and their time with them; an Oniro emulator
     instance (`oniro-app emulator start --instance <n>`) is one more. `factory verify --status` says without
     a device whether the app stands verified.

   Start a run that takes minutes as a background task and go on with other work: you are woken when it ends.
   With nothing left to do meanwhile, end your turn. A call that only looks whether the run is done costs a call
   over your whole context and tells you nothing the wake-up will not, and the third in a row is refused. Ask a
   run for what failed and for its "Next:" lines, not for the line of every flow that passed. Have what a run
   lists under "What failed" fixed until nothing fails: you cannot stop on an app you changed and did not
   verify. A file for people (`docs/`, a README, a licence) does not make a verification stale.

   **Fixes go to sub-agents too.** Each screen with something under "What failed", or with a finding of the
   review (step 6), goes back to a sub-agent, all of them in one message: "Run `.factory/bin/factory brief
   <Screen>` in <project>. The screen is written: fix in your own files what the last verification found on it,
   below, and run `factory check`", followed by that screen's lines of the run as they are, with their evidence
   paths (a screenshot and a layout it can open). When they return, `factory verify --device <serial> --failed`.
   Where the cause is outside every screen's files (the store, the navigation, the theme, a resource another
   screen owns, the spec or a flow), no sub-agent may write it: fix it yourself.

   **Build the app as the original has it, not as the walker would like it.** The walker gets past what a user
   gets past without thinking: it dismisses the soft keyboard, scrolls to an element the screen does not show
   yet, and allows a prompt of the system (a permission). So a flow has no step for any of these, a list is as
   long as the original's, and a permission is asked where the original asks for it. Only `mustShow` is read
   without scrolling: give it what the screen shows first.

   **Commit what is verified.** After every whole verification that passed, commit, by the developer's rules
   for a commit: what is verified is then on record whenever the session ends.
6. **Review.** After every verification that passed, `factory review` (it costs nothing) shows each screen
   beside its original and lists what the layouts say, element by element: what the original has that the port
   does not, what the port has that the original does not, what is in another place. Work from that list first:
   add what is missing, or leave it out of the feature in the open (`factory scope without`). A text that is
   data differs when the two hold other data, which a seed in the spec prevents (step 4). A colour, a shape or a
   size is not in a layout: `factory review judge` asks the vision judge for those. It costs at most $1 a
   session and is yours to run without asking. It judges a picture once, and takes the newest one of each
   screen: after a fix on a few screens, `factory verify --device <serial> --screens A,B` and
   `factory review judge --screens A,B` have them judged again, and the whole verification is what the slice
   ends on. What it finds is yours to have fixed, as in step 5. A finding that should stay (the platform's own
   part, not the app's) you cannot accept yourself: leave it, and ask
   (`factory ask "V3: …" --about V3 --default "it stays as it is"`).

Then the next slice, from step 4, until `factory scope` shows every feature in scope verified and nothing left
that should be in.

## Why the work is handed out

Most of a port's cost is your own calls, not the work you hand out: each call of yours reads your whole context
again, so a call costs more the longer you run. Handing out the screens and their fixes, waiting in the
background and asking a command for the part of its output you need (`| grep`, `| tail`) all keep your context
small and your calls few. So does a message that batches the calls that do not depend on each other. Build the
slices in the order of their worth: a session that ends early then leaves the features that matter most
verified and committed.

Handing out serves the cost and nothing else. Do a piece of work yourself where that is plainly cheaper: an app
of two or three screens, a fix of a line or two that you can already name, a screen on which a sub-agent has
failed twice.

A slice that is verified and committed is a good place for a session to end: the next one starts with an empty
context, where every call is cheap again. All it has of yours is the code, `git log` and `.factory/brief.md`, so
write there what it needs before you end: what is built and where, what you learned of this app and this device,
what is open. A developer may have the slices driven this way, a session for each under a cap (`factory drive`).
When your prompt names one slice as yours, build that one and end.

## When a question is worth the developer's time

Decide yourself, write the reason where the decision lives (the row, the commit message), and go on. Ask only
when all three hold:

1. **Only the developer has it.** An account or a sign-in, a credential, a paid service; a product choice or a
   taste the original does not settle; who the port is for. Not what you can read in the original, the code or
   the SDK, or try on the device.
2. **It changes what you build.** The answers lead to different work, and you cannot cheaply keep both open.
3. **A wrong guess is costly.** Much work to undo, or something a user of the original would call missing or
   wrong.

```
factory ask "<the question, with what you found>" --default "<what you do without an answer>" \
  [--option "…"]… [--about <row>,<row>|<finding>]
```

- **`--default` is required.** The port is built on it until an answer comes, and it stands if none ever does.
  Take the one that is cheapest to change later.
- **One question for what hangs together.** Six features that all depend on "does anything reach Google?" are
  one question about six rows.
- **Few.** Ten questions about a port means most were yours to decide.
- **Answered in your conversation** instead of on the port's page (`factory watch`): record the answer in their
  words, `factory relay Q<n> "<what they wrote>" [--means "<how you read it>"]`. A part of their message is
  enough; a paraphrase is refused, since the words are looked up in what they typed. `--means` carries your
  reading where their words alone do not say it ("the second one", "yes"). What they decided without being
  asked, ask first with the default you were working on, then relay. Then do what it says, and
  `factory questions --took Q<n>`.
- **Do not wait** unless going on would throw away most of what follows and a developer is at hand: then
  `--wait` (or `factory questions --wait <id>`). It exits 6, and you stop and say what you need.
- **In a session nobody can type to** (`FACTORY_UNATTENDED=1`) a wait is not honoured, and the first time you
  stop is final: only the end of a background task of yours wakes you again. Go on with the defaults, and do
  not end your turn before the work is done and reported.

## Rules

- **You do not speak for the developer.** `factory answer`, `factory decide`, `factory scope mark`,
  `factory review fix|accept|withdraw|resolve`, `factory look set|unset` and `factory capture --drop` are
  theirs, and refused to you. What they marked or answered holds over a proposal of yours. `factory relay`
  records only what they wrote to you, as they wrote it, never what you think they would say.
- **A flow that passed stays.** Fix the app, not the F-point. New behaviour gets a new F-point.
- **A job (`factory run`) and a run of sessions (`factory drive`) need the developer's own word** for that run,
  with its cost stated first: a job costs as much as a session like yours, and a run of sessions several.
- **Say what stands, with the figures from the records.** End with what `factory verify` reported, the
  completeness line of `factory scope`, what you decided that a developer may see otherwise (the cuts and the
  parts left out, each with its reason), and what is open in `factory questions` with the default each is built
  on. For cost, tokens and time quote `factory report`, which also counts your calls while you run; never count
  them yourself.
