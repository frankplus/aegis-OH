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
- **Both vaults are pushed to the phone** for the import flows (a device fixture, see below):
  `/storage/media/100/local/files/Docs/Download/aegis_plain.json` and `aegis_encrypted.json`. Re-push them
  after a device wipe: `hdc file send <checkout>/app/src/test/resources/com/beemdevelopment/aegis/importers/<f> <dest>`.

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
  Recorded states are s01…s21; the list's own is **s06**, the editor's **s21**, the **Backups settings
  screen's is s17** (reached from the list's reminder bar → its dialog → "Set up backups"; the original's
  toolbar keeps the word "Settings" on that path).
  **There is no recorded state for the Import & Export screen, the export dialog or the import screen** —
  they are built from the code alone, with no picture to compare them to.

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
- `factory check`'s arkts-check reads a callback's *parameter names* as component state: an
  `onExport: (format: number, encrypt: boolean) => …` call site is reported as "'@Local' property
  'encrypt' … cannot be initialized here". Rename such parameters (they are `fmt`/`enc` now).
- **`oniro-app app apply` does not build.** It installs the newest built HAP, so an edit needs
  `oniro-app build && oniro-app app apply` (an hour of confusion once: the app kept running old code).
- The kit's `ContentDialog` takes its button state (`confirmEnabled`) **once**, when the dialog opens,
  and never again: a button that must follow the form is drawn by the page inside the dialog's content
  (see `components/importexport/ExportDialog.ets`). Page-owned buttons also report `enabled=false` to
  the walker; the kit's dialog buttons inside `openCustomDialog` do not.

## Slice 1 — done (built, verified, committed)
Intro, Unlock, EntryList, EntryEditor + the data layer + the native scrypt + unit tests.

### What slice 1 holds
- **Back navigation, as the original**: the list and the lock screen are the bottom of the vault, so Back
  on either *leaves the app* (`.onBackPressed` → `terminateSelf()`); a selection is left first. Lock (the
  list's menu) and unlock *replace* the screen instead of pushing it. The intro wizard pushes the list on
  the home page, and Back there leaves the app too. The lock screen draws no back arrow.
- **The secret is checked as the original does** (`Bytes.base32SecretIsValid`, Guava's base32 rules:
  strip `-`/space/tab, upper-case, take the trailing `=` off, only `A-Z2-7`, length 0/2/4/5/7 modulo 8).
  The editor shows `Secret is not valid base32.` (`editor_secret_invalid`).
- **scrypt is native** (`entry/src/main/cpp/scrypt.c` + `napi_scrypt.cpp` → `libscrypt.so`; RFC 7914 in C).
  Measured on GS6EVCTU800927: **8.8 s → 88 ms** for N=2^15 r=8 p=1 dkLen=32. It runs in a task pool worker
  (`ScryptTask.ets` calls the native lib and falls back to the ArkTS `Scrypt.ets`); `Vault.scryptAsync`
  logs `scrypt took NN ms` and F18 observes it.
- The editor's menu is the original's: Reset usage count and Delete; the required line under a field is a
  hint only while the field is empty; the Advanced header's chevron flips with the section.
- The list's menu's Lock runs *after* the menu is gone (`MENU_DISMISS_MS`).

## Slice 2 — done (built, verified, committed)
The settings shell and the vault's data portability: Settings, Import & Export, the import screen, the
backups settings, the vault file out and back, and the list's backup bar.
`factory verify --device GS6EVCTU800927 --full`: **NOTHING FAILED** — 46/46 flows (37 F-points and the
9 routes), 22/22 unit cases (4 suites). `factory scope`: **11 of 25 features in scope verified — every
feature of slices 1 and 2**. Score 0.780 (M1 1.00, M2 1.00, M3 1.00, M4 1.00, M5 0.22, M7 0.40 —
M5/M7 are the recording coverage of the screens of later slices); quality Q 0.980 (labels 0.81, the
kit's unlabelled icons). `factory review`: nothing new of slice 2 to fix — the only finding is V13
(the editor's Group row, slice 3).

### What slice 2 holds, and where
- **`entry/src/main/ets/model/Prefs.ets`** — every setting of the original's `Preferences.java` under its
  key names (`pref_backups`, `pref_backup_reminder`, `pref_backups_location`,
  `pref_backups_location_is_dir`, `pref_backups_versions`, `pref_backups_result_builtin`,
  `pref_backups_reminder_needed`, `pref_export_latest`, `pref_plaintext_backup_warning_needed/disabled`),
  in one `@kit.ArkData` preferences file `aegis_prefs`, opened once (`Prefs.init(context)`).
  `BackupStrategy` follows the original: a folder means many versions, a file means one.
- **`model/VaultPortability.ets`** — `exportAegisText(db, slots, masterKey)`,
  `exportGoogleAuthUris(entries)` / `googleAuthUri(entry)` (the original's `otpauth://` URI, one per line),
  `readImport(text)` / `unlockImport(file, password)` / `importDb(dbText)`.
- **`model/Pickers.ets`** — `pickFileToRead`, `pickFileToWrite`, `pickFolder`, `readTextFile`,
  `writeTextFile`. The system's document picker; nothing of it is drawn by the app.
- **`model/BackupManager.ets`** — `BackupManager.run(vaultText, nowMs)` (writes a backup, keeps the result,
  clears the reminder), `write`, `persist(uri)`, `activate()`, `formatStamp`, `BackupFileInfo` (the
  original's `aegis-backup-YYYYMMDD-HHMMSS.json`).
- **The backups location is one file the user picks, and the strategy is the user's own choice**
  (`pref_backups_strategy`, a port-only key). The original derives the strategy from the *kind* of
  location (a tree URI is a folder, a document URI is one file); this platform cannot: its picker's
  folder mode (`DocumentSelectMode.FOLDER`) is a 2-in-1 feature and returns nothing on a phone (the
  picker opens and cancels itself, `errorcode -1`), and a write next to a picked file is refused
  (`fs.openSync` on `file://docs/…/Download/aegis-backup-<stamp>.json` fails although the file the user
  picked is writable). So **"Number of versions to keep" is a setting with no effect on this platform**:
  the row, its dialog and the stored count are the original's, but no old backup is deleted. Recorded in
  the open list; a later session with a folder the app may write into can finish it.
- **`model/ImportSession.ets`** — what the import decoded, with the checkboxes and the original's
  `toggleCheckboxes` rule; `VaultStore.importEntries/wipeContents/isDuplicate`.
- **`VaultStore.save()`** now runs the original's `saveAndBackupVault` tail: an encrypted vault with
  automatic backups set up is backed up now, anything else leaves the reminder that changes are not
  backed up. `VaultStore.init` also opens `Prefs` and activates a persisted backup location.
- **Screens**: `SettingsPage.ets` (the categories; only Backups and Import & Export are there until
  slice 4 adds the rest), `ImportExportPage.ets` + `components/importexport/ExportDialog.ets`,
  `ImportEntriesPage.ets`, `BackupsPage.ets` + `components/backups/*`.
- **The list's bar** is now `components/entrylist/BackupBar.ets` (the original's `updateErrorCard`):
  a failed backup (`backup_error_bar_message`), changes not backed up
  (`backup_reminder_bar_message`, or `..._with_latest` with an elapsed time), or a plain-text export
  (`backup_plaintext_export_warning`). Tapping it opens the original's dialog; the reminder's dialog's
  **Set up backups** opens the backups screen (whose toolbar then says "Settings", as the original's
  does on that path), and the plain-export dialog carries the "Don't show this warning again" switch.

### Spec (F-points)
F1–F22 as in slice 1, plus:
F23 the list's menu's Settings opens the settings screen · F24 the settings screen lists its categories,
opens one, and Back returns to the list · F25 Import & Export holds the import and export rows ·
F26 the export dialog's defaults and its rule (Aegis + encrypted ⇒ OK ready; the text file ⇒ warning,
OK disabled until the risk is accepted) · F27 the Google Authenticator text export writes the file and
the list then warns it was exported in plain text · F28 the encrypted Aegis export hides the reminder ·
F29 the original's plain vault file imports into the import screen with its seven accounts ·
F30 an encrypted vault asks for its password first · F31 the import screen's Toggle checkboxes ·
F32 importing adds the accounts to the vault · F33 Wipe vault contents asks first, and the vault then
holds only what was imported · F34 the backups settings' rows and the switch that reveals them ·
F35 the strategy dialog and the number of versions · F36 the list's bar says the changes are not backed
up and its dialog opens the backups settings · F37 setting backups up writes one where the user chose
and Trigger backup runs another (the status row is the original's own report).
Parts left out with a reason (see `factory scope`): `setting:pref_google_auth_style_export` (the QR
transfer screen is slice 3), `setting:pref_backups_warning_password` (no separate backup password until
the Security screen), `setting:pref_android_backups` + `setting:pref_status_backup_android` (the
platform has no Android cloud backup system).
Not in the export dialog: the original's third format **Web page (.HTML)** — it draws a QR code per
entry, and the QR encoder is slice 3's. The dialog's **Share** button is also left out (sharing is not
one of the features this port was asked for).

### Device notes (GS6EVCTU800927)
- `terminateSelf()` from a NavDestination's `onBackPressed` works; `keyEvent Back` with the soft keyboard
  up closes the keyboard, not the page.
- Driving the device by hand (no factory): `oniro-app input --type click --selector "id=…"`,
  `oniro-app dump layout --flat`, `oniro-app screenshot --burst 6 --interval 500 --contact-sheet`.
  **Build then install**: `oniro-app build && oniro-app app apply` (`app apply` alone installs a stale HAP).
- **The system document picker is drivable by the walker** (this is what makes the import/export flows
  possible). Opening a file: `text=My phone` → `text=Download` → `text=<file name>` → `text=Done`.
  Saving a file: `text=My phone` (the tree) → `type=Button[3]` (the header's icon-only Save button; the
  flat dump lists `nav_back` first, so the save button is the 4th Button). The save picker's default
  location is "My phone" = `/storage/media/100/local/files/Docs/`, so an export or a backup lands there.
- **A dialog's content must be a `@Builder` method of the page**, never an inline arrow that calls a
  component (`content: () => { MyChoices({…}) }`): the compiler turns that call into a plain function
  call and the page crashes with "class constructor cannot called without 'new'" at the first render of
  the dialog (it cost a whole verification once, on the Backups screen).
- The phone's app data can be read and written from the shell:
  `/data/app/el2/100/base/com.oniro.factory.aegis/haps/entry/files/aegis.json` (`hdc file recv/send`, `rm`).
  The vault's password is whatever was last set: after playing by hand, re-run the seed (or delete the file).
- `hdc shell "hilog -x | grep …"` shows the app's own lines (`I A00000/Vault: scrypt took 88 ms`) — but the
  buffer is small and other apps' spam pushes lines out within seconds; read it immediately.
- **The vault-file contract is proved three ways**: the port reads the original's own `aegis_plain.json`
  and `aegis_encrypted.json` (F29/F30 on the device, and the unit suite); the port's own encrypted export
  was decrypted outside the app with an independent implementation (`hashlib.scrypt` + `AESGCM` in Python,
  password `test`) and yielded the exact db JSON; and the port's export file has the original's shape
  field for field (`version`/`header`/`slots`/`params`/`db`, `n`/`r`/`p`/`salt`/`repaired`/`is_backup`).
  A vault the original writes opens in the port and the other way round.

## Open
- **Q3, Q4** (capture): the recording of the original stops at the camera permission (s10) and at a
  sign-in (s21); what is behind those is built from the code alone.
- **Q5**: slice 1's finding 4 (the list's menu leaves its shadow on screen) does not reproduce; the
  deferred close stays and F19 guards the frames.
- **Q6 (judge V10) and Q7 (judge V13)**: the editor has no Group row; groups are slice 3.
- **The judge has nothing to compare for slice 2's screens**: the recording holds s17 (the backups
  settings) and nothing else of this slice. The Settings host, the Import & Export screen, the export
  dialog and the import screen were built from the original's code and compared with nothing.
- **The backups screen at s17 was recorded with a *plain* vault** (`aegis_plain.json`), so the original's
  two switches are disabled and the dependent rows are hidden there; the port's seeded vault is encrypted,
  so its switches are enabled. The rows that are hidden in both agree.
- The kit's unlabelled icon controls (see Factory bugs) — not fixable from the port.
- **Q8 (judge V16/V17/V20)**: the judge reads the Backups screen's missing "Android" section (and the app
  bar's word on the reminder-bar path) as a defect. The port leaves the section out — OpenHarmony has no
  Android cloud backup system — and copies the original's title on each path. Asked; it stays as it is.
- **Q9 (judge V21)**: the judge would drop the Android half of the Settings screen's Backups row
  description. That sentence is the original's, word for word. Asked; it stays verbatim.
- **The judge's V14/V15 were fixed**: the backups rows now show their summary under the title (the
  original's preference shape) instead of beside it, the settings rows show their whole summary and a
  leading symbol each, and the automatic-backup row has the original's cloud-upload icon.
- The port has no separate **backup password** (slice 4's Security screen) and no **Web page (.HTML)**
  export (slice 3's QR encoder), and the export dialog has no Share button.
- **"Number of versions to keep" has no effect on this platform**: the picker cannot pick a folder for
  an app and a write next to a picked file is refused, so the backups location is one file the user
  picks and the strategy is the user's own choice (`pref_backups_strategy`). The row, its dialog and the
  stored count are the original's; no old backup is deleted. The rest of the backups work end to end
  (F37, and by hand: a 4.9 KB `aegis-backup-<stamp>.json` appeared where the user chose).
- The **Android category** of the backups screen (the cloud-backup switch and its D2D hint) is left out
  with a reason: the platform has no Android cloud backup system for an app to join.

## For slice 3 (scanner, transfer by QR, groups, icons, sort, search)
- The QR encoder is slice 3's and three things wait on it: the scanner, the transfer-by-QR screen (which
  `setting:pref_google_auth_style_export` opens — add that row back to the Import & Export screen then)
  and the original's **Web page (.HTML)** export format (`VaultHtmlExporter`, one QR per entry).
- Groups are the other thing the editor waits on (the judge's V10/V13): the Group row with its picker.
- `VaultGroupData` and `parseVaultDb`/`serializeVaultDb` already carry groups; `VaultStore.importEntries`
  drops a group reference the vault does not know, and `ImportSession.getGroups()` holds what an import
  decoded — the import screen's group handling (the original's "a group with the same name is reused") is
  the only part of the import left for then.
- `string.json` rule: append only names that start with your own screen's prefix.
- The look (`factory look`) is unchanged from slice 1; the kit's components are the factory's.
