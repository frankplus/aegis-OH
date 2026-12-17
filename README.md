# Aegis for OpenHarmony

A port of [Aegis Authenticator](https://github.com/beemdevelopment/Aegis), Beem Development's free, secure and open-source Android app for two-factor authentication codes, to OpenHarmony and Oniro. It is written in ArkTS with ArkUI (state management V2) and runs on API 23.

| Android original | This port |
|---|---|
| <img src="screenshots/android-original.jpg" width="270" alt="Aegis on Android"> | <img src="screenshots/port.jpg" width="270" alt="The port on an Oniro phone"> |

<img src="screenshots/intro.jpg" width="200" alt="The intro wizard"> <img src="screenshots/unlock.jpg" width="200" alt="The lock screen"> <img src="screenshots/editor.jpg" width="200" alt="Adding an entry by hand"> <img src="screenshots/settings-dark.jpg" width="200" alt="Settings in dark mode">

## What it does

The port follows Aegis 3.4.3:

- TOTP, HOTP and Steam codes, with the original's algorithms, digits and periods, and the codes' progress bars;
- an encrypted vault in the original's file format: the vault key derived with scrypt (native code, about 0.1 s for an unlock on a phone) and the vault sealed with AES-256-GCM;
- the intro wizard, password unlock and the Lock action, with Back behaving as in the original (it leaves the app from the list and the lock screen);
- adding an entry by hand, from a QR code taken with the camera, or from a QR code in a picture; the secret is checked as the original checks it;
- editing an entry, with its icon, group, note and advanced settings, and the usage count;
- selection with the original's bar actions, favourites, groups, sorting and search;
- icons for entries and icon packs (import and remove);
- transferring entries to another device by QR code;
- export and import of Aegis vaults, plain or encrypted, compatible both ways with the original, plus the Google Authenticator export;
- automatic backups to a folder you choose, and the backup reminder;
- biometric unlock, auto-lock, screen security (the window's privacy mode, on by default as in the original) and the backup password;
- the Settings screens (Appearance, Behavior, Icon packs, Security, Backups, Import & Export, Audit log), About and the licences;
- light and dark themes.

The unit tests cover the code generation (on the RFC 4226 and RFC 6238 test vectors), scrypt (on the RFC 7914 vectors), the vault format against the original's own test vaults, QR codes and transfers, and the list's sorting and grouping.

## What differs from the original

Left out because OpenHarmony has no counterpart, or it was out of the port's scope:

- importing from other authenticator apps (2FAS, andOTP, Authy, Google Authenticator and the rest): only Aegis vaults are imported;
- the quick-settings tiles: OpenHarmony has no API for an app to add its own;
- receiving a code shared from another app, the panic trigger, and the Exit action;
- the Android cloud backup settings;
- dynamic colours: OpenHarmony has no wallpaper-derived palette;
- the scanner has no live preview and no Switch camera: the picture is taken with the system camera, which has its own controls;
- the translations: the port is in English.

**A security difference to know about:** with biometric unlock turned on, the key that unlocks the vault after a biometric check is kept in the app's private files, not in the platform's hardware-backed key store (HUKS) as the original keeps it in the Android Keystore. Anyone who can read the app's private files could then decrypt the vault without the password. Biometric unlock is off by default; with it off, the vault is protected by the password alone, as in the original.

Known rough edges:

- the camera permission prompt and what follows it, and parts of the settings, were built from the original's code alone: the recording of the original stopped there, so there was no screenshot to compare them against;
- the About screen shows the original's links and contacts; report problems with this port here, not to the Aegis developers.

## Build and install

You need the OpenHarmony SDK (API 23) with its native toolchain, the OpenHarmony command-line tools, and the [`oniro-app`](https://www.npmjs.com/package/@oniroproject/oniro-app) CLI.

```sh
oniro-app build          # builds a signed HAP under entry/build/default/outputs/default/
oniro-app app install    # installs it on the connected device or emulator
oniro-app app launch
```

The repository carries no signing material. Before the first build, run `oniro-app sign --bootstrap` to generate development keys; it fills `signingConfigs` in `build-profile.json5` and writes the keys to `signatures/` (git-ignored). Keep that local change to `build-profile.json5` out of commits.

The unit tests are under `entry/src/ohosTest`.

## Releasing

Releases go to the [Oniro App Store](https://store.iparo.app) from GitHub Actions ([`.github/workflows/oniro-store.yml`](.github/workflows/oniro-store.yml)). The shared [`oniro-app-store-actions`](https://github.com/eclipse-oniro4openharmony/oniro-app-store-actions) workflow builds the HAP from the tagged commit, attaches it to a GitHub release and registers it with the store, which marks it *Built from source*. No secrets are stored in the repository.

1. Raise `versionCode` (and `versionName`) in `AppScope/app.json5`; the store accepts only a higher `versionCode` than the last published one.
2. Commit and push to `main`.
3. Tag and push: `git tag v1.0.1 && git push origin v1.0.1`.

CI signs with the SDK's development key. The first release creates the store listing, owned by the GitHub account that pushed the tag, which must have signed in to the store once.

## How it was made

The port was produced by an automated app factory, in runs of its port loop: it reads the Android source and records the app on an emulator, writes a specification (`.factory/appspec.json`), has coding agents implement it slice by slice, and checks the result on a device against the original's recorded behaviour and screenshots. The commit history is the factory's own, with commits after verifications on the device passed; [`docs/run-report.md`](docs/run-report.md) is the first run's record. No code was written by hand.

## Licence and credits

Aegis is by [Beem Development](https://beem.dev/) (Alexander Bakker, Michael Schättgen) and its contributors, licensed under the GNU General Public License v3.0. This port is a derivative work under the same licence; see [LICENSE](LICENSE). The launcher icon is the original's.
