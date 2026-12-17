# Android milestone record — LT8 Milestone 5 (Build Process: release-signed App Bundle)

Record for the first release-signed Android App Bundle (AAB) of BioMap Leyte, built from `sentinel-android`. Earlier records: [Milestone 3](android-lt8-milestone-3-record.md), [Milestone 4](android-lt8-milestone-4-record.md). Acceptance criteria: [android-milestone-acceptance.md](android-milestone-acceptance.md). Like those, this milestone is named after the LT8 handout; it is not one of the A0–A5 acceptance milestones.

**Not uploaded and not published.** Uploading to Google Play, or sharing the AAB, needs the team's approval first.

> **Release candidate: the second AAB, SHA-256 `7f219f71…2a14`** (§1), built from `c4a70f7`. **The first AAB (SHA-256 `58347bda…`) must not be uploaded: the app crashes on every launch** (R8 defect, §4a).

| | |
|---|---|
| Repository / commit | `sentinel-android` `main` @ `c4a70f7` ("Keep Kotlin package layout in R8 to fix release startup crash", committed 2026-12-09 12:01:55 +08:00), on top of `5f90c4b` (release signing config). Working tree clean at build time |
| Built | 2026-12-09 12:08:29 +08:00, by the owner: `.\gradlew.bat :app:bundleRelease` in Windows PowerShell, Oracle JDK 25.0.5.1. (First AAB: 10:28:29 from `5f90c4b`, unusable, §4a) |
| Application identity | `com.makersphere.biomapleyte`, versionCode **1**, versionName **1.0.0**, minSdk 26, targetSdk 36. Unchanged |
| Code shrinking | R8 on (`optimization { enable = true }`) with the rule `-keeppackagenames kotlin.**,kotlinx.**` (§4a). The mapping file is inside the bundle (`BUNDLE-METADATA/…/proguard.map`), R8 map ID `f7269219c41743d192ff6b03ec37eb6ed269a834de3a1708647108df5776815e` |
| Result | **Release candidate ready, pending team approval.** Signed with the upload key and checked (§3). It holds the same R8 code (same map ID) as the release APK that passed all 8 hand-check steps on the SM-A176B (§4b). The password search found no copy outside the signing file, after one Notepad cache was removed (§3 check 4) |

---

## 1. Output

| Item | Value |
|---|---|
**Release candidate (second AAB, from `c4a70f7`):**

| Item | Value |
|---|---|
| Build output | `sentinel-android/app/build/outputs/bundle/release/app-release.aab` (git-ignored; replaced by every release build) |
| Kept copy | `C:\LT8-evidence\milestone-5\app-release.aab`, outside every repository, with `app-release.aab.sha256` beside it |
| Size | 6,577,487 bytes |
| **SHA-256** | `7f219f71dec23353bfd461a2aab4ca12851fcf7422af9739176fb7ff5e6e2a14` (same for the build output and the copy) |

**First AAB (from `5f90c4b`): unusable, kept only as evidence of the crash (§4a).**

| Item | Value |
|---|---|
| Kept copy | `C:\LT8-evidence\milestone-5\app-release-1-CRASHES-do-not-upload.aab`, with its `.sha256` file. Renamed after the crash so it can't be uploaded by mistake |
| Size | 6,577,164 bytes |
| SHA-256 | `58347bdaa2633401ec28266e2b6c182737ba251842734a7e39a85862df3f79e6` |

## 2. Signing

| Item | Value |
|---|---|
| Upload keystore | `sentinel-android/android/app/release-key.p12`, PKCS12, alias `release`, created by the owner with `keytool`. Git-ignored (`*.p12`), never committed |
| Exported certificate | `sentinel-android/android/app/upload_certificate.pem`. Git-ignored (`*.pem`), never committed. This is the upload certificate to register with Google Play App Signing |
| Certificate subject (= issuer, self-signed) | `CN=Mike Aivan Ubay, OU=Android Development, O=Makersphere, L=Baybay City, ST=Leyte, C=PH` |
| Serial / validity | `24fa25aaa5f12e99` / 2026-12-09 09:40:35 +08:00 to 2054-04-26 09:40:35 +08:00 |
| Key / signature | 2048-bit RSA / SHA384withRSA |
| **SHA-256 fingerprint** | `67:41:F0:3E:78:79:71:2B:D6:74:A0:6E:98:23:B7:E8:0A:26:93:87:6B:5D:04:BE:D2:2C:3B:DD:F9:5D:1C:C8` |
| SHA-1 fingerprint | `16:3A:71:A6:94:63:68:76:1F:AD:4A:4F:BD:BF:EE:B3:8F:74:AF:5C` |

**Where the passwords live.** Never in a repository, never printed, never given to anyone else:
- **File:** `C:\LT8-secrets\biomap-leyte-signing.properties`, with plain `storePassword=` / `keyPassword=` lines. `keyPassword` empty means "same as the store password", as for a PKCS12 key.
  - The folder is outside the user folder, because `C:\Users\ASUS` is itself an (empty, accidental) git repository. Access is limited to the owner's Windows account (`icacls`, inheritance removed).
  - The owner typed the password into the file in Notepad.
- **How the build finds it:** the user environment variable `BIOMAP_SIGNING_PROPERTIES` holds the file's path; `-Pbiomap.signing.file=<path>` also works.
- **In `app/build.gradle.kts`:**
  - Only release packaging (`bundleRelease`, `assembleRelease`, `build`, …) reads the file. Debug builds, unit tests, device tests and lint never need it: 197 unit tests and `assembleDebug` passed without it.
  - `checkReleaseSigning` stops a release build in seconds with a clear message when the variable, the file or the password is missing. Checked before the password existed: *"BIOMAP_SIGNING_PROPERTIES is not set …"* and *"storePassword is empty in C:\LT8-secrets\… "*.
  - That task is incompatible with Gradle's configuration cache, so nothing from a release build is cached. The owner's build reported the cache entry as discarded.
  - `verifyReleaseSignature` runs after `bundleRelease` and fails unless every entry of the AAB is signed with `upload_certificate.pem`.
- **`.gitignore` covers:** `*.jks`, `*.keystore`, `*.p12`, `*.pem`, `keystore.properties`, `key.properties`, `*signing*.properties`, and credentials files directly in `app/` and `android/app/`.

## 3. Checks on the AAB

Run on both AABs: the first on 2026-12-09 at about 10:35, and the release candidate at about 12:10. Results are the same unless noted.

| # | Check | Result |
|---|---|---|
| 1 | AAB signer = exported certificate | **Pass (both).** `keytool -printcert -jarfile app-release.aab` and `keytool -printcert -file upload_certificate.pem` give the same subject, serial `24fa25aaa5f12e99`, SHA-256 and SHA-1. For the first AAB the build's own `verifyReleaseSignature` reported the same SHA-256 |
| 2 | Signature intact | **Pass (both).** `jarsigner -verify`: `jar verified.` (exit 0). Expected warnings: the certificate is self-signed (normal for an upload key), and there is no timestamp. jarsigner also notes that Java's streaming reader sees the entries as unsigned, because AGP writes `META-INF/` signature files at the end of the bundle; this doesn't affect the signature |
| 3 | Identity unchanged | **Pass (both).** Release merged manifest: `package="com.makersphere.biomapleyte"`, versionCode 1, versionName 1.0.0, minSdk 26, targetSdk 36. Permissions: `CAMERA`, `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION`, and the app's own `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`; no `INTERNET` |
| 3b | Same code as the phone-tested APK (release candidate) | **Pass.** The R8 configuration has `-keeppackagenames kotlin.**,kotlinx.**`; the bundle's mapping keeps `CollectionsKt__IteratorsJVMKt` in `kotlin.collections`. The bundle's mapping file is byte-identical to `outputs/mapping/release/mapping.txt` (SHA-256 `18a9bd2b…76a0`), and its R8 map ID `f7269219…815e` is the same as in the dex of the APK that passed §4b |
| 4 | Password not written anywhere | **Pass, after one fix** (details below the table). No copy in any repository, commit, build output, Gradle or IDE log, PowerShell history, evidence folder or Temp. One real copy was found in Notepad's saved tabs and removed by the owner |
| 5 | Checksum | Recorded in §1 |

**Check 4 in detail (2026-12-09, run by the owner).**

The script is `C:\LT8-evidence\tools\scan_secret.py`, outside every repository:
- It reads the password from the signing file only while it runs, and prints only paths and match counts, never the password or any part of it.
- It searches for the password as UTF-8, UTF-16 and JSON-escaped text.
- git gets the password on its input, never on a command line.
- The assistant wrote it and the owner reviewed and ran it. Claude Code's permission check refused to let the assistant read the secret itself.

**First run: 4 places.**
- **A real copy:** one of Notepad's saved-tab files (`…\Microsoft.WindowsNotepad_…\LocalState\…`). Windows 11 Notepad keeps the contents of open tabs on disk, so the open tab of the signing file was cached there. The owner closed that tab; the other Notepad tabs were left as they are.
- **Three binary files**, all checked as coincidence (below).

**Second run (final):**

| Searched | Files | With matches |
|---|---|---|
| Working trees, including git-ignored `build/` and `.gradle/`: sentinel-android / -api / -specs / -web | 3,178 / 78 / 40 / 34 | 0 |
| Every commit: sentinel-android / -api / -specs / -web | 22 / 35 / 24 / 9 commits | 0 |
| Gradle user folder (without downloaded libraries and Gradle distributions) | 75,542 (5 unreadable or too big) | 1: the JDK's `lib\modules` |
| Android Studio, `%LOCALAPPDATA%` | 2,363 (3 unreadable or too big) | 2: `caches\gemini\kb\dac.zip`, `index\stubs\Stubs.storage.values` |
| Android Studio, `%APPDATA%` | 57 (1 unreadable or too big) | 0 |
| Notepad saved tabs | 244 | **0** |
| PowerShell history | 1 | 0 |
| `C:\LT8-evidence` | 3,118 | 0 |
| Temp folder | 7,973 (32 unreadable or too big) | 0 |

**Why the three binary matches are coincidence.** Every one of these files was last changed before the password existed. The keystore was created at 09:40:36 on 2026-12-09, and the signing file last saved at 10:23:15. The assistant read only the files' dates, not the password.

| File | Last changed | Matches |
|---|---|---|
| `C:\Users\ASUS\.gradle\jdks\eclipse_adoptium-25-amd64-windows.2\lib\modules` (JDK, 145 MB) | 2026-12-05 17:56:45 | 1 |
| `%LOCALAPPDATA%\Google\AndroidStudio2026.2.2\caches\gemini\kb\dac.zip` (40 MB) | 2026-11-14 14:51:36 | 3 |
| `%LOCALAPPDATA%\Google\AndroidStudio2026.2.2\index\stubs\Stubs.storage.values` (153 MB) | 2026-12-09 07:21:41 | 13 |

**Lesson for the next signing setup:** close the Notepad tab after saving a secret, or use an editor that doesn't keep tab contents.
| — | Build warnings | `stripReleaseDebugSymbols` could not strip three native libraries from dependencies (`libandroidx.graphics.path.so`, CameraX's `libimage_processing_util_jni.so` and `libsurface_util_jni.so`). They ship unstripped, so slightly larger; no effect on behavior |

## 4a. Release build on the SM-A176B: crash on launch (defect)

**Found:** 2026-12-09.
- **Build:** release APK from the same commit `5f90c4b`, built by the owner with `.\gradlew.bat :app:assembleRelease`. SHA-256 `28b07c2807e0cf8fe3f87cbc12ab0a0f0464d50c826d55a7e05a01bf553cf40d`, signed with the upload key (`apksigner`: v2, signer SHA-256 `6741f03e…1cc8`).
- **Install:** the debug app was uninstalled (approved), then the APK was installed at 11:39:34 (phone time); the installed file is byte-identical, and the app is not debuggable.
- **Result:** the app didn't open. The crash log shows the same fatal exception on every launch (11:42:58, 11:43:01, …), before any screen:

```
java.lang.RuntimeException: Unable to get provider androidx.startup.InitializationProvider
Caused by: java.lang.IllegalAccessError: Class kotlin.collections.h extended by class az is inaccessible
    at androidx.lifecycle.ProcessLifecycleInitializer.dependencies
```

**Root cause.** `kotlin.collections.CollectionsKt` is a Kotlin multi-file class: a chain of package-private parts that inherit from each other.
- R8 9.5.29 (AGP 9.5.1, `optimization { packageScope = androidx/kotlin/kotlinx }`) moved one part, `CollectionsKt__IteratorsJVMKt`, into the root package as `az`.
- It left its parent part `CollectionsKt__CollectionsKt` behind in `kotlin.collections` as `h`, still package-private.
- So `az` cannot load. The same split existed for `kotlinx.coroutines.flow.FlowKt`, which the app uses for every Draft list.
- It wasn't caught earlier because debug builds and all tests run without R8, and no release build had run on a phone (known issue K-6, acceptance A5-1).

**Fix (committed by the owner as `c4a70f7`, "Keep Kotlin package layout in R8 to fix release startup crash"):**
- New file `app/src/main/keepRules/kotlin-packages.keep`, with the rule `-keeppackagenames kotlin.**,kotlinx.**`. Kotlin classes stay in their own packages; they are still shrunk, optimized and renamed.
- `app/build.gradle.kts` gets one comment pointing to the folder.
- AGP 9.5 reads this folder only for files ending in `.keep`; a `.pro` file there was silently ignored at first.

**Checked on the computer** (`:app:minifyReleaseWithR8`, which doesn't sign, so no password is read):
- the rule is in R8's configuration
- `CollectionsKt__IteratorsJVMKt` → `kotlin.collections.t` (same package)
- 0 `kotlin.*` and 0 `kotlinx.*` classes leave their package (126 before)
- 0 of 15 multi-file class groups are split across packages (2 before)

On the phone: passed (§4b).

## 4b. Fixed release build on the SM-A176B: hand check passed

**Build:** release APK built by the owner from `c4a70f7` (`.\gradlew.bat :app:assembleRelease`, working tree clean), 2026-12-09 12:03:05.
- Size 3,875,768 bytes; SHA-256 `20e39d53f924bd2c27bbe6194dfa9abb079b131d940eaff5ba4a7cb38125c231`.
- Signed with the upload key (`apksigner`: signer SHA-256 `6741f03e…1cc8`).
- `com.makersphere.biomapleyte`, versionCode 1, versionName 1.0.0.
- R8 configuration includes `-keeppackagenames kotlin.**,kotlinx.**`, and `CollectionsKt__IteratorsJVMKt` stays in `kotlin.collections`.

**Install:** `adb install -r` over the crashing build at 12:04:04 (phone time), with only the SM-A176B attached. Same signature, so nothing was uninstalled. The installed file is byte-identical to the APK, and the app is not debuggable.

**Owner's hand check** (owner's notes: none). The phone-log column is from `logcat` events and main log; the crash log was cleared at the install and was still empty afterwards.

| # | Step | Owner | Phone log |
|---|---|---|---|
| 1 | Opens on Welcome; **Get started** → My Observations, "No drafts yet" | ok | First start 12:04:14, after the install; no crash, no fatal error |
| 2 | Record a sighting: camera and location allowed, photo taken → editor with "Draft saved on this phone" | ok | Camera popup 12:04:35, location popup 12:04:37; 1 photo taken |
| 3 | Bird, a note, **Save** → My Observations with "Draft saved" and the photo thumbnail | ok | Inside the app; no event to check |
| 4 | Draft reopened: Bird and the note kept; **Use my current location**, **Save** | ok | Inside the app; no event to check |
| 5 | Rotated on the editor and on My Observations: nothing lost | ok | Landscape 12:05:40, portrait 12:06:08; `MainActivity` rebuilt each time |
| 6 | Profile → back → My Observations; back → home screen; reopen → My Observations | ok | Sent to the background without leaving (12:06:13), resumed 12:06:17 |
| 7 | Draft deleted (confirmed) → "No drafts yet" | ok | Inside the app; no event to check |
| 8 | No crashes; nothing wrong or different from the debug app | ok | Crash log empty after the check (12:07) |

**Result: passed.** The R8 release code runs the whole Draft journey on the phone. Acceptance A5-1 asks for the full flow, including sign-in, consent, sync and status, which don't exist yet (K-1, K-2), so A5-1 stays open for those parts.

## 4. Still to do

| # | Step | Who |
|---|---|---|
| 4a | ~~Password search (§3 check 4)~~ **Done 2026-12-09** by the owner with `C:\LT8-evidence\tools\scan_secret.py`: one Notepad copy removed; otherwise only coincidental matches in three binary files older than the password (§3) | — |
| 4b | ~~Release build on the phone~~ **Done 2026-12-09:** the first attempt crashed (§4a); the fixed build from `c4a70f7` passed (§4b) | — |
| 4b2 | ~~Rebuild the AAB from the fixed commit~~ **Done 2026-12-09:** built by the owner from `c4a70f7` at 12:08:29, checked (§3), copied (§1) | — |
| 4c | Team approval before any upload or publication; then register `upload_certificate.pem` in Play App Signing | Team |

---

## 5. Release notes — BioMap Leyte 1.0.0 (1)

First release build. Everything stays on the phone; nothing is uploaded yet.

- **Record a sighting:** take a photo of an animal; it is saved right away as a Draft on your phone, even without signal. Your location is added once if it can be found.
- **Edit the Draft:** choose a category, add names and notes, set or type a location, mark it as a sensitive species. Save takes you back to My Observations.
- **My Observations:** your Drafts, newest first, with what each still needs before it can be submitted. Open one to edit it, or delete it.
- **Getting started:** "Get started" opens the app without an account; later launches go straight to My Observations.
- **Works offline:** the whole flow works in airplane mode.
- **Accessibility:** screen reader labels throughout, 48 dp touch targets, and text up to 200 %.

## 6. Known issues

| # | Issue | Impact | Next step |
|---|---|---|---|
| K-1 | **Offline only; no sign-in yet.** "I already have an account" opens a disabled sign-in screen | No account can be used | A1 (E-1 – E-3) |
| K-2 | **No sync yet.** Drafts are never uploaded; nothing reaches reviewers or the public map | Sightings stay on the phone | A3 (E-5, E-6) |
| K-3 | Drafts are lost if the phone is lost, the app is uninstalled or its data is cleared. They are deliberately excluded from backups, because they hold exact locations | Data loss risk until sync exists | A0 R-A0-5; A3 |
| K-4 | The in-app Privacy Notice is a placeholder and doesn't yet describe on-device data (Drafts with exact locations, photos, the "Get started" choice) | Transparency gap; must be fixed before a public release | Audit O-4 / R-7, A0 R-A0-6 (`sentinel-web` with Android input) |
| K-5 | Tested only on one Samsung SM-A176B (Android 16); Android 8–15, tablets and other makers only on the computer (Robolectric) | Old-device or other-maker problems may not show | Milestone 4 R-M4-1 – R-M4-3 |
| K-6 | ~~The release (R8) build has not run on a phone yet~~ It ran and crashed on launch (§4a); fixed in `c4a70f7`, and the fixed build passed on the SM-A176B (§4b). The first AAB is still unusable | Only builds from `c4a70f7` or later are usable | §4 step 4b2 |
| K-7 | versionCode is 1. Every later upload needs a higher versionCode, and release tags follow `deployment/git-guidelines.md` | — | A5-5 |
| K-8 | Closing Android's permission popup without choosing shows "blocked" once; a photo left in "Draft not saved" when the app is killed stays as a spare file | Minor | Milestone 3 M3-3, M3-4 |
| K-9 | 25 lint warnings (dependency versions, unused template colors) | None on behavior | Milestone 4 §6 |
| K-10 | Three native libraries ship unstripped (§3) | Slightly larger download | Accept, or strip when the NDK is set up |
