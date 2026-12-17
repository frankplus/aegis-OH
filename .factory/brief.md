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
- **The kit's `BottomSheet` content is built once, when it opens, and never follows the page's state**
  (the same as `ContentDialog`'s `confirmEnabled`): a chooser inside a sheet must keep its own state in the
  component inside the sheet and report only its result to the page, and what such a sheet updates on the page
  must be an `@ObservedV2` class with `@Trace` fields. A port cannot fix the kit (`factory scaffold own Kit.ets`
  is refused), so every sheet-borne chooser pays for it.
- **`factory verify`'s walker cannot scroll while the soft keyboard is up**: a step that taps an element the
  keyboard covers times out with "not-found" even though the element is on the page (the walker's own
  keyboard-dismissal does not always come first). Flows and seeds work around it with a `keyEvent Back` step.
- `factory check`'s "unit tests: N suite(s) on the list" lags: it printed 5 while six `*.test.ets` files were
  present and the generated `List.test.ets` listed all six.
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

## Slice 3 — done (built, verified, committed)
Sort and search, groups, icons, the QR scanner, transfer by QR, and the Google-Authenticator export row.
`factory verify --device GS6EVCTU800927`: **NOTHING FAILED** — 80/80 flows (66 F-points and the 15 routes),
37/37 unit cases (6 suites). `factory scope`: **17 of 25 features in scope verified — every feature of
slices 1, 2 and 3**. Score 0.815 (M1 1.00, M2 1.00, M3 1.00, M4 1.00, M5 0.50, M7 0.41 — M5/M7 are the
recording coverage of the screens of later slices; the port's own screens have no recorded state). Quality
Q 0.983 (labels 0.87: the kit's unlabelled icon controls, see Factory bugs).

### What slice 3 holds, and where
- **`model/Sort.ets`** — the original's `SortCategory` (its seven modes, in its menu's order) and the
  comparators of `helpers/comparators`: account/issuer ascending and reversed (account then issuer), usage
  count, last used, and favourites first in every mode. Plus the search: the query is lower-cased, split on
  whitespace, and every token must be in one of the fields `pref_search_behavior_mask` allows
  (`SEARCH_IN_ISSUER|NAME|NOTE|GROUPS`), and the group chips' filter. `visibleEntries(entries, query, mask,
  groups, groupFilter, category)` is what the list draws; `''` in the group filter is the original's "No group".
- **`model/Otpauth.ets`** — reading a scanned code: `parseOtpauthUri` (the original's `GoogleAuthInfo.parseUri`
  and its own error messages: "Secret is not valid base32.", "Parameter 'secret' is not present",
  "Unsupported protocol: …", "Unsupported OTP type: …", "unsupported algorithm: …", "bad period: …"), the
  Google Authenticator migration payload (protobuf, `google_auth.proto`) written by `migrationUri` and read by
  `parseMigrationUri`, `isGoogleAuthCompatible` (the Google style carries only TOTP/HOTP with SHA1 and six
  digits), and `parseQrText` for both shapes.
- **`model/IconPacks.ets`** — the icon packs under `<files>/icons/<uuid>/<version>/pack.json` (+ one file per
  icon), `suggestedIcons` (normal matches before inverse), `assignIcon(entry, pack, icon)` (the vault format's
  `icon` base64 + `icon_mime` + `icon_hash`, the hash being SHA-256 over the MIME type and then the bytes) and
  `clearIcon`. **The app ships a pack**: `resources/rawfile/default_icons.json` (29 CC0 icons from the
  unofficial `aegis-icons` pack, inlined as SVG) is written into the icon directory on first start, because
  the screen that imports a pack is slice 4's and the chooser would otherwise have nothing to show. The
  original ships no pack. See "Open".
- **`model/EntryDraft.ets`** — the account a scanned QR decoded, on its way to the editor (the original's
  `importScannedEntries` opens the editor for a single scanned account).
- **`model/qr/`** — `QrEncode.ets` (a QR encoder: byte mode, level L, versions 1-40, ZXing's mask choice),
  `QrDecode.ets` (image → binarize → finder patterns → perspective → matrix → format/version → unmask →
  Reed-Solomon → bit stream) and `QrImage.ets` (a picture's pixels as grayscale, and `decodeQrFromImageUri`).
  The encoder is byte-identical to Python's `qrcode` on 840 matrices (8 masks × 105 payloads, every version's
  exact capacity) and the tables match ZXing's `Version.java`/`MaskUtil.java`; `Qr.test.ets` proves it.
- **`components/icons/EntryIcon.ets`** — an account's icon as a `PixelMap`: from a pack's file, or from the
  entry's own bytes (written once into `<files>/icon_cache/<icon_hash>.<ext>`, because the image framework
  reads SVG and PNG from a path, not from bytes). `components/entrylist/EntryRow.ets` draws it in place of the
  letter avatar when the entry has one, and `components/entrylist/GroupChips.ets` is the chip row.
- **Screens**: `GroupManagerPage.ets` (rename, remove, drag-to-reorder, Delete unused groups, Save, and Back
  asking when anything changed), `AssignIconsPage.ets` (+ `components/assignicons/*`), `TransferEntriesPage.ets`,
  `ScannerPage.ets` (+ `components/scanner/ScanActions.ets`), and `AppearancePage.ets` — the original's
  Appearance screen with only its "Edit groups" row, which is the way to the group manager; slice 4 fills the
  rest of that screen in.
- **The list**: the + menu now holds the original's three rows (`add_scan`, `add_scan_image`, `add_manual`);
  the selection's overflow holds Select all, Assign icons and Assign to group (as the original's
  `menu_action_mode` has them), the bar holds favourite/copy/edit/transfer/delete; the sort action's id is
  `action_sort` (matching the recording); the search field clears the filter when it closes; the group chips
  filter the list and Save persists them (`pref_group_filter`).
- **The editor**: the Group row (`entry_group`/`entry_group_value`) with the original's chip dialog, Edit icon
  and Restore default icon in its overflow, the icon beside the title (`editor_icon`/`editor_avatar`), and the
  scanned account from `EntryDraft`.
- **Import & Export**: the "Export for Google Authenticator" row (`google_auth_export`), which opens the
  transfer screen with the migration QR.

### Spec (F-points)
F1–F37 as in slices 1 and 2, plus F38–F66: the seven sort modes (F38–F42, F38–F41 replaying the recorded
s13–s16), the search (F43 with s07, F44), the group chip and the group dialogs (F45–F52), the icon chooser
(F54–F57, F66), the scanner (F58–F61), the transfer (F62–F64) and the Google export row (F65).
Part left out with a reason: `menu:menu_scanner/action_camera` (the scanner's "Switch camera"): the platform's
camera is its own app (see below), which switches its own lens.

## Device and platform notes (slice 3)
- **A sheet's content is built once, when it opens, and is never rebuilt from the page's state.** Everything
  dynamic inside a `BottomSheet` (the icon chooser's search, its pack, its category expansion) must live in
  the component *inside* the sheet; the page only receives the result. The same holds for what such a sheet
  changes: the row it updates is an `@ObservedV2` class with `@Trace` fields (`AssignRow`), or the page's rows
  never redraw. (This is the same platform behaviour the kit's `ContentDialog` shows with `confirmEnabled`.)
- **The walker cannot scroll while the soft keyboard is up** (its swipe lands on the keyboard), so a step that
  taps a field the keyboard covers fails: the seed and the flows close the keyboard first with
  `{"action": "keyEvent", "key": "Back"}` — with the keyboard up that closes only the keyboard.
- **Back closes a bottom sheet**, not the keyboard inside it: a flow must not use Back to dismiss the keyboard
  of an input *inside* a sheet (it closes the sheet instead). Pick before searching, or search and stop there.
- **The picker's URI is not an image-framework path**: `image.createImageSource(uri)` takes the app's own
  sandbox paths and fails on the `file://docs/...` URI the document picker returns. `decodeQrFromImageUri`
  opens it with `fileIo` and reads the picture from the file descriptor.
- **The camera is the platform's own app** (`cameraPicker`): the app gets a finished picture, has no live
  preview and no lens to switch, and needs no camera permission. The scanner screen is therefore a page with
  the camera and the image paths as buttons; the original's preview and its "Switch camera" have no counterpart.
- `dump layout --flat` lists only what is visible: an element inside a scrolled grid (the icon chooser's cells)
  is found by `oniro-app input`/the walker by id, but not listed. Do not read a missing line as a missing element.
- `oniro-app app apply` does not build (see Factory bugs): `oniro-app build && oniro-app app apply`.
- Driving by hand: unlock with `input --type inputText --selector "id=unlock_password" --text test` then
  `--type click --selector "id=unlock_submit"`; a row's selection is a `--type longClick`.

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
- **The judge's V26 (slice 3) was fixed**: the editor's fields carry the original's leading symbol (a person
  at Name, the group at Group, the note lines at Note, a key at Secret; the Issuer has none) — the judge read
  the form as plain stacked labels without them. The last judge session of this run was spent on V22–V25, so
  V26's fix is verified by the flows only; the next session can have it judged again.
- **The judge's V22–V25 (slice 3) were fixed**: the entry card's code is the original's 34sp again (the
  issuer and account name 16sp) and the countdown bar is the card's top edge; Transfer in the selection bar
  uses the platform's QR-code symbol; the editor's form shows no "Required" helper line (the original has
  none, and the Issuer is not required) — only an invalid secret is reported; and the editor's overflow is
  there in add mode too, as the original's menu is (it hides only Delete, and the default icon while the
  entry has none).
- **The judge's V14/V15 were fixed**: the backups rows now show their summary under the title (the
  original's preference shape) instead of beside it, the settings rows show their whole summary and a
  leading symbol each, and the automatic-backup row has the original's cloud-upload icon.
- The port has no separate **backup password** (slice 4's Security screen) and no **Web page (.HTML)**
  export (slice 3's QR encoder), and the export dialog has no Share button.
- **Q10, Q11 (asked in slice 3)**: Q10 — the port ships an icon pack (see below); Q11 — the scanner uses the
  platform's camera app rather than a live preview. Both are built on the default ("it stays"); an answer turns
  them.
- **Q6/Q7 are settled by the work**: the editor's Group row (the judge's V10/V13) is built, with its dialog.
- **The port ships an icon pack** (`Aegis icons`, 29 CC0 icons) and installs it into its icon directory on
  first start, because the screen that imports one is slice 4's; the original ships none and its icon chooser
  has nothing to show until a pack is imported. Asked (default: it stays); slice 4's Icon packs screen manages
  packs. The pack's icons are SVG, which the image framework decodes from a path (not from bytes).
- **The scanner's camera is the platform's own camera app** (`cameraPicker`): the port has no live preview and
  no "Switch camera" (that part is left out with its reason in `factory scope`). The camera path is a button on
  the scanner screen, the image path is the same decode from a picked picture. The camera could not be tested
  by the walker (it needs a QR code in front of the lens); the decode itself is proven by the image path and by
  `Qr.test.ets`.
- **The transfer screen's batch format** (Google Authenticator, `otpauth-migration://`) is written and read by
  the port, but the scanner's *multi-QR accumulation* of the original (scanning a batch's QRs one after
  another, with its "Scanned n/m" toasts) has no counterpart: one picture carries a whole batch here.
- **The chooser's "Add custom" cell** (the original's pick-and-crop a picture) is left out: the kit has no
  pick-and-crop part.
- **The HTML export** (the original's third export format, one QR per entry) is still left out: it needs the
  QR encoder to give PNG bytes and the platform's QR renderer is a screen component; the encoder
  (`model/qr/QrEncode.ets`) now exists, so slice 4 can add it (`image.createImagePacker` packs a PixelMap).
- The judge's V10/V13 (the editor's Group row) are answered by this slice: the row is there with its dialog.
- **"Number of versions to keep" has no effect on this platform**: the picker cannot pick a folder for
  an app and a write next to a picked file is refused, so the backups location is one file the user
  picks and the strategy is the user's own choice (`pref_backups_strategy`). The row, its dialog and the
  stored count are the original's; no old backup is deleted. The rest of the backups work end to end
  (F37, and by hand: a 4.9 KB `aegis-backup-<stamp>.json` appeared where the user chose).

## For slice 4 (biometrics, auto-lock, the remaining settings screens, About)
- **The screens left**: Security, Behaviour, Icon packs, Audit log, About & licences, and the *rest of the
  Appearance screen* (theme, language, view mode, show icons, account-name position, code grouping,
  `pref_groups` is already there as the "Edit groups" row). Each is a preferences screen like `BackupsPage.ets`
  / `ImportExportPage.ets`: read the original's `preferences_*.xml` and its fragment for the rows.
- **Biometric unlock**: the setting (`pref_biometrics`), the vault's biometric slot (`slots` type 2 in
  `Vault.ets` is not written yet — the original's `BiometricSlotInitializer`), and the platform's
  `@ohos.userIAM.userAuth` for the prompt. Only on the phone.
- **Auto-lock** (`pref_auto_lock`, `pref_auto_lock_mask`): the original locks on the back button, on the
  device locking, and after a time; the port has `VaultStore.lock()` and the Unlock route already.
- **`pref_secure_screen`** (the release build's default, on): the platform's equivalent is the window's
  privacy mode (`setWindowPrivacyMode`). The port does not set it yet; the recording was made with it off.
- **`pref_backup_password`**: a second password for backups and exports (the original's `BackupExporter` with
  its own slots); the Backups screen's warning row waits on it (left out with that reason in slice 2).
- **Icon packs**: the screen that imports a pack (a ZIP with `pack.json`), removes one and shows which is
  installed. `IconPacks.ets` already scans the directory and the port ships one pack (see slice 3); the import
  needs a ZIP reader (`@ohos.zlib`) and `IconPackManager`'s rules (a pack's uuid+version directory, the
  "already installed" refusal).
- **The audit log**: `AuditLogEntry` events (the port has none yet — `addEntrySharedEvent` is fired when an
  entry is transferred), the repository and the screen's list.
- **About & licences**: the version, the links and the licence list (the original bundles `license.html`).
- Not in scope anywhere: the importers for other 2FA apps, the panic trigger, the Share-intent receiver, the
  exit/minimise activity, and the quick-settings tiles (see `factory scope`).

## Slice 4 — done (built, verified, committed)
Biometrics, auto-lock, screen security, the backup password, the remaining settings screens (Security,
Behavior, Appearance, Icon packs, Audit log), About & licences.
`factory verify --device GS6EVCTU800927 --full`: **NOTHING FAILED** — 114/114 flows (93 F-points and the 21
routes), 37/37 unit cases (6 suites). `factory scope`: **25 of 25 features in scope verified — every feature
of slices 1–4; all 91 parts accounted for** (6 left out with a reason, 4 later, 1 never). Score 0.815
(M1 1.00, M2 1.00, M3 1.00, M4 1.00, M5 0.50, M7 0.41 — M5/M7 are the recording coverage of the screens the
original never recorded). Quality Q 0.986 (labels 0.90: the kit's unlabelled icon controls, see Factory bugs).

### What slice 4 holds, and where
- **`model/Options.ets`** — the plain enum constants of the original (`AUTO_LOCK_*`, `THEME_*`, `VIEW_*`,
  `ACCOUNT_NAME_*`, `COPY_*`, `PassReminderFreq`, and `codeGroupSize(name)` mapping `CodeGrouping` to a group
  size, `-1` for HALVES). `Prefs.ets` re-exports them; `model/BackupResult.ets` holds the backup-result class
  (`Prefs.ets` is now under the 500-line style limit; `Options`/`BackupResult` were split out of it).
- **`model/Prefs.ets`** — every new setting under the original's read keys: `pref_secure_screen` (default on),
  `pref_tap_to_reveal`/`_time`, `pref_pin_keyboard`, `pref_auto_lock_mask` (default back button + device
  lock), `pref_password_reminder_freq`, `pref_focus_search`, `pref_current_copy_behavior`,
  `pref_minimize_on_copy`, `pref_haptic_feedback`, `pref_highlight_entry`/`pref_pause_entry`,
  `pref_current_theme`, `pref_dynamic_colors`, `pref_lang`, `pref_current_view_mode`, `pref_show_icons`,
  `pref_show_next_code`, `pref_expiration_state`, `pref_code_group_size_string`, `pref_account_name_position`,
  `pref_shared_issuer_account_name`.
- **`model/Vault.ets`** — `createBiometricSlot`/`unlockBiometricSlot` (type 2, the master key sealed under a
  device key), `exportableSlots` (the original's `SlotList.exportable`: a biometric slot is stripped from every
  export; when a backup password exists the regular password slots are stripped too), `isBackup` on password
  slots, `createPasswordSlot(..., isBackup)`.
- **`model/VaultStore.ets`** — `unlockBiometric`, `addBiometricSlot`/`removeBiometricSlot`,
  `enableEncryption`/`disableEncryption`, `changePassword`, `hasBackupPassword`/`setBackupPassword`/
  `removeBackupPassword`, `getExportSlots`, `shouldLockOnBack`/`Minimize`/`DeviceLock`, and the audit-log fires
  (unlock/unlock-failed/backup/export/shared). `toFileText` now uses the exportable slots.
- **`model/Biometric.ets`** — `isAvailable` (`userAuth.getEnrolledState`), `authenticate(title)` (the
  `@ohos.userIAM.userAuth` prompt), and the device key. **The device key lives in the app's own files
  (`biometric_key`), not in `huks`**: the platform's key store can bind a key to a biometric prompt, but that
  is a second, larger piece, so the port gates the key behind the prompt and keeps it in the sandbox. The
  vault format does not care (the slot travels and is stripped from exports).
- **`model/AuditLog.ets`** — the events (the original's `EventType`) in `audit_log.json`, newest first.
- **`model/AboutInfo.ets`** — `AEGIS_VERSION` `3.4.3`, the About links, and `readLicenses` over
  `resources/rawfile/licenses.json` (167 libraries extracted from the original's `aboutlibraries.json`).
- **`model/IconPacks.ets`** — `importPack(zipPath)` (`@ohos.zlib`, the original's `IconPackManager.importPack`:
  a `pack.json` at the ZIP root, `<icons>/<uuid>/<version>/`, the "already installed" refusal) and
  `removePack`. `model/Pickers.ets` gained `pickArchiveToRead` and `copyUriToSandbox` (the picker URI is not a
  path the ZIP reader takes).
- **`screens/SecurityPage.ets`** — the original's three sections (Encryption / Backup & Export / "Behavior"):
  the encryption switch (asks before disabling), Change password, Biometric unlock, the password-reminder row,
  the separate backup password + its Change row, Screen security (the window's privacy mode), Tap to reveal +
  its timeout dialog, the Auto lock dialog (back button / minimize / device locked), and the PIN keyboard
  (digits-only; the refusal shows the original's error and the switch goes back off).
- **`screens/BehaviorPage.ets`**, **`screens/AppearancePage.ets`**, **`screens/IconPacksPage.ets`**,
  **`screens/AuditLogPage.ets`**, **`screens/AboutPage.ets`** + **`screens/LicensesPage.ets`** (+ their
  `components/<screen>/` parts). Settings lists all seven categories in the original's order.
- **`screens/UnlockPage.ets`** — the biometric button (`unlock_biometrics`) when the vault holds a biometric
  slot and the device is enrolled, and the platform's number keyboard when `pref_pin_keyboard` is on.
- **`entryability/EntryAbility.ets`** (now the project's own): applies `pref_secure_screen`'s window privacy
  mode at start-up, subscribes to `COMMON_EVENT_SCREEN_OFF` for the device-locked auto-lock, and locks on
  `onBackground` for the minimize auto-lock. `EntryListPage.onShown` shows the lock screen if the vault was
  locked while it was on top. `handleBack` locks when `shouldLockOnBack()` (else leaves, as before).
- **`EntryRow.ets`** honours `pref_show_icons` and the code grouping (`pref_code_group_size_string`, HALVES
  included); `EntryListPage` passes them and keys rows on them.
- **The list's overflow** gained `menu_about` → About (the original's `menu_main`).

### Spec (F-points)
F1–F66 as in slices 1–3, plus F67–F95. **F12 and F13 were rewritten**: with auto-lock on the back button on by
default for an encrypted vault (the original's `VaultManager.isAutoLockEnabled` needs `isEncryptionEnabled`),
Back on the list now *locks* (F12, F94) instead of leaving the app; F95 proves that with the back-button trigger
off it leaves again. F13 proves the same after the wizard. This is a fixed F-point for a behaviour the port did
not have until this slice; the old expectation (leave the app) was the plain-vault recording's behaviour.

### Left out with a reason (see `factory scope`)
- `setting:pref_dynamic_colors` (Material You): OpenHarmony has no wallpaper-derived palette; the switch would
  change nothing.
- `setting:pref_panic_trigger` and the panic responder; the other-app importers; the Share-intent receiver; the
  exit/minimise helper; the quick-settings tiles. (In the scope list as `later`/`never`.)

### Device and platform notes (slice 4)
- **The window's privacy mode does not black out `oniro-app screenshot` on GS6EVCTU800927**: with
  `pref_secure_screen` on (the default) the captures are still readable, so the verification and the review
  pictures are fine. The port keeps the original's default (on).
- **The kit's `ToggleRow` keeps the user's switch state until the page's `isOn` changes.** A rejected action
  that leaves the page state unchanged (a wrong PIN password, an unavailable biometric) leaves the switch
  drawn on: the port sets the page state optimistically while the dialog is open and reverts it on refusal, so
  the re-render flips the switch back. Do the same for any toggle whose action may be refused.
- **`@ohos.userIAM.userAuth`**: `getEnrolledState(type)` throws when nothing is enrolled (the port's
  `isAvailable`); `getUserAuthInstance(authParam, widgetParam).on('result', callback)` wants an object with
  `onResult`, not a bare arrow.
- `setWindowPrivacyMode` is **synchronous** (no `.catch`); `commonEventManager.subscribe` returns void.
- The behaviour/appearance settings are proven on their screens. The **list does honour `pref_show_icons` and
  the code grouping**; the other appearance/behaviour effects (next code, account-name position, shared issuer,
  tap-to-reveal, highlight/pause, copy behaviour, haptics, minimize on copy, focus search) are stored and shown
  but not yet drawn by the list — see Open.

### Open
- **Q12 [unlock-with-biometrics]**: the setting and the vault's biometric slot are built and proven; the
  system prompt itself is only verifiable on the phone by a person (the walker cannot answer it). Built on the
  default: it stays. A person can enroll a biometric on GS6EVCTU800927 and confirm the prompt unlocks.
- **The list's remaining appearance/behaviour effects are not drawn yet**: `pref_show_next_code`,
  `pref_account_name_position`, `pref_shared_issuer_account_name`, `pref_tap_to_reveal`/`_time` (and
  `pref_highlight_entry`/`pref_pause_entry`), `pref_current_view_mode`, `pref_current_copy_behavior`,
  `pref_minimize_on_copy`, `pref_haptic_feedback` and `pref_focus_search` are read and persisted (and their
  settings F-points pass), but the entry list still draws its default shape. A later session can wire them
  into `EntryRow`/`EntryListPage`/`UnlockPage`; the defaults are the original's, so wiring them changes nothing
  on a fresh install.
- **The remaining `code_quality` findings** are file-length only (no behaviour): `VaultStore.ets` (612),
  `EntryListPage.ets` (785/build 157), `SecurityPage.ets` (635/build 30), plus slice 3's `Otpauth.ets`,
  `QrDecode.ets`, `QrEncode.ets`. Splitting them (data-layer modules; the Security dialogs and the list into
  components) is a later session's.
- **A `layout_violation` on Licenses** (`List #licenses_list overlaps Text #licenses_name_0`): the walker reads
  the List's own rows as overlapping it. The screen works (F91 passes); the row/List shape may need a tweak.
- The kit's unlabelled icon controls and the close buttons on Unlock/EntryEditor/ImportEntries (see Factory
  bugs) — not fixable from the port.
- Slice 1–3 open items (Q3/Q4, Q5, Q8/Q9, Q10/Q11, no folder-versioning, no HTML export, the scanner's camera
  and multi-QR accumulation, the chooser's "Add custom") stand as they were.

### The judge (slice 4)
`factory review judge --screens Security,Behavior,Appearance,IconPacks,AuditLog,About,Licenses` ($0.45, one of
the session's three sessions): it found four real issues, all fixed and re-verified —
- **V27/V28** (major): the strings imported from the original kept raw `\'`/`\"` escapes, so the backup-password
  row and the freeze-tokens hint showed literal backslashes. The import now unescapes `\'`→`'` and `\"`→`"` in
  every string.
- **V29** (major): the icon-pack row showed the raw `%d icons` — the plural resource's `%d` did not substitute
  through `Text($r('app.plural.icon_pack_info', n))` on this platform, so the row picks between
  `icon_pack_info_one`/`icon_pack_info_other` string resources instead.
- **V26** (major): the editor's leading field symbols were still missing. The slice 3 fix wrote
  `$r('sys.symbol.…')` names directly, which did not draw; the fields now use the kit's `Icons.person`
  (Name), `Icons.note` (Note), `Icons.key` (Secret) and the group row uses `Icons.people`.
- **V20/V21** (the Backups screen's Android section and the Settings Backups row's Android sentence) are Q8/Q9:
  asked in slice 2, the port leaves them as the original has them (no Android cloud-backup system here, the
  original's own sentence verbatim). **V30** (the theme dialog shows a check only on the selected option) needs
  no change.

A second judge session (Security, Behavior, IconPacks, EntryEditor, $0.33) confirmed V26–V29 fixed and raised
two more, fixed and re-verified:
- **V31** (blocker): the editor's Name/Note/Secret fields ran past the right edge — `IconField`'s `TextField`
  had no width beside the leading symbol; it now takes `.layoutWeight(1)`.
- **V32** (major): the search-behavior dialog's rows showed no marker on the unselected fields (the kit's
  `ChoiceRow` draws a check only on the selected row, so a multi-select read as a plain list). The dialog's
  rows now carry a checkbox symbol on every row (`Icons.checkCircleFilled` / `Icons.circle`, as the list's
  selection does), driven by `searchMask` — the kit has no multi-select row.

A third session (EntryEditor, Behavior, $0.18) returned **no findings**: V31 and V32 are fixed. The session's
three judge sessions are used. The verdict still stands on V20/V21 (Q8/Q9, asked, left as the original) and
V30 (the theme dialog's check mark — no change needed).

## For a next session
- The port's scope is complete: 25 of 25 features verified, nothing in `later` that the task asked for. A next
  session would be polish: wire the appearance/behaviour effects into the list, split the long files, fix the
  Licenses layout finding, and answer the open questions.
- The judge (`factory review judge`) has not been run on slice 4's new screens; the last judged screens were
  slice 3's. It can be run at most three times in a session.
