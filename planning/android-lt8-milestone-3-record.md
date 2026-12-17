# Android milestone record — LT8 Procedure 5 Milestone 3 (Application Development)

Record for the first complete user journey in `sentinel-android`, built on the A0 baseline ([android-milestone-a0-record.md](android-milestone-a0-record.md)). Acceptance criteria: [android-milestone-acceptance.md](android-milestone-acceptance.md); audit IDs (`E-`, `O-`, `D-`): [traceability-audit.md](traceability-audit.md). This milestone is named after the LT8 handout; it is not one of the A0–A5 acceptance milestones.

| | |
|---|---|
| Repository / commit | `sentinel-android` `main` @ `a5530a0`, plus the changes in §9 in the working tree (not committed) |
| Recorded | 2026-12-08 |
| Journey | Clean launch → Welcome → **Get started** (local-only) → camera permission → photo with a one-shot location → Draft saved → Draft editor → **the Draft is listed in My Observations** |
| Observable outcome | The saved Draft appears in My Observations (category, time, location accuracy or "No location", what it still needs) |
| Network | None. No endpoint is called; no `INTERNET` permission (audit O-6) |
| Out of scope | Sign-in, Consent, sync, uploads, server status (A1–A4) |
| Result | `testDebugUnitTest` 132 passed; `assembleDebug` successful; `connectedDebugAndroidTest` on the SM-A176B **2 passed** (twice in a row), after fixing a camera threading bug it found (§5) |

---

## 1. Journey: screens, state holders, data functions

| Step | Screen | State holder | Data functions | Endpoint |
|---|---|---|---|---|
| 1. Clean launch | `WelcomeScreen` (`ui/screens/Onboarding.kt`) | `Navigator` (`navigation/Navigation.kt`) | — | none |
| 2. Get started | → `FieldLogScreen` (My Observations, empty) | `Navigator.reset(HomeRoute)` | — | none |
| 3. Camera permission | `CaptureScreen` → `CameraPermissionNeeded` (`ui/screens/CaptureScreens.kt`) | `permissionAccess()` (`ui/screens/PermissionAccess.kt`) | — | none |
| 4. Photo + location | `CameraContent`, `LocationHelp`, `CaptureProblemCard` | `CaptureViewModel` (`CaptureUiState`, `LocationStatus`) | `LocationReader.readOnce()`, `isLocationOn()` (`location/LocationReader.kt`); CameraX `takePicture` → `filesDir/observations/<uuid>.jpg` | none |
| 5. Draft saved | Camera replaced by `DraftEditorScreen`, which shows "Draft saved on this phone" once | `CaptureViewModel.saveDraft`; `Navigator.openNewDraft` → `Route.DraftEditor(uuid, justSaved = true)`; `EditDraftViewModel.open(…, justSaved)` | `DraftRepository.createFromPhoto` → `DraftDao.upsertDraft` (one transaction) | none |
| 6. Edit and save (optional) | `DraftEditorScreen` | `EditDraftViewModel` | `DraftRepository.getDraft`, `update` → `DraftDao.upsertIfExists` | none |
| 7. Outcome | `FieldLogScreen` → `FieldLogContent` | `FieldLogViewModel` (`uiState`, `message`) | `DraftRepository.drafts` → `DraftDao.observeDrafts()` (newest first); `delete` | none |

---

## 2. States per screen

"Unit" and "UI" tests run on the computer (`testDebugUnitTest`, Robolectric for UI). "Device" means the SM-A176B.

### Camera permission
| State | What the user sees | Verified by |
|---|---|---|
| Asking | Android's permission popup | Device (manual, §6) |
| Denied, can ask again | "Camera access needed"; **Allow camera**, **Open Settings**, Close | `CaptureStatesTest.cameraCanAsk_offersAllowAndSettings`; device |
| Blocked ("don't ask again") | "Camera is blocked" + steps; **Open Settings** only | `PermissionAccessTest`, `CaptureStatesTest.cameraBlocked_offersOnlySettings_withTheSteps`; device |
| Granted (now or in Settings) | Live camera | `PermissionAccessTest.blockedThenAllowedInSettings_isGranted`; `DraftJourneyTest`; device |

### Camera and location
| State | What the user sees | Verified by |
|---|---|---|
| Searching | Chip "Searching for GPS…" | `CaptureStatesTest.searching_showsNoHelp`; device |
| Found | Chip "GPS locked · ±N m" | `CaptureFlowTest.aFix_isFound`; device |
| Location denied / blocked | "No location" with **Allow** + **Open Settings** / "Location is blocked" with **Open Settings** only. Photos still work | `CaptureStatesTest.locationDenied_…`, `locationBlocked_…`; device |
| Location turned off | Chip "Location off"; "Location is off" with **Turn on** (opens Location settings) + **Try again** | `CaptureFlowTest.noFix_withLocationOff_isTurnedOff`, `CaptureStatesTest.locationTurnedOff_…`; device |
| No fix in 15 s | "No location fix yet" with **Try again**; photo still possible | `CaptureFlowTest.noFix_withLocationOn_isNotFound`, `CaptureStatesTest.noFix_…`; device |
| Saving | Spinner in the shutter ("Saving photo") | device |
| Photo not saved (camera) | "Photo not saved" + **Try again** (takes a new photo); half-written file deleted | `CaptureFlowTest.cameraCouldNotWriteThePhoto_…`, `CaptureStatesTest.photoNotSaved_…` |
| Draft not saved (database) | "Photo taken, but the draft wasn't saved" + **Try again** (saves the same photo) + **Discard photo**; shutter off until resolved; leaving the camera deletes the photo | `CaptureFlowTest.databaseCouldNotSaveTheDraft_…`, `discardingTheUnsavedPhoto_…`, `retryThatSucceeds_…`; `CaptureStatesTest.draftNotSaved_…` |
| Camera didn't open | Existing card + **Try again** | `CaptureFlowTest.retryActions_forEveryError` |

### Draft editor
| State | What the user sees | Verified by |
|---|---|---|
| Loading | Spinner "Loading draft" after 300 ms | shared component, tested in `FieldLogScreenTest.loading_…` |
| Draft saved (from camera) | Snackbar "Draft saved on this phone", once per opening | `EditDraftViewModelTest.justSaved_…` (3 tests), `NavigatorTest`; `DraftJourneyTest` |
| Invalid input | Field error text (read by screen readers), **Save** disabled: names > 120, notes > 2,000 characters, coordinates out of range | Existing `DraftFormTest` (23) |
| Save failed | Snackbar "Couldn't save the draft. Try again." | Existing |
| Load failed | "Couldn't open this draft" + **Try again** + **Back to My Observations** | `EditDraftViewModelTest.aReadError_isLoadFailed_notGone`, `tryAgain_afterLoadFailed_opensTheDraft` |
| Not found | Existing "This draft is gone" | `EditDraftViewModelTest.aMissingDraft_isNotFound` |

### My Observations
| State | What the user sees | Verified by |
|---|---|---|
| Loading | Spinner "Loading your drafts" after 300 ms; never a flash of "No drafts yet" | `FieldLogScreenTest.loading_showsASpinnerOnlyAfterAMoment`, `FieldLogViewModelTest.startsLoading_…` |
| Empty | "No drafts yet" + **Record a sighting** | `FieldLogScreenTest.empty_…`; `DraftJourneyTest` |
| Loaded | One row per Draft, newest first | `FieldLogScreenTest.loaded_…`, `FieldLogViewModelTest.aNewDraft_appearsWithoutARefresh`, `withRealRoom_capturedDraftsAppearNewestFirst`; `DraftJourneyTest` |
| Failed (database read) | "Couldn't load your drafts" + **Try again** (instead of a crash) | `FieldLogViewModelTest.aReadError_becomesFailed_notACrash`, `tryAgain_afterTheDatabaseRecovers_…`; `FieldLogScreenTest.failed_…` |
| Delete failed | Snackbar "Draft not deleted. Try again." + **Retry** (deletes the same Draft); the row stays | `FieldLogViewModelTest.aFailedDelete_…`, `retryingAFailedDelete_…`; `FieldLogScreenTest.aFailedDelete_…` |

### Accessibility (all journey screens)
- Touch targets: the camera's round buttons now have a 48 dp touch area (44 dp circle). `CaptureStatesTest.closeButton_isAtLeast48dp`. Chunky buttons were already ≥ 48 dp including their edge.
- Every state is stated in words; problem titles are polite live regions (announced) and headings; spinners have descriptions.
- TalkBack and 200 % font size: manual checks on the device (§6).

---

## 3. Business rules and their unit tests

| # | Rule | Code | Tests |
|---|---|---|---|
| R1 | Permission page: Granted / CanAsk / Blocked from (granted, denied after asking, Android will still ask). Used for camera and location | `permissionAccess()` | `PermissionAccessTest` (5) |
| R2 | After one location read: fix → Found; no fix + Location off → TurnedOff; no fix + Location on → NotFound. With Location off, no read is attempted (no 15 s wait) | `locationStatusAfterRead()`, `CaptureViewModel.runLocation` | `CaptureFlowTest` (4) |
| R3 | Camera write failure → delete the file, retry takes a new photo. Database failure → keep the photo, retry saves the same photo, **Discard photo** deletes it; no new photo while one is unsaved | `afterPhotoNotSaved`, `afterDraftNotSaved`, `afterPhotoDiscarded`, `retryAction`, `canTakePhoto` | `CaptureFlowTest` (6) |
| R4 | My Observations: read error → Failed; **Try again** re-reads; new Drafts appear without a refresh (R-A0-2) | `FieldLogViewModel.uiState`, `retry` | `FieldLogViewModelTest` (8, incl. one on real Room), `FieldLogScreenTest` (6) |
| R5 | Editor load: exception → LoadFailed (retry); missing → NotFound | `EditDraftViewModel.load`, `retryLoad` | `EditDraftViewModelTest` (3) |
| R6 | "Draft saved on this phone" once per opening from the camera; not after rotation, not when opened from the list | `Navigator.openNewDraft`, `EditDraftViewModel.open` | `EditDraftViewModelTest` (4), `NavigatorTest` (1) |
| R7 | Failed delete → message with the Draft's uuid; **Retry** deletes the same Draft | `FieldLogViewModel.delete`, `FieldLogMessage.DeleteFailed` | `FieldLogViewModelTest` (2), `FieldLogScreenTest` (1) |

Test support: `FakeDraftDao` (test sources) can fail reads, loads, and deletes with `SQLiteDiskIOException`. The ViewModels accept a `CoroutineScope` (Lifecycle 2.9 `ViewModel(scope)`), so tests run them without `kotlinx-coroutines-test`; no dependency was added.

---

## 4. UI / instrumented test: `DraftJourneyTest`

`app/src/androidTest/java/com/makersphere/biomapleyte/DraftJourneyTest.kt`. SM-A176B only; erases this app's Drafts and photos first (approved by the owner 2026-12-08: test data only). The phone must be unlocked.

1. Grant camera and location through the test framework; delete `sentinel.db` and `files/observations/`; launch `MainActivity`.
2. Tap **Get started** → My Observations heading and "No drafts yet".
3. Tap **Record a sighting** → wait ≤ 15 s for **Take photo** to be enabled → tap it.
4. Wait ≤ 20 s for "Draft saved on this phone"; "Edit draft" is shown.
5. Choose **Bird** → **Save** → "Draft saved".
6. Back → My Observations lists exactly one Draft, "Bird"; the repository holds one Draft whose photo file exists.

Not automated: Android's permission popups and the blocked cases (would need UiAutomator, a new dependency) → manual checklist §6.

---

## 5. Results

Oracle JDK 25.0.5.1; 2026-12-08; commit `a5530a0` + working tree.

| Check | Result |
|---|---|
| `:app:testDebugUnitTest` | **132 tests, 0 failures, 0 skipped** (85 before; +47) |
| `:app:assembleDebug` | BUILD SUCCESSFUL |
| `:app:assembleDebugAndroidTest` | BUILD SUCCESSFUL (`DraftJourneyTest` compiles) |
| `:app:connectedDebugAndroidTest` | **2 tests, 0 failures** on the SM-A176B (`DraftJourneyTest` 6.6–7.0 s, `ExampleInstrumentedTest`); passed on two consecutive runs (05:09:43 and 05:10:14 UTC). `adb devices` listed only the SM-A176B before each run |

| Test class | Tests | New / changed |
|---|---|---|
| `CaptureFlowTest` | 15 | +10 (R2, R3); expectation updated for `justSaved` |
| `CaptureStatesTest` | 10 | new |
| `DraftFormTest` | 23 | — |
| `DraftRepositoryTest` | 11 | — |
| `DraftValidationTest` | 7 | — |
| `EditDraftViewModelTest` | 7 | new |
| `ExampleUnitTest` | 1 | — |
| `FieldLogScreenTest` | 6 | new |
| `FieldLogTextTest` | 15 | — |
| `FieldLogViewModelTest` | 8 | new (R-A0-2) |
| `NavigatorTest` | 13 | +1 |
| `OnboardingScreensTest` | 6 | — |
| `PermissionAccessTest` | 5 | new |
| `ProfileContentTest` | 5 | — |

### Device evidence (SM-A176B), 2026-12-08
Read with `adb shell getprop` and `adb devices -l` before the run.

| Item | Value |
|---|---|
| Device | `SM-A176B` (`adb` serial ends `…K3XV`), the only device attached; no emulator |
| Commit / build type | `a5530a0` + working tree / debug (`connectedDebugAndroidTest` installs debug + test APKs) |
| Android version | 16 (API 36) |
| One UI version | 8.5 (`ro.build.version.oneui=80500`) |
| Build / security patch | `BP4A.251205.006.A176BXXU5CZE9` / 2026-05-05 |
| Display | 1080 × 2340 px, 450 dpi (about 384 × 832 dp), font scale 1.0 |
| Network | Not used by the app; no `INTERNET` permission |
| Permissions | Camera and location granted by the test framework (popups are manual checks, §6) |
| Location fix | Not asserted (indoors; the Draft is saved either way) |
| After the run | Gradle uninstalled the app: `pm list packages` shows no `biomapleyte` (confirms M3-6) |

### Run history and what the device test found
| Run (UTC) | Result | Cause | Fix |
|---|---|---|---|
| 05:04 (×2) | Failed | **Bug**: the camera never opened. `CaptureViewModel.openCamera` logged `IllegalStateException: Not in application's main thread` from `Preview.setSurfaceProvider`: under the Compose test framework, `ProcessCameraProvider.awaitInstance()` resumed on a CameraX thread. In the app, Compose effects run on the main thread, so manual use was unaffected, but the code relied on its caller's thread. (In one of these runs the phone also switched to the home screen after the camera error; not seen again. Cause unknown: the owner doesn't remember touching the phone, and the logs don't show what triggered it.) | `runCamera` now switches to `Dispatchers.Main.immediate` itself |
| 05:08 | Failed | **Test timing**: "No drafts yet" was checked before Room's first query on a fresh install answered (the page was still Loading; Compose's idling doesn't wait for Room's thread) | The test waits up to 5 s for "No drafts yet" |
| 05:09, 05:10 | **Passed** (2/2 each) | — | — |

---

## 6. Manual checks on the SM-A176B (owner)

**Result 2026-12-08: all 8 passed**, reported by the owner on the SM-A176B (Android 16, One UI 8.5).

Each starts from a fresh install or after clearing the app's permissions (Settings → Apps → BioMap Leyte → Permissions).

- [x] **Camera denied:** Get started → camera → "Don't allow" → "Camera access needed" with **Allow camera** and **Open Settings**; **Allow camera** shows the popup again. **Pass.**
- [x] **Camera blocked:** deny a second time → "Camera is blocked" with steps and **Open Settings** only → allow Camera in Settings → back → the camera opens. **Pass.**
- [x] **Location denied:** allow camera, deny location → "No location" with **Allow** and **Open Settings**; a photo still saves a Draft that shows "No location" / "Needs: … location". **Pass.**
- [x] **Location blocked:** deny location twice → "Location is blocked" with **Open Settings** only; photos still work. **Pass.**
- [x] **Location turned off:** allow location, switch Location off in quick settings, open the camera → chip "Location off" and "Location is off"; **Turn on** opens Location settings; after switching it on and returning, the chip shows "Searching…" then "GPS locked". **Pass.**
- [x] **No fix:** indoors far from windows → after about 15 s "No location fix yet" with **Try again**. **Pass.**
- [x] **TalkBack, whole journey:** Welcome → Get started → Record a sighting → Take photo → hear "Draft saved on this phone" → choose a category → Save → Back → hear the row in My Observations. Every button has a spoken name; problem messages are announced. **Pass.**
- [x] **200 % font size** (Settings → Display → Font size and style, largest plus Bold off): every journey screen still shows its main action without clipping; the camera help boxes and error card scroll or wrap. **Pass** (checked at the phone's largest font size).

Owner's notes on anything that looked wrong: none. On **Camera blocked**, after the second "Don't allow" the app showed "Camera is blocked" with only **Open Settings**, as expected.

---

## 7. Endpoints

None called. Planned, from the audit: E-1 privacy notice, E-2 `me`, E-3 consent, E-4 profile update (open PR #23, not merged; A1/A2); E-5 uploads, E-6 Observation sync (issue #9, not implemented; A3). No endpoint was invented or stubbed.

## 8. Schema

Unchanged: Room v1 (`observation`, `observation_media`). `status`, `synchronized_at`, and `archived_at` only matter once sync exists (dirty check and syncable deletes, db-design-choices §5–6); adding them now would create a v2 that A3 must migrate again. A3-8 already requires the v2 migration with a `MigrationTestHelper` test. A never-synced Draft is still deleted for real.

No new on-device store (same database and photo folder), so no web compliance update is needed (skills 04 #8).

---

## 9. Files changed (`sentinel-android`, not committed)

| File | Change |
|---|---|
| `ui/screens/PermissionAccess.kt` | **new**: R1, `canAskAgain`, `findActivity` |
| `ui/components/LoadStates.kt` | **new**: `DelayedLoadingIndicator`, `LoadProblem` |
| `ui/screens/CaptureScreens.kt` | Camera blocked page; `LocationHelp` (blocked, turned off); `CaptureProblemCard` with Discard; 48 dp round buttons; unsaved photo deleted on leaving |
| `ui/screens/CaptureViewModel.kt` | `DraftNotSaved`, `unsavedPhoto`, `canTakePhoto`, `RetryAction`, `TurnedOff`; R2, R3; `runCamera` runs on the main thread (bug found on the device, §5) |
| `location/LocationReader.kt` | `isLocationOn()` |
| `ui/screens/FieldLogViewModel.kt` | `Failed`, `retry`, `FieldLogMessage.DeleteFailed`; scope parameter |
| `ui/screens/FieldLogScreen.kt` | Stateless `FieldLogContent`; loading, failed, delete-failed snackbar |
| `ui/screens/EditDraftViewModel.kt` | `LoadFailed`, `retryLoad`, `SavedOnPhone`; scope parameter |
| `ui/screens/DraftEditorScreen.kt` | `justSaved`, loading spinner, load-failed page |
| `navigation/Navigation.kt` | `Route.DraftEditor.justSaved`; `openNewDraft` sets it |
| `MainActivity.kt` | Passes `justSaved` |
| Tests | new `PermissionAccessTest`, `CaptureStatesTest`, `FieldLogViewModelTest`, `FieldLogScreenTest`, `EditDraftViewModelTest`, `FakeDraftDao`, `androidTest/DraftJourneyTest`; changed `CaptureFlowTest`, `NavigatorTest` |

---

## 10. Unresolved issues

| ID | Issue | Impact | Next step |
|---|---|---|---|
| M3-1 | ~~`connectedDebugAndroidTest` not yet run~~ **Resolved 2026-12-08**: passed twice on the SM-A176B (§5) | — | — |
| M3-2 | ~~Manual checks §6 not yet done~~ **Resolved 2026-12-08**: all 8 passed on the SM-A176B (§6) | — | — |
| M3-3 | Closing Android's permission popup without choosing shows "blocked" once (Android reports the same as "don't ask again") | Shows Settings instead of Allow until the camera page is opened again | Accepted; documented in `PermissionAccess.kt` |
| M3-4 | If the app is killed while a photo waits in "Draft not saved", that photo file stays in `files/observations/` without a Draft | Wasted space only; not visible or synced | Clean orphan files at startup with sync (A3) |
| M3-5 | Photo and database write failures are covered by unit tests only; they can't be triggered on demand on the phone | — | Accepted |
| M3-6 | `connectedDebugAndroidTest` erases the debug app's data on the phone: the test clears it first, and Gradle uninstalls the app after the run (confirmed 2026-12-08) | Owner's test Drafts are lost; reinstall from Android Studio afterwards | Approved 2026-12-08 |
| — | Still open from A0: R-A0-5 (unsynced Drafts lost with the phone), R-A0-6 / O-4 (Privacy Notice lacks on-device data), DR-6 / O-8 (AI retry contract) | | Unchanged |
