# aegis-OH — standing notes

Port of **Aegis Authenticator** v3.4.3 (beemdevelopment/Aegis) to OpenHarmony, bundle `com.oniro.factory.aegis`.

## Where things live
- Original checkout (read-only): `/home/francesco/Desktop/oniro/factory-apps/aegis/src/aegis` (tag v3.4.3).
- **Analysis copy** used by the factory (a byte-identical copy with only `app/build.gradle`'s
  `namespace`/`applicationId` inlined, because the factory's static analyzer cannot resolve the Groovy
  `def packageName` and reads `applicationId "${packageName}"` literally):
  `/tmp/opencode/aegis-analysis`. The reference recording's `repo` points here.
- Release APK: `/home/francesco/Desktop/oniro/factory-apps/aegis/apk/aegis-v3.4.3.apk`.
- Android emulator (recording): `emulator-5554` (AVD `factory-android`). OpenHarmony phone: `GS6EVCTU800927`.
- Test vaults (password `test`): `app/src/test/resources/com/beemdevelopment/aegis/importers/aegis_plain.json`,
  `aegis_encrypted.json` — both hold the **same 7 entries** (3 totp, 3 hotp, 1 steam).

## Recording notes
- Aegis' release build defaults `pref_secure_screen` to on (FLAG_SECURE), which blacks out every
  screenshot. The capture is run with a wrapper adb on `ANDROID_HOME=/tmp/opencode/fake-sdk` that,
  right after `factory capture`'s `pm clear`, writes `pref_secure_screen=false` into the app's
  shared prefs and keeps the emulator screen awake. **This one setting is not the app's default**;
  the port keeps the original default (on).
- The same wrapper maps the traversal's sample text `Factory sample` → `test`, so the recording's
  vault password is `test`.

## Recording, second pass (the deep screens)
`factory capture --continue` cannot get past a password-protected vault: `reach()` force-stops and
restarts the app, which then shows the unlock screen, so every recorded state past it is unreachable.
So the **deep** recording loads a *plain* test vault (`aegis_plain.json`, the same 7 accounts as the
encrypted one, no password) straight into the app's `files/aegis.json` (the emulator is rooted), and
the traversal explores the list, its menus and the settings screens unlocked. The intro's password
screens ARE recorded (the fresh pass), with `test` typed. The port keeps password unlock as a feature;
its spec's `seed` builds a plain vault with the same 7 accounts so `opens: EntryList` holds.

## Factory bugs found (report at the end)
- `factory scope seed`/`capture` on Aegis: the static analyzer returns `${packageName}` as the
  package name (Groovy variable in `applicationId`/`namespace`), so capture drives adb with the
  literal `${packageName}` and records nothing. Worked around with the analysis copy above.
- `factory capture`: the log line "traversing ${packageName} from X" is a template bug (`${pkg}` in a
  non-template string in `packages/factory-android/src/capture.ts:208`).
- The emulator screen sleeping makes `am start` never resume the activity (capture records the
  launcher); `svc power stayon true` is needed.

## Slice progress
- **Slice 1 (built, verified, committed)**: Intro, Unlock, EntryList, EntryEditor + the data layer + unit
  tests. `factory verify --device GS6EVCTU800927 --full`: NOTHING FAILED — 15/15 flows, 13/13 unit
  cases; the seed builds the original's test vault (7 accounts) by hand and is photographed as the
  recorded state s06. The review's layout gaps that are still open: the "Changes are not backed up"
  banner and the sort button (slice 2/3), the entry icon (slice 3), the original's TextDrawable avatar
  letters (the port draws text).
- **Next (slice 2)**: the settings screen and its category screens; export/import of Aegis vaults
  (plain and encrypted) and the Import & Export screen; automatic backups + the Backups screen.
  Needs a second recording pass on the emulator for the settings screens (`factory capture --continue`,
  the app left on Preferences), and the settings strings.

## Slice plan
1. **Core**: intro wizard, password unlock/lock, the entry list with codes, add/edit by hand, entry
   actions (copy, favourite, select all, delete).
2. **Settings shell + data portability**: the settings screen and its categories, export/import Aegis
   vaults (plain + encrypted, scrypt + AES-256-GCM), the Import & Export screen, import entries,
   automatic backups + the Backups screen.
3. **Find & organize**: scan a QR (camera/from an image), transfer by QR, groups, icons, sort, search.
4. **Security & look settings**: biometric unlock, auto-lock, the Security/Appearance/Behaviour/
   Icon packs/Audit log screens, About & licences.

Out of scope: importing from other 2FA apps, panic trigger, share intent, exit, quick-settings tiles
(see `factory scope`).

## For the screens still to be written (workers: read this)

### The data layer (written; import from `../model/…`)
- `VaultStore.getInstance()` — `init(context)` (call it in `aboutToAppear` with
  `this.getUIContext().getHostContext() as common.Context`), `isSetUp()`, `isEncrypted()`,
  `isLocked()`, `isUnlocked()`, **`create(password): Promise<void>`** (empty password = a plain vault;
  unlocks it), **`unlock(password): Promise<boolean>`**, `lock()`, `getEntries()`, `getEntry(uuid)`,
  `getGroups()`, `newEntry()`, `put(entry)`, `deleteEntries(uuids)`, `setFavorite(uuid, bool)`,
  `markUsed(uuid, nowMs)`, `save()`, `getRevision()`. `create` and `unlock` **await** — scrypt runs at
  Aegis' parameters (N=2^15) and takes about a second, so it is done in a task pool worker
  (`model/ScryptTask.ets`); running it on the UI thread makes the system kill the app (APP_INPUT_BLOCK).
- `VaultEntryData` (model/VaultEntry): uuid, name, issuer, note, favorite, type ('totp'|'hotp'|'steam'),
  secret (base32), algo ('SHA1'|'SHA256'|'SHA512'), digits, period, counter, icon, groups, usageCount,
  lastUsedTimestamp; `copy()`; `entryCode(entry, nowMs)` gives the current code;
  `millisTillRotation(period, nowMs)` (model/Otp). The vault reads/writes the Aegis file format itself;
  a screen never touches the file.

### Strings
`resources/base/element/string.json` already holds every text these three screens need (`welcome`,
`app_description`, `import_vault`, `import_vault_hint`, `choose_authentication_method`,
`authentication_method_*`, `set_password`, `set_password_confirm`, `show_password`,
`password_equality_error`, `done`, `next`, `unlock`, `invalid_password`, `unlock_vault_error*`,
`name`, `issuer`, `secret`, `note`, `group`, `advanced`, `type`, `algorithm_hint`, `digits`,
`period_hint`, `counter`, `save`, `action_delete`, `delete_entry`, `delete_entry_description`,
`title_activity_edit_entry`, `add_entry_title`, `type_totp`, `type_hotp`, `type_steam`,
`algorithm_sha1|sha256|sha512|md5`, `usage_count`). **Do not edit `string.json` except to append a
name that starts with your screen's own prefix** (`intro_`, `unlock_`, `editor_`) — three screens are
written at once and two definitions of one name cannot both be kept. Report any missing name instead
of adding it under someone else's prefix.

### The Intro screen (IntroPage)
Steps inside the one page (the walker only knows `page_Intro`), in order:
1. Welcome: `id=intro_welcome` (the text `app_description`), `id=intro_import`, `id=intro_next`.
2. Security: `id=security_password`, `id=security_biometric`, `id=security_none` (ChoiceRows), the
   texts `choose_authentication_method` and `authentication_method_explanation`, `id=intro_next`,
   `id=intro_back`.
3. Password (both fields on this one step, as the original's SecuritySetupSlide has them):
   `id=intro_password` (TextField, hint `set_password`), `id=intro_password_confirm` (TextField, hint
   `set_password_confirm`), `id=show_password` (a toggle that reveals both), `id=intro_next`,
   `id=intro_back`.
The `id=intro_next` on the password step creates the vault (`VaultStore.create(password)`; an empty
password when `security_none` was chosen) and pushes `EntryList`. **On appearing, if a vault is
already set up** (`VaultStore.getInstance().isSetUp()`): push `Unlock` (if `isLocked()`) or
`EntryList`, once — a fresh launch must land on the unlock screen, not the wizard. `id=intro_next`
exists on every step; the walker clicks it after its setup steps, so the last one must finish the
wizard.

### The Unlock screen (UnlockPage)
`id=unlock_password` (TextField, password type, hint `set_password`), `id=unlock_submit`
(PrimaryButton, `unlock`), an error line for a wrong password (`invalid_password`). On submit call
`VaultStore.getInstance().unlock(password)`; on success, if the stack already holds `EntryList` below
(`this.pathStack.getAllPathName().includes('EntryList')`) then `popToName('EntryList')`, else
`pushPathByName('EntryList', null)`. The scrypt call blocks, which is accepted for this slice.

### The EntryEditor screen (EntryEditorPage)
Opens for `param` = '' (new) or an entry uuid. Fields: `id=entry_name` (hint `name`),
`id=entry_issuer` (hint `issuer`), `id=entry_secret` (hint `secret`), `id=entry_note` (hint `note`).
The AppBar's action is `id=save_entry` (Save); its overflow has `id=delete_entry`. A row
`id=advanced_toggle` (text `advanced`) shows/hides: `id=entry_type` (opens a BottomSheet with
`id=type_totp`, `id=type_hotp`, `id=type_steam`), `id=entry_algo` (BottomSheet with `id=algo_sha1`,
`id=algo_sha256`, `id=algo_sha512`, `id=algo_md5`), `id=entry_digits`, and one of `id=entry_period`
(shown for totp/steam, hint `period_hint`) or `id=entry_counter` (shown for hotp, hint `counter`).
Save writes through `VaultStore.put(entry)` and pops. The **advanced section must be reachable and its
fields usable with the soft keyboard up** (the seed types into them). The plain fields must be there
when the page opens (its `mustShow`); the ids must match exactly.

## scrypt on the phone (measured, 2026-12-16, GS6EVCTU800927)
The debug HAP ArkTS runtime is ~100× slower than node's JIT for this loop, so scrypt at Aegis'
parameters is the port's one slow operation. Measured after optimizing (rotations inlined, BlockMix
unrolled into locals, no per-call allocations, buffers rotated instead of copied):
`scrypt N=2^15 r=8 p=1 ≈ 8.8 s`; `N=1024 ≈ 0.3 s`. It runs in a task pool worker
(`model/ScryptTask.ets`) — on the UI thread the system kills the app (APP_INPUT_BLOCK).
An unlock is therefore ~9 s. `VaultStore.create/unlock` are async and the two screens that call them
await; the walker's default 10 s step timeout is only just met, so **nothing may make the scrypt
slower**. `createPasswordSlot(password, masterKey, uuid, n = 2^15)` takes an n for the tests.

## Lessons this port learned (worth keeping)
- **Never put a value that changes every second in a `Repeat`/`ForEach` key.** With the list's ticker
  in the key, every row was rebuilt each second; under the walker's long press the stale handlers of
  several rows fired for one touch (four row taps in a second, on rows 0 and 6), so the selection was
  built and torn down before its action could be tapped. Each `EntryRow` now ticks itself and the key
  is `uuid_selected_favorite`.
- **A long press read from `onTouch` (Down/Up with the duration), not `LongPressGesture` beside
  `.onClick`.** The gesture never fired for the walker's long click, and the lift landed as a click
  that undid the selection.
- **scrypt must run in a task pool worker** (see above): on the UI thread the system kills the app
  (`APP_INPUT_BLOCK`).

- **A row draws a mutated field through its own primitive `@Param`, not through the object.** A row
  whose `@Param entry` is the same object does not re-render when a field of it changes (the
  favourite mark never appeared); `favorite` is passed apart from `entry`.
- **`VaultStore.create()`/`save()` must re-read the file's header they wrote.** The db's nonce and tag
  are fresh with every save; keeping the in-memory `file` from `create()` made a later `unlock` decrypt
  with stale parameters ("vault decrypt failed").

- **A selection `Checkbox` in a row is display-only.** With `onChange` it fights the row's own touch
  (setting `.select()` fired the handler, which toggled the selection back) — the boxes showed states
  the count did not; give it `.hitTestBehavior(HitTestMode.None)` and let the row's touch decide.
- **Build an array from a `@Local` observed array with a loop, not `.map()`** — the select-all left
  the selection at one row.

## Vault contract (from the original)
- `vault.File` JSON: `{version:1, header:{slots, params}, db}`. Header empty → `db` is the plain
  vault object; else `db` is base64(AES-256-GCM ciphertext) and `params` = `{nonce, tag}` (hex).
- AES/GCM: key 32B, nonce 12B, tag 16B stored separately (ciphertext || tag on the wire).
- PasswordSlot: `key` = hex(ciphertext of the 32B master key), `key_params` = {nonce, tag};
  the key is scrypt(password UTF-8, salt, n=2^15, r=8, p=1, dklen=32).
- Vault db: `{version:3, entries:[…], groups:[…], icons_optimized:bool}` (v1 files only have entries).
  Entry: `{type, uuid, name, issuer, note, favorite, icon, info:{secret(base32), algo, digits, period|counter}}`.
- OTP: HOTP = HMAC(algo, counter BE 64-bit) → dynamic truncation; TOTP counter = floor(secs/period);
  Steam = same but base-26 alphabet `23456789BCDFGHJKMNPQRTVWXY`, 5 chars.
