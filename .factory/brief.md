# aegis-OH — standing notes

Port of **Aegis Authenticator** v3.4.3 (beemdevelopment/Aegis) to OpenHarmony, bundle `com.oniro.factory.aegis`.

## Where things live
- Original checkout (read-only): `/home/francesco/Desktop/oniro/factory-apps/aegis/src/aegis` (tag v3.4.3).
- **Analysis copy** used by the factory (a byte-identical copy with only `app/build.gradle`'s
  `namespace`/`applicationId` inlined, because the factory's static analyzer cannot resolve the Groovy
  `def packageName` and reads `applicationId "${packageName}"` literally):
  `/tmp/opencode/aegis-analysis`. The reference recording's `repo` points here.
- Release APK: `/home/francesco/Desktop/oniro/factory-apps/aegis/apk/aegis-v3.4.3.apk`.
- Android emulator (recording): `emulator-5554` (AVD `factory-android`), *not running now*. OpenHarmony phone: `GS6EVCTU800927`.
- Test vaults (password `test`): `app/src/test/resources/com/beemdevelopment/aegis/importers/aegis_plain.json`,
  `aegis_encrypted.json` — both hold the **same 7 entries** (3 totp, 3 hotp, 1 steam), in this order:
  Deno/Mason (totp SHA1 6/30), SPDX/James (totp SHA256 7/20), Airbnb/Elijah (totp SHA512 8/50),
  Issuu/James (hotp SHA1 6/counter 1), Air Canada/Benjamin (hotp SHA256 7/50), WWE/Mason (hotp SHA512 8/10300),
  Boeing/Sophia (steam SHA1 5/30).

## Recording notes (for a later session that records again)
- Aegis' release build defaults `pref_secure_screen` to on (FLAG_SECURE), which blacks out every
  screenshot. The capture was run with a wrapper adb on `ANDROID_HOME=/tmp/opencode/fake-sdk` that,
  right after `factory capture`'s `pm clear`, writes `pref_secure_screen=false` into the app's
  shared prefs and keeps the emulator screen awake. **This one setting is not the app's default**;
  the port keeps the original default (on) and does not have the setting yet (slice 4's Security screen).
- The same wrapper maps the traversal's sample text `Factory sample` → `test`, so the recording's
  vault password is `test`.
- **Deep screens** (`factory capture --continue` cannot get past a password-protected vault): the deep
  recording loads a *plain* test vault (`aegis_plain.json`, the same 7 accounts) into the app's
  `files/aegis.json` on the rooted emulator, and the traversal explores the list, its menus and the
  settings screens unlocked. The port's spec `seed` builds the same 7 accounts by hand (`opens: Unlock`).
  Recorded states are s01…s21; the list's own is **s06**, the editor's **s21**.

## Factory bugs found (report at the end)
- `factory scope seed`/`capture` on Aegis: the static analyzer returns `${packageName}` as the package
  name (a Groovy variable in `applicationId`/`namespace`), so capture drives adb with the literal
  `${packageName}` and records nothing. Worked around with the analysis copy above.
- `factory capture`: the log line "traversing ${packageName} from X" is a template bug (`${pkg}` in a
  non-template string in `packages/factory-android/src/capture.ts:208`).
- The emulator screen sleeping makes `am start` never resume the activity; `svc power stayon true` is needed.
- **The kit's icon-only controls carry no accessibility label**: `Kit.ets`'s `IconButton` and `DataRow`
  do `accessibilityText(this.label as string)` on a `ResourceStr`, so every icon action (the AppBar's
  actions and its leading back/close/menu, the FAB) is unlabelled — `factory verify` reports it as an
  `unlabelled_control` finding on each screen (quality labels 0.63). `factory scaffold own Kit.ets` is
  refused ("the kit is the factory's"), so a port cannot fix it. The fix is one line in the kit:
  resolve the Resource with `resourceManager.getStringSync(label.id)` or pass the Resource to the
  `accessibilityText(text: Resource)` overload.
- `factory verify`'s staleness check ignores native sources: editing `entry/src/main/cpp/*` marks the
  last verification stale ("which is not a source of the app") and `factory review judge` refuses to
  judge until a verification runs again.

## Slice 1 — done (built, verified, committed)
Intro, Unlock, EntryList, EntryEditor + the data layer + the native scrypt + unit tests.
`factory verify --device GS6EVCTU800927 --full`: NOTHING FAILED — 26/26 flows (22 F-points and the 4
routes), 15/15 unit cases; the seed builds the original's 7 accounts by hand and is photographed as
state **s06**. `factory scope`: **5 of 25 features in scope verified — every feature of slice 1**.
Score 0.761 (M1 0.75, M2 1.00, M3 1.00, M4 1.00, M5 0.22, M7 0.39 — M5/M7 are the recording coverage
of the screens of later slices); quality Q 0.961 (labels 0.63, the kit's unlabelled icons).

### What slice 1 now holds, beyond the first pass
- **Back navigation, as the original**: the list and the lock screen are the bottom of the vault, so
  Back on either *leaves the app* (`.onBackPressed` → `terminateSelf()`); a selection is left first.
  Lock (the list's menu) and unlock *replace* the screen instead of pushing it, so Back can never come
  back to the lock screen or to the list. The intro wizard pushes the list on the home page, and Back
  there leaves the app too (the wizard does not come back: on a later launch the home pushes Unlock).
  The lock screen no longer draws a back arrow (the original's AuthActivity has no toolbar).
- **The secret is checked as the original does** (`Bytes.base32SecretIsValid`): strip `-`/space/tab,
  upper-case, take the trailing `=` padding off, then Guava's base32 rules — only `A-Z2-7` and a length
  of 0/2/4/5/7 modulo 8 (verified against Guava 33.4 `BaseEncoding.base32()` on its edge cases:
  `MZX`/`M`/`MZXW6Y=` are refused, `MZXW6`, `MZ`, `MZXW6====`, `26`-char secrets are accepted). The
  editor shows the original's message `Secret is not valid base32.` (`editor_secret_invalid`).
- **scrypt is native** (`entry/src/main/cpp/scrypt.c` + `napi_scrypt.cpp` → `libscrypt.so`; RFC 7914
  in C: SHA-256, HMAC, PBKDF2 c=1, Salsa20/8, BlockMix, ROMix). Measured on GS6EVCTU800927:
  **8.8 s → 88 ms** for N=2^15 r=8 p=1 dkLen=32 (verify log `I A00000/Vault: scrypt took 88 ms`;
  the ArkTS implementation is kept as the fallback in `Scrypt.ets`). It still runs in a task pool
  worker (`ScryptTask.ets` calls the native lib and falls back to ArkTS); `Vault.scryptAsync` logs
  `scrypt took NN ms`, and F18 observes it.
- **The editor's menu is the original's**: Reset usage count (with its dialog and the advanced
  section's read-only Usage count row) and Delete. The reset proves itself in F20 (`text=1` → `text=0`).
  The required line under a field is a hint only while the field is empty (V11), and the Advanced
  header's chevron flips with the section (V12) — the kit's `ListRow` chevron is always a right
  chevron, so the header is drawn in the page.
- The list's menu's Lock runs *after* the menu is gone (`MENU_DISMISS_MS`), so the screen never changes
  while the popup dismisses (finding 4; see the open question).

### Spec (F-points)
F1–F11 as before, plus:
F12 Back on the list leaves the app · F13 after the wizard Back does not bring the intro back ·
F14 Back leaves the selection · F15 Back from the editor returns to the list without saving ·
F16 Back on the lock screen leaves the app · F17 an invalid secret is refused with the original's
message and Save stays off · F18 the unlock's log line says the native derivation is under a second ·
F19 the frames of the reminder bar hold still after the menu closes (finding 4) · F20 Reset usage
count · F21 Delete in the editor's menu · F22 the standard algorithms (a TOTP window moves, a HOTP
moves on its counter — `entry_code_3` is `178 033` at counter 2, the seed's HOTP is at 1, see
`/tmp/opencode/hotp.mjs` for the counter/code table).
Part `setting:pref_password_reminder_freq` is **left out with a reason** (the reminder is set on the
Security screen, which slice 4 builds).

## Device notes (GS6EVCTU800927)
- `terminateSelf()` from a NavDestination's `onBackPressed` works and the walker sees the app go (the
  `wait … gone` steps pass); after it, a `relaunch` step or the next flow starts the app again.
- `keyEvent Back` with the soft keyboard up closes the keyboard, not the page: a flow that presses Back
  must not type into a field first (F15/F16 avoid it; type then use a visible button instead).
- The walker photographs and reads the app fine after the app was terminated.
- Driving the device by hand (no factory): `oniro-app input --type click --selector "id=…"`,
  `oniro-app dump layout --flat`, `oniro-app screenshot --burst 6 --interval 500 --contact-sheet`
  (per-frame diffs; how finding 4 was checked).
- The phone's app data can be read and written from the shell:
  `/data/app/el2/100/base/com.oniro.factory.aegis/haps/entry/files/aegis.json` (`hdc file recv/send`,
  `rm`) — handy for putting a known vault in place. Note the vault's password is whatever was last set,
  so after playing by hand re-run the seed (or delete the file).

## Out of scope (rows and reasons, as `factory scope` shows them)
Importing from other 2FA apps, panic trigger, share intent, exit/minimise (later);
quick-settings tiles (never: OpenHarmony has no API for a third-party app's own quick-settings tiles).

## Open
- **Q3, Q4** (capture): the recording of the original stops at the camera permission (s10) and at a
  sign-in (s21); what is behind those is built from the code alone. Held: the port has no picture to
  compare the scanner (slice 3) and the deep editor state to.
- **Q5**: finding 4 (the list's menu leaves its shadow on screen for a few seconds) does **not**
  reproduce on the phone: closing the overflow menu, the sort menu and the add sheet leaves the screen
  static within 500 ms (6-frame burst: 0.2–0.6 % of pixels change, then nothing; no dark region in the
  frames), before the deferred close was added. Held: the deferred close stays and F19 guards the frames.
- **Q6 (judge V10) and Q7 (judge V13, the same)**: the editor has no Group row ("No group", between
  Issuer and Note in the original). Groups are slice 3 in this port's scope, so the row and its picker
  come with them. Held: it stays until slice 3 — the judge will report it again until then.
- The judge's V11 (a required line under a filled field) and V12 (the Advanced chevron) are fixed and
  confirmed by a second judge session on the new picture; only the Group row is left of its verdict.
- The kit's unlabelled icon controls (see Factory bugs) — not fixable from the port.

## For slice 2 (settings shell + data portability)
- The original's settings: `app/src/main/res/xml/preferences.xml` is a flat screen whose entries are
  `<Preference android:fragment=…>` links to Appearance, Behaviour, Icon packs, Security, Backups,
  Import & Export, Audit log; each has its own `preferences_<category>.xml`, and
  `preferences_import_export.xml` is the one nested screen. Its rows and strings:
  `pref_import` → "Import from file"/"Import tokens from a file", `pref_export` → "Export"/"Export the vault",
  `pref_google_auth_style_export` → "Export for Google Authenticator"/"Generates export QR codes
  compatible with Google Authenticator", section title `pref_section_import_export_title` = "Import & Export";
  backups rows in `preferences_backups.xml` (`pref_backups_title` "Automatically back up the vault",
  `pref_backups_reminder_title` "Backup reminder", `pref_backups_versioning_strategy_title` "Backup strategy",
  `pref_backups_location_title` "Backup location", `pref_backups_trigger_title` "Trigger backup",
  `pref_backups_versions_title` "Number of versions to keep").
- The vault-file contract is already implemented and unit-tested (`model/Vault.ets`): `parseVaultFile`,
  `buildVaultFile`, `decryptVaultDb`, `createPasswordSlot(Async)`, `unlockSlot(Async)`,
  `aesGcmEncrypt/Decrypt`, scrypt at n=2^15 r=8 p=1. Export/import is file I/O + the picker over it.
  The native scrypt is what makes an import of an encrypted vault quick.
- The reminder bar's `card_error` in the original is a *button* that opens the backups settings
  (`factory review` says so); slice 2 should make it tappable and conditional on un-backed-up changes.
- Preferences on OpenHarmony: `@kit.ArkData` preferences; keep `VaultStore` as the only writer of the
  vault file. `EntryBackupAbility` exists (the app's own backup) but Aegis' backups are its own
  scheme (files in a chosen location), not the platform's.
- The `string.json` rule stands: append only names that start with your own screen's prefix.
