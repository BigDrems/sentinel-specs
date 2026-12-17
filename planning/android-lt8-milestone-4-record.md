# Android milestone record — LT8 Procedure 5 Milestone 4 (Verification and Hardening)

Record for verifying and hardening the Milestone 3 journey in `sentinel-android` ([android-lt8-milestone-3-record.md](android-lt8-milestone-3-record.md)). Acceptance criteria: [android-milestone-acceptance.md](android-milestone-acceptance.md); audit IDs (`E-`, `L-`, `O-`): [traceability-audit.md](traceability-audit.md). Like Milestone 3, this milestone is named after the LT8 handout; it is not one of the A0–A5 acceptance milestones.

| | |
|---|---|
| Repository / commit | `sentinel-android` `main` @ `ebdf659`, plus the changes in §8 in the working tree (not committed) |
| Recorded | 2026-12-08 to 2026-12-09 |
| Journey verified | Clean launch → Welcome → **Get started** (local-only) → camera permission → photo with a one-shot location → Draft saved → Draft editor → **the Draft is listed in My Observations** |
| Checked | Minimum API (26) and target API (36); small, large and landscape screens; 200 % text; the physical SM-A176B; denied permissions; Activity recreation, "Don't keep activities" and the app killed in the background; airplane mode; empty data; malformed local data; upgrade without clearing data |
| Not applicable yet | Unavailable network, slow responses, unauthorized requests and malformed responses: the journey makes no network call and the app has no `INTERNET` permission (§5) |
| Result | **5 defects found and fixed**, each with a test that failed before the fix and passes after it (§3). `testDebugUnitTest` **170 passed** (132 at `ebdf659`). `connectedDebugAndroidTest` on the SM-A176B passed under 5 phone configurations, and again on the final build. Lint: 0 errors, 25 warnings (31 at `ebdf659`). Every device check passed after the fixes |
| Evidence | Text only: test results, `adb` event logs, settings history, row counts and hashes. No screenshots; no coordinate values |
| Steps 15–16 (2026-12-09) | Two changes after exploring the app: Save returns to My Observations; start screen and system back (§10). On top of commit `f3ca1d6`; not committed |

Times in §2 and §4 are the phone's local time (UTC+8) unless marked UTC.

---

## 1. Checks and how they ran

| # | Check | How it ran | Result |
|---|---|---|---|
| C1 | Existing unit and Robolectric tests | `:app:testDebugUnitTest`, forced full re-run | Baseline at `ebdf659`: 132/132. Final: **170/170** |
| C2 | Lint, including API 26 compatibility | `:app:lintDebug` | 0 errors; no `NewApi` or `InlinedApi`. 31 → 25 warnings (§6) |
| C3 | Journey at SDK 26 and 36 | New Robolectric `JourneyCompatTest` (`@Config(sdk = [26, 36])`) through the real `MainActivity`, navigation, Room on a file, ViewModels and screens. A Draft is written through `DraftRepository.createFromPhoto`, standing in for the camera, which Robolectric can't run. Every step checks that its main action is on screen and at least 48 × 48 dp | Pass |
| C4 | Screen profiles | The C3 journey at `w411dp-h891dp`, small `w320dp-h568dp`, large `w840dp-h1200dp`, landscape `w832dp-h340dp-land` and `w568dp-h280dp-land`, and font scale 2.0, each at SDK 26 and 36 | Pass (12 runs), after Defect 3 (§3). The first landscape profile, `w891dp-h411dp`, was taller than the real phone and missed Defect 3; it was replaced by the phone's real landscape size |
| C5 | Activity recreation | New `RecreationTest`: `ActivityScenario.recreate()` on My Observations, the camera permission page, and the editor with unsaved typing | Pass, after Defect 2 |
| C6 | Empty and malformed local data | New `MalformedDataTest`: an unknown category value in the database; a Draft whose photo is missing, damaged or empty; a photo with an EXIF rotation. Empty data: "No drafts yet" in C3, C5 and on the phone | Pass, after Defect 1 |
| C7 | Device tests on the SM-A176B | `connectedDebugAndroidTest`, run only when `adb devices` listed the SM-A176B and nothing else | **3/3** (§4) |
| C8 | Device tests under changed phone settings | C7 repeated with `wm size 720x1280` + `wm density 360` (≈ 320 dp wide); `wm density 240` (≈ 720 dp wide); `font_scale 2.0`; landscape (`accelerometer_rotation 0`, `user_rotation 1`). A script saved the phone's settings first and restored them after every run, including on failure | First run: landscape failed (Defect 3). After the fix: **12/12** |
| C9 | Recreation on hardware | New `DraftRecreationTest`: `scenario.recreate()` on the camera page (the camera reopens and takes a photo), in the editor after typing, and in My Observations | Pass, in C7 and in all four C8 configurations |
| C10 | No network permission | `aapt2 dump permissions` on the final debug APK, including library manifests | Only `CAMERA`, `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION` and the app's own `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`. No `INTERNET` |
| D1 | "Don't keep activities" | The owner switched it on in Developer options and walked the journey, leaving and reopening the app at each step | Found Defects 4 and 5; passed after the fix (by D2 and `ScreenDestroyedTest`, §3) |
| D2 | App killed in the background | A loop ran `am kill com.makersphere.biomapleyte` every 2 s; it only kills the app once it is in the background. The owner left and reopened the app from Recents | Pass on the fixed build: 4 kills logged (§4) |
| D3 | Rotation | The owner rotated the phone at each step with auto-rotate on, and with Android's camera permission popup open (D3b) | Pass |
| D4 | Airplane mode | The whole journey with airplane mode on, including "Use my current location" | Pass |
| D5 | Upgrade without clearing data | From `ebdf659` (automated) and from `a5530a0` (by hand) to the final build with `adb install -r`; database and photos compared before and after | Pass: identical (§4) |

---

## 2. Device and settings

| Item | Value |
|---|---|
| Device | `SM-A176B` (`adb` serial ends `…K3XV`), the only device attached; no emulator |
| Android / One UI | 16 (API 36) / 8.5 (`80500`); build `BP4A.251205.006.A176BXXU5CZE9`; security patch 2026-05-05 |
| Display | 1080 × 2340 px, 450 dpi (about 384 × 832 dp); landscape leaves about 340 dp of height once the status and navigation bars are taken off |
| Build | Debug, signed with the machine's debug key (certificate SHA-256 `06f56bdd…`, the same for all three builds in D5) |
| Settings changed | Only through the saved-and-restored script (C8), the owner's own switch (D1), airplane mode (D4) and permissions of the debug app. Baseline restored and confirmed at 06:37 on 2026-12-09: Don't keep activities 0, font scale 1.0, auto-rotate on, portrait, airplane mode off, no `wm size` or `wm density` override |
| App data | Erased between checks with `pm clear` or by the test runs (approved), except during D5, which kept it on purpose. Ending state: the debug app is not installed (Gradle uninstalls it after `connectedDebugAndroidTest`) |
| Network | Not used by the app. Wi-Fi and mobile data were on, except in D4 |

**Process note: "Don't keep activities".** `adb shell settings put global always_finish_activities 1` changed the stored value but not Android's behavior. The first D1 attempt (21:28–21:32) logged `wm_stop_activity` without any destroy, so it was not counted. Android acts on the setting only when the switch is flipped in Developer options (writes by `package:android` in the settings history). The owner then used the switch. One tap registered twice (off at 22:50:30.127, on again at 22:50:30.700). It was finally off at 22:51:23, confirmed by the settings history before D2 started.

---

## 3. Defects found and fixed

Each defect has a regression test that failed before the fix and passes after it. The "before" results are kept outside the repository (text only).

| # | Defect | Found by | Root cause | Fix | Regression test: before → after |
|---|---|---|---|---|---|
| 1 | An unknown category value in the database crashed My Observations (`NoSuchElementException`). Audit L-1, acceptance A5-6 | C6 | `Converters.textToCategory` used `.first {}`, which throws when nothing matches | Unknown values read as "no category" and log a warning without the value; the Draft asks for a category again (`data/local/SentinelDatabase.kt`) | `MalformedDataTest` unknown-category tests at SDK 26 and 36: crash → pass. A Draft with an unknown category written by raw SQL is listed as "No category yet" |
| 2 | After the Activity was recreated on the camera page (rotation, for example), the page said **"Camera is blocked"** although nothing had been refused. Not one of the defects predicted in the plan | C5 | The page asked for the permission automatically every time it was composed. After recreation it asked again, and Android answers a repeated request "no" without showing anything | The automatic request is made once per visit, remembered in `rememberSaveable`; the same for location (`ui/screens/CaptureScreens.kt`) | `RecreationTest.cameraPermissionPage_comesBack`: "Camera is blocked" shown → "Camera access needed" kept. On the phone, D3b: 8 rotations with the popup open, one popup, no "Camera is blocked" |
| 3 | In landscape, **Welcome could not be left**: "Get started" was squeezed to 0–33 dp and "I already have an account" to 0 dp | C8 (both device tests failed in landscape) | Welcome was a fixed, non-scrolling column taller than the landscape screen | Welcome scrolls when the screen is too short and still fills it when there is room (`ui/screens/Onboarding.kt`) | `JourneyCompatTest.landscape` (`w832dp-h340dp-land`) and `smallLandscape` (`w568dp-h280dp-land`) at SDK 26 and 36: "Get started … is not displayed" → pass, with both Welcome actions at least 48 dp. On the phone: C8 landscape 0/2 → 2/2; D3 step 1 by hand |
| 4 | When Android destroyed the screen ("Don't keep activities") or killed the app in the background, **the unsaved editor form was lost** (category and typed notes) | D1 | The form lived only in `EditDraftViewModel`, which Android discards in both cases; rotation keeps the ViewModel, so C5 and C9 did not show it | The editor keeps its opening id, the unsaved form (only while something is unsaved) and a pending "Draft saved on this phone" in the ViewModel's `SavedStateHandle`, which Android restores in both cases. A new opening from the list still starts from the database (`ui/screens/EditDraftViewModel.kt`) | New `ScreenDestroyedTest` (destroys `MainActivity` with its ViewModels and rebuilds it from the saved Bundle), SDK 26 and 36: "Two on a branch" gone → kept, with Bird still selected. Four new `EditDraftViewModelTest` cases. On the phone, D2: three kills in the editor, form kept |
| 5 | After the same events, **"Draft saved on this phone" was shown again** | D1 | The editor route keeps `justSaved = true`, and a new ViewModel took it as a new opening | Same change as Defect 4: the ViewModel recognizes the same opening and announces only if it had not yet. This was chosen over clearing the flag on the route (the plan's proposal) because it also keeps the message if the app is killed before it is shown | `EditDraftViewModelTest`: `screenDestroyed_theUnsavedFormComesBack_andTheMessageIsNotRepeated`, `screenDestroyed_beforeTheMessageWasShown_itIsStillSaid`. On the phone: D2, not repeated |

**Lint fixes in journey code (C2):**
- `ExifInterface` ×4: photo rotation is read with AndroidX `androidx.exifinterface` 1.4.2 instead of the platform class. That version was already pulled in by CameraX, so this adds no new library, only an explicit dependency. The camera's thumbnail now uses the shared `decodeSampledPhoto` instead of its own copy.
- `UseOfNonLambdaOffsetOverload` ×2: the press animation of the chunky buttons uses the lambda `offset`, so it no longer recomposes every frame.

**Test-only fixes:**
- **C7, first run:** `DraftRecreationTest` timed out because deleting `sentinel.db` doesn't clear a database Room still has open in the same test process. Both device tests now clear Drafts through the repository (`androidTest/TestData.kt`).
- **Device tests:** they scroll to "Get started" and "Record a sighting" before tapping them, as a person does in landscape.

**Privacy note on Defect 4:** while the editor has unsaved changes, Android's saved state for the app holds the unsaved notes and coordinates. That is the same data the Draft already stores on the phone. It is removed when the Draft is saved or the editor is opened again from the list, and is never logged (`DraftForm.toString()` hides it).

---

## 4. Results and evidence

### Unit and Robolectric tests (C1, C3–C6)
Oracle JDK 25.0.5.1; Robolectric 4.18.1 with its SDK 26 and SDK 36 runtimes.

| Test class | Tests | New / changed in Milestone 4 |
|---|---|---|
| `JourneyCompatTest` | 12 | new (C3, C4): 6 profiles × SDK 26, 36 |
| `RecreationTest` | 6 | new (C5) |
| `ScreenDestroyedTest` | 4 | new (Defect 4) |
| `MalformedDataTest` | 12 | new (C6, Defect 1) |
| `EditDraftViewModelTest` | 11 | +4 (Defects 4, 5) |
| Other 13 classes | 125 | unchanged |
| **Total** | **170, 0 failures** | 132 at `ebdf659` |

### Device runs (C7, C8, C9)
`connectedDebugAndroidTest`: `DraftJourneyTest`, `DraftRecreationTest` (C9) and `ExampleInstrumentedTest`. `adb devices` listed only the SM-A176B before each run.

| Run | Configuration | `DraftJourneyTest` | `DraftRecreationTest` | Result |
|---|---|---|---|---|
| C7, 2026-12-08 11:07 UTC | Phone as it is | 6.6 s | 11.8 s | 3/3, after the `TestData` fix (§3) |
| C8 run 1, 13:08–13:12 UTC | Small (720×1280, density 360) | 8.7 s | 12.7 s | 3/3 |
| | Large (density 240) | 7.3 s | 12.0 s | 3/3 |
| | Font 2.0 | 7.1 s | 12.5 s | 3/3 |
| | Landscape | failed | failed | **1/3: Defect 3** (both stayed on Welcome) |
| C8 run 2, 13:22–13:26 UTC | Small | 7.5 s | 12.0 s | 3/3 |
| | Large | 6.9 s | 11.7 s | 3/3 |
| | Font 2.0 | 6.9 s | 11.8 s | 3/3 |
| | Landscape | 8.1 s | 12.8 s | 3/3 |
| Final, 2026-12-08 22:44 UTC | Phone as it is; final build (all 5 fixes) | 6.5 s | 11.7 s | 3/3 |

C8 run 2 used the build with the Defect 3 fix. Defects 4 and 5 were fixed after it; the final build was checked by hand (D2–D5) and by the final run above. Gradle uninstalled the app after the final run, which erased the D5 test Drafts (approved).

### Lifecycle on the phone (D1, D2, D3)
From the phone's event log (`logcat -b events`) and the owner's reports.

| Check | Build | Evidence | Result |
|---|---|---|---|
| D1 (2026-12-08 22:21–22:35) | Before the Defect 4/5 fix | `wm_destroy_activity … always-finish` at 22:23:06, 22:24:06, 22:35:13 and 22:35:38. No crash | Steps 1–3 and 5 ok: Welcome, empty My Observations and the camera page came back, with each permission popup once and no "Camera is blocked". **Step 4 failed:** Bird and "D1 check" were lost, and "Draft saved on this phone" appeared again (Defects 4, 5) |
| D2 (22:52–22:56) | Fixed | Photo at 22:54:39. App killed in the editor at 22:54:48, 22:55:10 and 22:55:36 (`am_kill … kill background`), each followed by a new process and `MainActivity` restored. Saved at 22:55:47 | Bird and "D2 check" kept; "Draft saved on this phone" not repeated |
| D2b (23:05–23:07) | Fixed | Bird Draft saved at 23:06:21; app killed on My Observations at 23:06:49 and reopened at 23:06:58 | Draft still listed |
| D3 (23:09–23:11) | Fixed | 9 rotations in the WindowManager log. The app opened in landscape and "Get started" was tapped in landscape. Rotations on the camera page (photo taken in landscape), in the editor with unsaved typing, and on My Observations | All steps ok |
| D3b (23:12–23:13) | Fixed | Camera popup open 23:13:02–23:13:52; 8 rotations, with `MainActivity` rebuilt behind the popup each time; one camera popup and one location popup in total | Popup stayed; "Camera is blocked" never shown |

In D2 and D2b the owner did not leave the app on Welcome, on the empty My Observations or on the camera page, so no kill was logged there. Those pages are covered by D1, where Android really destroyed the screen and its ViewModels, and by `ScreenDestroyedTest` (R-M4-6).

### Airplane mode (D4, 23:15–23:16)
Airplane mode went on at 23:15:09 (settings history). The app was opened at 23:15:25, the photo was taken at 23:15:40, and the Draft was saved at 23:16:24, all offline. The saved Draft had category `bird`, description "D4 check", location and accuracy set (values not read), and 1 photo row. No message mentioned the internet. Airplane mode was turned off afterwards and the database copy was deleted.

### Upgrade without clearing data (D5, 2026-12-09)
The database schema is identical in all three builds: Room version 1, identity hash `1eba0042d639e4268ab75f480c37de9e`. No migration ran.

APK SHA-256 prefixes: `a5530a0` `701cc4ed…`, `ebdf659` `4c00eab7…`, final `53b94d30…`.

| Path | Before upgrade | After `adb install -r` | After the final build opened it |
|---|---|---|---|
| **D5-B** from `ebdf659` (06:30). Its `DraftJourneyTest` was run with `am instrument` (OK, 7.6 s) so nothing was uninstalled | 1 observation, 1 media; Draft `039b45ca` bird, no location, row hash `6711d311…`; photo sha256 `c74c18ad…` | Identical (first install time kept) | Identical. The owner saw the Bird Draft with its thumbnail and opened it in the editor |
| **D5-A** from `a5530a0` (06:32–06:37). The owner captured two Drafts by hand | 2 observations, 2 media; `ff83dbb2` no category, location set, row `73768a7c…`; `abd544d0` bird, "Upgrade check", habitat note, row `a1ddabe5…`; photos `c728f2a6…`, `f54de2ac…` | Identical | Identical. The owner saw both Drafts, their notes, photos and location, then changed `ff83dbb2` to Mammal and saved. Only that row changed; the other row and both photos stayed the same |

No crash was logged in any D check (`logcat -b crash` empty).

---

## 5. Network checks: why they don't apply yet

The journey makes no network call, and the app has no `INTERNET` permission (C10, audit O-6). D4 shows that the whole journey works offline. No endpoint was added, faked or stubbed.

| Check | Why it doesn't apply now | When it applies |
|---|---|---|
| Unavailable network | Nothing is fetched or sent | Sign-in (A1: E-1 privacy notice, E-2 `me`, E-3 consent) and sync (A3: E-5 uploads, E-6 Observation sync). Acceptance A3-1 (sync when the network returns) and A3-3 (interrupted sync loses and duplicates nothing) |
| Slow responses | There are no requests. Local equivalents are covered: the delayed loading spinner (Milestone 3 tests) and the 15 s location timeout | A1 / A3: timeouts and retry with backoff (A3-6) |
| Unauthorized requests | No session and no tokens | A1: `401 AUTH_REQUIRED` → one refresh, then sign out; `403 CONSENT_REQUIRED` → Consent (A1-5, A3-6) |
| Malformed responses | No response is parsed | A1: envelope parsing and unknown operation codes (A1-6). The local stand-in now is C6 (unknown stored values, damaged photos) |

---

## 6. Lint warnings left (C2)

25 warnings, 0 errors, none of them in journey behavior. They are recorded here, not fixed in this milestone.

| Warnings | Count | Why left |
|---|---|---|
| `GradleDependency`, `AndroidGradlePluginVersion`, `NewerVersionAvailable` | 14 | Version upgrades. The acceptance spec says to upgrade only deliberately |
| `OldTargetApi` | 1 | `targetSdk 36`; raising it is a separate decision |
| `UnusedResources` | 7 | Template colors in `colors.xml` |
| `ObsoleteSdkInt` | 1 | `mipmap-anydpi-v26` folder name |
| `RedundantLabel` | 1 | Manifest activity label |
| `ObsoleteLintCustomCheck` | 1 | The Lifecycle lint checks are skipped by this lint version |

---

## 7. Spec updates

| File | Change |
|---|---|
| `android-milestone-acceptance.md` | §1: test baseline is now 170 JVM tests and 3 instrumented tests. §2: Draft editor tests. A5-6 marked met (Defect 1) |
| `traceability-audit.md` | L-1: the Android crash on an unknown category is fixed |

No schema change, no new on-device store (the saved state is Android's own, holding what the Draft already holds), and no endpoint.

---

## 8. Files changed (`sentinel-android`, not committed)

| File | Change |
|---|---|
| `data/local/SentinelDatabase.kt` | Defect 1: `textToCategory` returns null for unknown values and logs a warning |
| `ui/screens/CaptureScreens.kt` | Defect 2: automatic camera and location requests once per visit (`rememberSaveable`) |
| `ui/screens/Onboarding.kt` | Defect 3: Welcome scrolls when the screen is too short |
| `ui/screens/EditDraftViewModel.kt` | Defects 4, 5: `SavedStateHandle` for the opening id, unsaved form and pending message; the factory passes `createSavedStateHandle()` |
| `ui/images/PhotoDecoding.kt` | AndroidX `ExifInterface` |
| `ui/screens/CaptureViewModel.kt` | Thumbnail via `decodeSampledPhoto`; its own decoder removed |
| `ui/components/Chunky.kt`, `ui/components/Common.kt` | Lambda `offset` |
| `gradle/libs.versions.toml`, `app/build.gradle.kts` | `androidx.exifinterface:exifinterface:1.4.2` declared (already in the build through CameraX) |
| Tests | New: `JourneyCompatTest`, `RecreationTest`, `ScreenDestroyedTest`, `data/local/MalformedDataTest`, `androidTest/DraftRecreationTest`, `androidTest/TestData`. Changed: `EditDraftViewModelTest` (+4), `androidTest/DraftJourneyTest` (clears Drafts through the repository; scrolls to buttons) |

---

## 9. Remaining risks

| ID | Risk | Impact | Next step |
|---|---|---|---|
| R-M4-1 | No real device on API 26–35. The minimum API is covered by Robolectric at SDK 26 and by lint (no `NewApi`) only; CameraX and location on old Android ran only on Android 16 | Old-device camera or location problems would not show here | Run C7 on any Android 8–13 phone the team can borrow |
| R-M4-2 | No real tablet or foldable. Large screens were checked with `wm density 240` on the phone and Robolectric at 840 × 1200 dp. The layout is one column stretched to the width, which works but isn't adapted | Usable but plain on large screens | Revisit if large screens become a target |
| R-M4-3 | Samsung only (One UI 8.5). Other makers' camera, permission and background-kill behavior is not covered | Unknown on other phones | Same as R-M4-1 |
| R-M4-4 | Network checks (§5) wait for A1 and A3 | Not tested until then | Acceptance A1-5, A1-6, A3-1, A3-3, A3-6 |
| R-M4-5 | `connectedDebugAndroidTest` doesn't cover Android's permission popups, "Don't keep activities" or real process death; those were checked by hand (D1–D3) | A regression there would only show in manual checks | Repeat D1–D3 before release (A5-4) |
| R-M4-6 | Process death was observed on the phone only in the editor (3 kills) and on My Observations with a Draft (1 kill), not on Welcome, the empty My Observations or the camera page | Low: those pages restore from the same saved state, verified by D1 and `ScreenDestroyedTest` | Include them in the next D2-style run |
| R-M4-7 | `adb shell settings put global always_finish_activities` doesn't take effect on this phone | A scripted check could pass without testing anything | Use the Developer options switch and confirm in `dumpsys settings` history (§2) |
| R-M4-8 | ~~The final build had no `connectedDebugAndroidTest` run~~ **Resolved**: 3/3 on the SM-A176B (§4, final run) | — | — |
| R-M4-9 | 25 lint warnings (§6) | None on behavior | Dependency upgrades as a deliberate change |
| — | Still open from Milestone 3: M3-3 (closing the permission popup without choosing shows "blocked" once), M3-4 (orphan photo after a kill in "Draft not saved"). From A0: R-A0-5, R-A0-6 / O-4, DR-6 / O-8 | | Unchanged |

---

## 10. Steps 15–16 exploration

Changes made after exploring the app (LT8 step 16), on top of `sentinel-android` `main` @ `f3ca1d6` (Milestone 4 committed). Not committed. Recorded 2026-12-09.

### Fix 1: start screen and system back
**Status: implemented; the owner's hand check passed on the SM-A176B on 2026-12-09** (below). An earlier hand check was made on the `f3ca1d6` build, which doesn't contain this fix, so it isn't counted.

| Behavior | Before (`f3ca1d6`) | Now |
|---|---|---|
| Launch after "Get started" was tapped once | A launch with no saved pages (after the app was closed from Recents, killed, or the phone restarted) showed Welcome again | Opens My Observations, including after the app was closed or killed. Welcome still shows on a fresh install or after clearing the app's data |
| System back on Profile | Left the app (Profile is a tab with nothing under it) | Goes to My Observations. Any other bottom-bar tab returns to the start tab (`HomeRoute` in `navigation/Navigation.kt`) |
| System back on My Observations | Left the app | Unchanged: the app doesn't handle it, so Android leaves the app |
| System back on the camera, the Draft editor and the sign-in screen | Previous page | Unchanged |

**How:**
- `data/local/StartChoice.kt` (new) keeps one yes/no in `shared_prefs/start_choice.xml`: "Get started was tapped on this install". It holds no account data.
- `MainActivity` reads it once per launch and starts the `Navigator` at My Observations when it is set; "Get started" sets it.
- `Navigator.handlesSystemBack` / `systemBack()` decide what Android's back does. `back()`, used by the screens' own back arrows, is unchanged.
- The new file is excluded from cloud backup, device transfer (`data_extraction_rules.xml`) and Android 11 backup (`backup_rules.xml`), like the Drafts, so it stays on this phone.

**Privacy:** this is a new on-device store, though it holds only that one choice. It belongs in the list of Android on-device data that the Privacy Notice must describe (audit O-4 / R-7, A0 R-A0-6, still open). `sentinel-web` was not changed.

**Side effect:** once "Get started" has been tapped, Welcome's "I already have an account" (the disabled sign-in screen) can't be reached until the app's data is cleared. Sign-in is disabled anyway; revisit with A1.

**Regression tests (new):**
- `NavigatorTest` +5: back on Profile → My Observations; not handled on My Observations or Welcome; camera, editor and sign-in still close; a page opened on Profile goes back to Profile first.
- `StartChoiceTest` (SDK 26, 36): not chosen on a fresh install; kept for the next launch; forgotten when the data is cleared; excluded from backup and transfer.
- `StartAndBackTest` (SDK 26, 36, through the real `MainActivity`): fresh install shows Welcome; after "Get started", a new launch opens My Observations; back on Profile → My Observations, and the app leaves back on My Observations to Android; back still closes the camera, the editor and sign-in.
- Device tests: `TestData.clearStartChoice()` makes each device test start at Welcome, as on a fresh install.

### Fix 2: Save returns to My Observations
**Status: implemented; passed on the SM-A176B** in `DraftJourneyTest` and in the owner's hand check (below).

| Case | Before | Now |
|---|---|---|
| Save works | The editor stayed open and said "Draft saved"; the user tapped back | Goes back to My Observations by itself, which says "Draft saved" |
| Something was typed while Save was running | — | Stays in the editor and says "Draft saved" there, so the new typing isn't lost |
| Save fails | Stayed in the editor: "Couldn't save the draft. Try again." | Unchanged |
| After a capture | "Draft saved on this phone" in the editor | Unchanged |

**How:** `EditDraftViewModel` reports `EditorMessage.SavedClose` when the save worked and nothing is left unsaved. `DraftEditorScreen` then calls `onSaved`, and `MainActivity` sets a saveable "Draft saved" notice and goes back. `FieldLogScreen` shows the notice once; it is marked as shown when it appears, so it isn't repeated after opening another Draft.

**Tests:**
- `EditDraftViewModelTest` +2: a save with nothing left unsaved closes; a failed save keeps the editor, its message and the typing.
- `DraftEditorSaveTest` (new): Save hands over once without tapping back; a failed save stays with the existing message. `FakeDraftDao.failSaves` added.
- Updated: `JourneyCompatTest` (all 12 profiles land on My Observations with "Draft saved" and the Draft listed), `DraftJourneyTest`, `DraftRecreationTest` (no back tap after Save).

### Results (both fixes)
| Check | Result |
|---|---|
| `:app:testDebugUnitTest` | **197 tests, 0 failures** (170 at `f3ca1d6`; +4 for fix 2, +23 for fix 1) |
| `:app:assembleDebug` | BUILD SUCCESSFUL |
| `:app:connectedDebugAndroidTest` | **3/3** on the SM-A176B, 2026-12-08 23:27 UTC (`DraftJourneyTest` 6.6 s, `DraftRecreationTest` 11.5 s, `ExampleInstrumentedTest`). `adb devices` listed only the SM-A176B. Gradle uninstalled the app afterwards |

During development one new test (`StartAndBackTest`) tapped "Record a sighting" before Room's first query had answered. It now waits for "No drafts yet", like the other journey tests. That was a test problem, not an app defect.

### Owner's hand check on the SM-A176B, 2026-12-09
The build under test was installed at 08:04:05 phone time, from Android Studio (`firstInstallTime`). The installed APK contains both fixes (`StartChoice`, `handlesSystemBack`, `SavedClose` are in its code). Each step was checked against the phone's event log and main log; times are phone time (UTC+8). Owner's notes: none.

| # | Step | Owner | Phone log |
|---|---|---|---|
| 1 | Fresh install: Welcome shows; **Get started** → My Observations | ok | First launch 08:04:06, after the install |
| 2 | Swiped away in Recents, opened from the icon → My Observations | ok | `remove task` 08:05:02; new launch from the icon 08:05:03 |
| 3 | Phone restarted, app opened → My Observations | ok | Rechecked after the first report, which the log didn't confirm (no restart since 2026-11-26). "Get started" choice stored at 08:55:00 (`start_choice.xml`: `local_start_chosen` = true); phone restarted 08:55:47 (boot time); app opened 08:57:33 in a new process |
| 4 | Profile tab, system back → My Observations | ok | Inside the app; no event to check |
| 5 | My Observations, system back → home screen; reopening → My Observations | ok | Three times Android sent the app to the background without the user leaving (`wm_pause_activity … userLeaving=false`, then stop) and it was resumed (08:05:27, 08:05:36, 08:06:07) |
| 6 | Record a sighting, system back → My Observations | ok | Camera opened 08:05:46 |
| 7 | Open a Draft, system back → My Observations ("Discard changes?" if edited) | ok | Inside the app; no event to check |
| 8 | Open a Draft, pick a category, **Save** → My Observations with "Draft saved", no back tap | ok | Inside the app; no event to check |
| 9 | Take a photo → the editor shows "Draft saved on this phone" | ok | Photos taken 08:06:00 and 08:07:09 |
| 10 | Clear data, open the app → Welcome | ok | Data cleared 08:07:47; app opened 08:07:56 |

**Result:** all 10 steps passed. Steps 4, 7 and 8 rest on the owner's report and on the automated tests (`StartAndBackTest`, `NavigatorTest`, `DraftEditorSaveTest`, `DraftJourneyTest`). An earlier report of this list (07:32) was not recorded: the app was not installed on the phone after 07:27:58, so it couldn't have been checked on this build.

### Files changed (`sentinel-android`, not committed)
| File | Change |
|---|---|
| `data/local/StartChoice.kt` | **new** (fix 1) |
| `MainActivity.kt` | Starts at My Observations when chosen; back via `systemBack()`; the "Draft saved" notice (fix 2) |
| `navigation/Navigation.kt` | `handlesSystemBack`, `systemBack()` (fix 1) |
| `res/xml/data_extraction_rules.xml`, `res/xml/backup_rules.xml` | Exclude `start_choice.xml` (fix 1) |
| `ui/screens/EditDraftViewModel.kt` | `EditorMessage.SavedClose` (fix 2) |
| `ui/screens/DraftEditorScreen.kt` | `onSaved`, `DRAFT_SAVED_TEXT` (fix 2) |
| `ui/screens/FieldLogScreen.kt` | Shows "Draft saved" once (fix 2) |
| Tests | New: `StartAndBackTest`, `data/local/StartChoiceTest`, `ui/screens/DraftEditorSaveTest`. Changed: `NavigatorTest`, `EditDraftViewModelTest`, `JourneyCompatTest`, `FakeDraftDao`, `androidTest/DraftJourneyTest`, `androidTest/DraftRecreationTest`, `androidTest/TestData` |
