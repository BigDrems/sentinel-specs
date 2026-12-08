# Android milestone record — A0: local Draft journey

Record for the `sentinel-android` baseline and its first user journey. Criteria live in [android-milestone-acceptance.md](android-milestone-acceptance.md) (A0); open audit items in [traceability-audit.md](traceability-audit.md).

| | |
|---|---|
| Repository / commit | `sentinel-android` `main` @ `a40a16d`, plus the D-A0-2 and D-A0-3 changes in the working tree (not committed) |
| Recorded | 2026-12-08 |
| Journey | Open the app → **Get started** (local-only mode) → capture a photo with location → Draft saved → Draft listed in **My Observations** |
| Out of scope | Real sign-in, Consent, sync, uploads, server status (milestones A1–A4) |
| Result | Builds; 85 JVM tests pass; journey verified by the owner on the SM-A176B (see §5). Decisions D-A0-1 – D-A0-4 taken 2026-12-08 (§6) |

---

## 1. Project identity (preserve)

| Item | Value | Where |
|---|---|---|
| `applicationId` | `com.makersphere.biomapleyte` | `app/build.gradle.kts` |
| `namespace` / Kotlin package | `com.makersphere.biomapleyte` | `app/build.gradle.kts`, `app/src/main/java/com/makersphere/biomapleyte/` |
| Launcher label | `BioMap Leyte` | `app/src/main/res/values/strings.xml` |
| `versionCode` / `versionName` | `1` / `"1.0.0"` | `app/build.gradle.kts`. Changed from `"1.0"` on 2026-12-08 (D-A0-2) |
| Internal code names kept | Gradle root project `Sentinel`, `SentinelApplication`, `Theme.Sentinel`, database file `sentinel.db` | Not user-facing; renaming `sentinel.db` would need a data migration |

## 2. Toolchain and SDK versions

All library and plugin versions are pinned in `gradle/libs.versions.toml`; the Gradle distribution is pinned with a SHA-256 checksum in `gradle/wrapper/gradle-wrapper.properties`.

| Component | Version | Notes |
|---|---|---|
| `compileSdk` | 36 | Written as `compileSdk { version = release(36) }` (AGP 9 DSL); same value as `compileSdk = 36` |
| `targetSdk` | 36 | |
| `minSdk` | 26 | Android 8.0 |
| Gradle (wrapper) | 9.6.0 | `distributionSha256Sum` pinned |
| Android Gradle Plugin | 9.5.1 | Compiles Kotlin itself (AGP 9 built-in Kotlin); no `org.jetbrains.kotlin.android` plugin is applied |
| Kotlin (Kotlin Gradle plugin used for app code) | 2.2.10 | Set by the `kotlin` version in the catalog; Compose compiler plugin 2.2.10. Gradle's own embedded Kotlin (2.3.21) only compiles build scripts |
| KSP | 2.3.15 | Room annotation processing |
| Java bytecode | 11 | `sourceCompatibility` / `targetCompatibility` |
| JDK running Gradle | Java 25; team standard **Oracle JDK 25** | Team standard (D-A0-1): each developer installs Oracle JDK 25 (LT8 Procedure 1) and points `JAVA_HOME` at it. The build does not lock the vendor: `gradle/gradle-daemon-jvm.properties` keeps `toolchainVersion=25` with no vendor, so any Java 25 still builds. Verified 2026-12-08 with Oracle JDK 25.0.5.1 (the Gradle daemon ran from `C:\Program Files\Java\jdk-25.0.5.1`) |
| Compose BOM | 2026.02.01 | Supplies Compose UI and Material 3 |
| Material 3 | from the BOM | `MaterialTheme` + `lightColorScheme` in `ui/theme/Theme.kt` |
| CameraX | 1.6.1 | `camera-camera2`, `camera-lifecycle`, `camera-compose` |
| Room | 2.8.5 | Schema exported to `app/schemas/` (v1 committed) |
| Play services location | 21.4.0 | One-shot `getCurrentLocation` |
| Lifecycle | 2.9.4 | One catalog version (`lifecycle`) for `lifecycle-runtime-ktx`, `lifecycle-runtime-compose`, and `lifecycle-viewmodel-compose` (D-A0-3). Every `androidx.lifecycle` module already resolved to 2.9.4, so the shipped libraries did not change |
| Activity Compose / Core KTX | 1.8.0 / 1.10.1 | |
| Tests | JUnit 4.13.2, Robolectric 4.18.1, Compose `ui-test-junit4` (BOM) | JVM tests run without a phone |

### Dependencies

Runtime dependencies are limited to Compose (UI, graphics, Material 3, tooling preview), Activity Compose, Core KTX, Lifecycle (runtime, runtime Compose, ViewModel Compose), CameraX (3 artifacts), Play services location, and Room. Each is used by the journey. No network, analytics, crash-reporting, or DI library is included. No new library entered the build: `lifecycle-runtime-compose` was already on the classpath through other libraries and is now declared because four screens call `collectAsStateWithLifecycle` directly (D-A0-3).

### Secrets

None are tracked. `local.properties` (holds only `sdk.dir`) is git-ignored and not in the index. No API key, URL secret, keystore, or `google-services.json` exists in the repository. The app has no `INTERNET` permission (audit O-6). `.gitignore` ignores signing material: `*.jks`, `*.keystore`, `*.p12`, `keystore.properties`, and `/app/upload_certificate.pem` (D-A0-3).

## 3. Journey: screens, state holders, data functions, endpoints

| Step | Screen (Compose) | State holder | Data / repository functions | Backend endpoint |
|---|---|---|---|---|
| 1. Open the app | `WelcomeScreen` (`ui/screens/Onboarding.kt`), started by `SentinelApp` in `MainActivity.kt` | `Navigator` (`navigation/Navigation.kt`), saved with `rememberSaveable` | — | none |
| 2. Get started (local-only) | `WelcomeScreen.onGetStarted` → `nav.reset(HomeRoute)`; `HomeRoute` = `Route.FieldLog` while `EXPLORE_ENABLED = false` | `Navigator` | — | none. No session is created; Profile says "Not signed in" |
| 3. Capture a photo with location | `CaptureScreen` (`ui/screens/CaptureScreens.kt`), opened from the bottom bar camera button or the empty-list button | `CaptureViewModel` (`uiState: StateFlow<CaptureUiState>`; `runCamera`, `runLocation`, `takePhoto`) | `LocationReader.readOnce()` (one fix, 15 s timeout, fine or coarse); CameraX `ImageCapture.takePicture` writes `filesDir/observations/<uuid>.jpg` | none |
| 4. Draft saved | Camera page is replaced by `DraftEditorScreen` for the new Draft (`Navigator.openNewDraft`) | `CaptureViewModel.onSaved` → `afterDraftSaved`; `EditDraftViewModel` for edits | `DraftRepository.createFromPhoto(photo, observedAt, location)` → `DraftDao.upsertDraft` (one transaction: `observation` + `observation_media` rows). Edits: `DraftRepository.update` → `DraftDao.upsertIfExists` | none |
| 5. See it in My Observations | `FieldLogScreen` (`ui/screens/FieldLogScreen.kt`), reached by Back from the editor or the My Observations tab | `FieldLogViewModel` (`uiState` from `DraftRepository.drafts`) | `DraftRepository.drafts` → `DraftDao.observeDrafts()` (newest first); status text from `missingForSubmit` | none |
| (Profile count) | `ProfileScreen` → `ProfileContent` | `ProfileViewModel.draftCount` | `DraftRepository.draftCount` → `DraftDao.observeCount()` | none |

Storage and privacy behaviour in this journey:

- Photos and the Room database stay in app-private storage. `allowBackup="false"`, and `data_extraction_rules.xml` / `backup_rules.xml` exclude `sentinel.db*` and `observations/` from cloud backup and device transfer.
- Location is read once, in the foreground, only while the camera is open. `DraftObservation.toString()` hides coordinates and notes so they don't reach logs.
- A photo is saved without location if no fix is available; the Draft then shows "Needs: … location".

### Endpoints: planned, not implemented in the app

The Android app makes no network calls in this milestone. These API routes are planned for later milestones (IDs from [traceability-audit.md §4](traceability-audit.md)):

| ID | Route | API state on 2026-12-08 | App milestone |
|---|---|---|---|
| E-1 | `GET /v1/privacy-notice` | In open PR #23 (`sentinel-api` `feature/6-privacy-consent-profile`), not merged | A1 |
| E-2 | `GET /v1/me` | PR #23 | A1, A2 |
| E-3 | `POST /v1/me/consent` | PR #23. Body is `{privacyNoticeUuid, acceptPrivacyNotice: true, acceptLicense: true, displayName, attributionPreference}`; the server sets the timestamps | A1 |
| E-4 | `PATCH /v1/me` | PR #23 | A2 |
| E-5 | `POST /v1/uploads` | Not implemented (described in `sentinel-api/CLAUDE.md` only) | A3 |
| E-6 | Observation sync (issue #9) | Not implemented | A3 |
| E-7 / E-8 | Own Observations pull, edit, withdraw | Not implemented | A4 |
| E-9 | `POST /v1/me/observations/{uuid}/ai/retry` | On `main` (synchronous; `AI_ANALYSIS_COMPLETED` / `AI_ANALYSIS_UNAVAILABLE`) | A4 |

## 4. Build and test path

Prerequisites: Oracle JDK 25 for Gradle, installed per LT8 Procedure 1 with `JAVA_HOME` pointing at it (team standard, D-A0-1), Android SDK platform 36 (path in the ignored `local.properties`), network on first run to download the Gradle distribution and dependencies.

```sh
# From sentinel-android/
./gradlew :app:assembleDebug          # debug APK: app/build/outputs/apk/debug/app-debug.apk
./gradlew :app:testDebugUnitTest      # JVM tests (Room, Compose UI via Robolectric); no phone needed
./gradlew :app:testDebugUnitTest --rerun   # force a real run when Gradle reports the task up to date
```

On Windows, `gradlew.bat` with the same tasks. If `java` on `PATH` is older than 17, set `JAVA_HOME` to the Oracle JDK 25 folder (for example `C:\Program Files\Java\jdk-25.0.5.1`) first.

After installing Oracle JDK 25, run `./gradlew --stop` once. Gradle reuses any running daemon that is Java 25 of any vendor, including a JDK it downloaded itself into `~/.gradle/jdks` (seen on 2026-12-08: builds kept running on Eclipse Temurin 25 until the daemon was stopped).

Device run: Android Studio → Run `app` on the **SM-A176B** only (no emulator results are accepted; acceptance §1). There are no instrumented tests beyond the template `ExampleInstrumentedTest`.

### Results on 2026-12-08 (`a40a16d`)

| Check | Result |
|---|---|
| `:app:assembleDebug` | BUILD SUCCESSFUL |
| `:app:testDebugUnitTest --rerun` | 85 tests, 0 failures, 0 skipped |

| Test class | Tests | Journey step covered |
|---|---|---|
| `NavigatorTest` | 12 | 2 (Get started lands on My Observations), 4 (camera replaced by editor), hidden routes unreachable |
| `OnboardingScreensTest` | 6 | 1–2 (Welcome buttons; sign-in disabled) |
| `CaptureFlowTest` | 5 | 3–4 (`afterDraftSaved`, capture → editor) |
| `DraftRepositoryTest` | 11 | 4–5 (`createFromPhoto` with and without location, newest first, count, delete) on an in-memory Room database |
| `DraftValidationTest` | 7 | 5 (what a Draft still needs) |
| `FieldLogTextTest` | 15 | 5 (row status and location text; never shows coordinates) |
| `DraftFormTest` | 23 | 4 (editor form) |
| `ProfileContentTest` | 5 | Profile count, "Not signed in" |
| `ExampleUnitTest` | 1 | template |

### Results on 2026-12-08 after the decision changes (`a40a16d` + working tree)

Run with Oracle JDK 25.0.5.1 (launcher and daemon), `--rerun-tasks`.

| Check | Result |
|---|---|
| `:app:assembleDebug` | BUILD SUCCESSFUL; APK reports `versionCode='1' versionName='1.0.0'` (`aapt2 dump badging`) |
| `:app:testDebugUnitTest` | 85 tests, 0 failures, 0 errors, 0 skipped (same classes and counts as above) |
| Lifecycle resolution (`:app:dependencies`, `debugRuntimeClasspath`) | Every `androidx.lifecycle` module 2.9.4, as before the change |

Not covered by automated tests: CameraX capture and the location fix (device only), `FieldLogViewModel`, and the rendered My Observations list (risk R-A0-2).

## 5. Device verification

The owner ran the journey on the SM-A176B from Android Studio on 2026-12-08: Welcome → sign-in screen disabled → Get started → capture → Draft saved → Profile shows "Not signed in" and the real Draft count (audit §12, O-7). That run was on the working tree that was then committed as `a40a16d`.

Still to record for this commit, per acceptance §1: build type, the phone's Android and One UI versions, and that the new Draft appears in My Observations with its location status.

## 6. Assumptions, drift, risks, and decisions

### Assumptions

- A-1: The owner's 2026-12-08 device run covers commit `a40a16d` (the same changes, committed afterwards).
- A-2: "Save a Draft" in the journey is the automatic save on capture (`createFromPhoto`); the editor's Save button is an optional extra step.
- A-3: "Standard Oracle JDK" applies to the JDK that runs Gradle; app bytecode stays at Java 11. Confirmed by D-A0-1.

### Drift

| ID | What | Where | Status |
|---|---|---|---|
| DR-1 | The milestone brief specifies `versionName = "1.0.0"`; the project had `"1.0"`. | `app/build.gradle.kts` | **Resolved 2026-12-08** (D-A0-2): now `"1.0.0"` |
| DR-2 | The brief writes `compileSdk = 36`; the project uses the AGP 9 form `compileSdk { version = release(36) }`. Same value, no change needed. | `app/build.gradle.kts` | No change needed |
| DR-3 | The brief asks for a standard Oracle JDK; the daemon criteria accept any vendor, and when this record was first written the only installed JDK 17+ was JetBrains Runtime 25. The `PATH` `java` is Oracle JRE 1.8, which cannot run Gradle 9. | `gradle/gradle-daemon-jvm.properties`, local machine | **Resolved 2026-12-08** (D-A0-1): Oracle JDK 25 is the documented team standard; the vendor is deliberately not locked in the build |
| DR-4 | [android-milestone-acceptance.md](android-milestone-acceptance.md) still says A0-1–A0-3 are "uncommitted" and §1 says 74 JVM tests; they are committed (`a40a16d`) and the count is 85. | sentinel-specs | **Resolved 2026-12-08** (D-A0-4): acceptance doc updated |
| DR-5 | Audit E-3 lists the old consent body (`noticeUuid`, `licenseAccepted`, `publicAttributionEnabled`); PR #23 uses `privacyNoticeUuid`, `acceptPrivacyNotice`, `acceptLicense`, `attributionPreference`. | [traceability-audit.md](traceability-audit.md) | **Resolved 2026-12-08** (D-A0-4): audit E-3 updated |
| DR-6 | Audit E-9 and acceptance A4-4 expect `POST …/ai-analysis` returning `AI_ANALYSIS_QUEUED`; the API on `main` has synchronous `POST /v1/me/observations/{uuid}/ai/retry`, and `AI_ANALYSIS_QUEUED` is not in the operation code registry. | sentinel-specs vs `sentinel-api` | **Open** (D-A0-4): for the AI (#10) owner to decide; audit O-8. A4-4 and E-9 are unchanged until then |
| DR-7 | `sentinel-android/AGENTS.md` is one line and states no Kotlin, Compose, or Material 3 conventions; this record follows the existing code instead. | `sentinel-android` | Open |

### Risks

| ID | Risk | Mitigation | Status |
|---|---|---|---|
| R-A0-1 | Builds on different machines use different JDK vendors (any-vendor Java 25), so "it builds" is not reproducible to the vendor. | Oracle JDK 25 is the team standard (D-A0-1); run `./gradlew --stop` after installing it (§4). | **Accepted** (D-A0-1): the vendor stays unlocked by decision, so the build itself does not enforce the standard |
| R-A0-2 | My Observations list rendering and `FieldLogViewModel` have no automated test; a regression in step 5 would be caught only on the device. | Add a Robolectric test of `FieldLogScreen` with a fake repository. | **Resolved in the working tree** (LT8 Procedure 5 Milestone 3, as decided 2026-12-08): `FieldLogViewModelTest` (8) and `FieldLogScreenTest` (6); see [android-lt8-milestone-3-record.md](android-lt8-milestone-3-record.md) |
| R-A0-3 | `lifecycle-runtime-compose` (`collectAsStateWithLifecycle`, used in 4 files) is not declared; it arrives through another library. Lifecycle versions are skewed (2.6.1 vs 2.9.4). | Declare it and align Lifecycle versions in one deliberate dependency change. | **Resolved 2026-12-08** (D-A0-3) |
| R-A0-4 | `.gitignore` has no keystore patterns (`*.jks`, `*.keystore`, `keystore.properties`). Release signing (A5) could commit a key by accident. | Add the patterns before any signing setup. | **Resolved 2026-12-08** (D-A0-3) |
| R-A0-5 | Sensitive-species Draft locations exist only on the phone; losing or wiping the phone loses unsynced Drafts (backup is deliberately off). | Expected until sync (A3); tell users in the Privacy Notice and UI. | Open |
| R-A0-6 | The Privacy Notice does not yet describe on-device data (Drafts, photos, capture-time location). | Audit follow-up; update before any public release. | Open (audit O-4) |

### Decisions (project owner, 2026-12-08)

| ID | Question | Options considered | Decision |
|---|---|---|---|
| D-A0-1 | Which JDK runs Gradle | (a) Oracle JDK 25, pinned by vendor in `gradle-daemon-jvm.properties`; (b) Oracle JDK 21 LTS with `toolchainVersion=21`; (c) keep "Java 25, any vendor" and drop the Oracle requirement. Each team machine needs the chosen JDK installed. | **Oracle JDK 25 is the team standard**; each developer installs it (LT8 Procedure 1) and uses it for Gradle. The toolchain stays at Java 25 with no vendor lock (`gradle-daemon-jvm.properties` unchanged) |
| D-A0-2 | `versionName` | Change `"1.0"` to `"1.0.0"` as in the brief, or keep `"1.0"`. Release tags use `ACN.01.0.00Z` regardless. | **`versionName = "1.0.0"`**; `versionCode` stays `1` |
| D-A0-3 | Dependency hygiene (R-A0-3, R-A0-4) | Fix now as a small separate change, or defer to A5. | **Fixed now**: `lifecycle-runtime-compose` declared; Lifecycle aligned to one version (2.9.4); `.gitignore` signing patterns added |
| D-A0-4 | Spec drift DR-4 – DR-6 | Update the acceptance doc and audit now, or when A1/A4 start. | **DR-4 and DR-5 updated now. DR-6 recorded as open item O-8 for the AI (#10) owner**; AI criteria not changed |
| R-A0-2 | When to add the My Observations test | Next change that touches it, or a set milestone | **LT8 Procedure 5 Milestone 3 (Application Development)**, the next handout milestone |
