# Android baseline and milestone acceptance criteria

**Purpose:** The planning baseline required by [`development/development-prompt.md`](../development/development-prompt.md): what `sentinel-android` does today, what each later milestone must prove, and which back-end work blocks it. Read before writing any Android integration code. Cross-references (`SR-`, `E-`, `D-`, `S-`, `R-`, `L-`) point to [`traceability-audit.md`](traceability-audit.md).

**Status 2026-12-08:** A0-1 – A0-4 met. A0-1 – A0-3 are committed in `sentinel-android` `a40a16d` and were verified by the owner on the SM-A176B; 85 JVM tests pass (A0-4). O-6 and O-7 resolved (audit §12). Evidence and decisions: [`android-milestone-a0-record.md`](android-milestone-a0-record.md).

**Confidence note:** Verified against `sentinel-android` `main` @ `884c4bb` (§1, §2, and A0 rechecked @ `a40a16d` on 2026-12-08), `sentinel-api` `main` @ `b851321`, `v1.0.0.sql`, and business-logic-v1.1 on 2026-12-08. Milestone names A0–A5 are **proposed groupings**; the approved procedures may renumber them, but each criterion should survive regrouping. The code wins.

---

## 1. Test environment rules (apply to every milestone)

| Rule | Why |
|---|---|
| Device evidence comes from the **physical Samsung SM-A176B**, run from Android Studio. No emulator results are accepted as evidence. | Project owner's standing rule; camera, GPS, Doze, and Samsung battery management behave differently on real hardware. |
| Record in each evidence note: commit hash, build type, the device's Android and One UI versions (read from Settings → About phone), and network conditions used. | Makes a pass reproducible and comparable across milestones. |
| JVM tests: `./gradlew testDebugUnitTest`. On-device instrumented tests: `./gradlew connectedDebugAndroidTest` with only the SM-A176B attached. | Current baseline (LT8 Milestone 4, 2026-12-09): 170 JVM tests pass, including Robolectric journey, recreation and malformed-data tests at SDK 26 and 36. Instrumented: `DraftJourneyTest`, `DraftRecreationTest`, `ExampleInstrumentedTest` ([android-lt8-milestone-4-record.md](android-lt8-milestone-4-record.md)). |
| Never put real coordinates, tokens, or personal data in test fixtures, screenshots, or logs attached to a PR. Use synthetic points and a seeded test account. | Business logic: no per-user trails; logs exclude tokens. |
| Never commit `local.properties`, keystores, or any key/URL secret. | It is already git-ignored; keep it that way. |

---

## 2. Current Android baseline (what exists on `main`)

| Area | Implementation | Tests | Verdict |
|---|---|---|---|
| Identity | `applicationId`/`namespace` `com.makersphere.biomapleyte`; `minSdk 26`, `targetSdk 36`, `compileSdk 36`; `versionCode 1`, `versionName "1.0.0"` | — | Preserve; never change the application id |
| Toolchain | AGP 9.5.1, Kotlin 2.2.10, KSP 2.3.15, Gradle wrapper 9.6.0, Java 11 bytecode, Compose BOM 2026.02.01; Gradle runs on Java 25 (team standard Oracle JDK 25) | build passes | Pinned in `gradle/libs.versions.toml`; upgrade only deliberately |
| Capture | CameraX (`CaptureViewModel`, `CaptureScreens`); permission requested in context | `CaptureFlowTest` | ✅ |
| Location | `location/LocationReader.kt`: one-shot `getCurrentLocation`, 15 s timeout, fine or coarse; `LocationFix.toString()` hides coordinates | `CaptureFlowTest` | ✅ foreground-only |
| Local Drafts | Room `SentinelDatabase` v1 (`observation`, `observation_media`), `DraftRepository`, photos in `filesDir/observations/` | `DraftRepositoryTest`, `DraftValidationTest`, `DraftFormTest` | ✅ |
| Draft editor | `DraftEditorScreen`, `EditDraftViewModel`, `missingForSubmit` (category, location, photo ≤10 MB); unsaved form kept in saved state when Android destroys the screen or kills the app | `DraftFormTest`, `DraftValidationTest`, `EditDraftViewModelTest`, `ScreenDestroyedTest` | ✅ |
| Backup exclusion | `data_extraction_rules.xml`, `backup_rules.xml`, `allowBackup=false` | none | ✅ untested |
| Navigation | `navigation/Navigation.kt` `Navigator`; disabled routes never open (`FeatureFlags.COMMUNITY_ENABLED=false`, `EXPLORE_ENABLED=false`) | `NavigatorTest` | ✅ |
| Sign-in | `LoginScreen`: one disabled "Sign in with Google" button, marked not available yet (committed `a40a16d`) | `OnboardingScreensTest` | ✅ honest placeholder |
| Privacy Notice | Placeholder screen | none | ❌ D-22 |
| Profile | `ProfileContent`: "Not signed in" + real Draft count; gamification removed (committed `a40a16d`) | `ProfileContentTest` | ✅ |
| Networking | none; no `INTERNET` permission — **added with the first network feature (audit O-6)** | none | ⏸ D-18 |

---

## 3. Back-end dependencies by milestone

| Milestone | Needs from `sentinel-api` (must be in `GET /v1/openapi.json` first) | Available on `main` today? |
|---|---|---|
| A0 Honest baseline | nothing | n/a |
| A1 Sign-in and Consent | Sign-in decision (audit §9 Q1); E-1 notice, E-2 `me`, E-3 consent | ❌ |
| A2 Profile | E-2, E-4 | ❌ |
| A3 Upload and sync | E-5 upload URL, E-6 idempotent push with allowlist (S-3), consent-before-write (S-4), location wire format (D-7), media identity (D-8) | ❌ (adapters only) |
| A4 My Observations status and AI | E-7 pull, E-8 edit/withdraw, E-9 AI | ❌ |
| A5 Release hardening | none new | n/a |

**Rule:** if a milestone's dependency is missing, the milestone stops at a written contract proposal to the API owner. Do not build against guessed routes (R-1).

---

## 4. Acceptance criteria

Each criterion is pass/fail. "Device" means the SM-A176B per §1.

### A0 — Honest baseline (no network)

| # | Criterion | How measured |
|---|---|---|
| A0-1 | No reachable screen shows fabricated personal data: Profile shows no level, badge, rank, or "verified sightings" count unless it comes from the server. | Device walkthrough of every enabled route; JVM/Compose test asserts the strings `Level`, `Badges`, `Eagle Eye` are absent from `ProfileScreen`. |
| A0-2 | Sign-in screen offers **only** Google Sign-In for the public; no "Sign up" and no email/password path in release builds (a debug-only seeded-account path is allowed if explicitly gated). | Compose test on `LoginScreen`; release APK manual check. |
| A0-3 | No code path marks the user as signed in. Local Draft capture is reachable without an account ("Get started"), and Profile says "Not signed in". | `OnboardingScreensTest`, `ProfileContentTest`; device walkthrough. |
| A0-4 | All existing JVM tests still pass; count does not drop (85 on 2026-12-08). | `testDebugUnitTest` report. |

### A1 — Sign-in and Contributor Consent (SR-1, SR-2)

| # | Criterion | How measured |
|---|---|---|
| A1-1 | A Google account signs in on the device and the app obtains a Supabase access token; the API accepts it (`GET` E-2 returns 200 `PROFILE_OK`). | Device run against the staging API. |
| A1-2 | With no recorded consent or an outdated `consentNoticeUuid`, every Contributor action (capture-to-submit, sync) is blocked and the Consent screen is shown; capture **of local Drafts** stays available offline. | Device: seed a second privacy notice → app shows Consent on next start. Unit test on the gate. |
| A1-3 | Consent screen shows the server's current notice version and a working link (absolute URL derived from configured web base + `privacy_notice.url`), the CC BY-NC 4.0 license, a display name pre-filled from the Google given name, and the attribution toggle. Submitting returns 200 `CONSENT_RECORDED`. | Device + instrumented Compose test with a fake API. |
| A1-4 | Access tokens are stored only in app-private, encrypted storage, excluded from backup and device transfer, and never logged. | Inspect `data_extraction_rules.xml`/`backup_rules.xml` diffs; `adb logcat` capture during sign-in contains no `eyJ` token prefix. |
| A1-5 | 401 `AUTH_REQUIRED` triggers one refresh attempt, then sign-out to the login screen; 503 `AUTH_NOT_CONFIGURED` shows a non-retrying error. | Unit tests with a fake HTTP layer, one per op code. |
| A1-6 | Every response is parsed via the envelope; UI messages come from `feedback.message`; unknown op codes fall back to a generic message without crashing. | Unit tests including an unknown op code. |
| A1-7 | If A1 is the first milestone to use the network, it adds `android.permission.INTERNET` in the same change as real sign-in (audit O-6); no other new permission. API base URL, Supabase URL and publishable key come from build configuration, not literals in Kotlin. | Manifest diff; grep for `https://` in `src/main/java`. |
| A1-8 | Web compliance pages updated in the same change set for any new on-device storage (token store) per web `AGENTS.md` rule 1/2 (D-21). | Linked `sentinel-web` PR. |

### A2 — Profile (SR-12)

| # | Criterion | How measured |
|---|---|---|
| A2-1 | Profile shows the server display name and attribution preference; edits persist (200 `PROFILE_UPDATED`) and survive app restart. | Device. |
| A2-2 | Display name validation matches the API limit (S-5) and shows the API's `feedback.message` on 400. | Unit test. |
| A2-3 | Sign out clears tokens and any cached server data; local unsynced Drafts are kept and the user is told so. | Device: sign out, sign in as same user, Drafts still present; inspect app storage for absent token. |
| A2-4 | Draft count shown is the real Room count (existing `ProfileViewModel`). | Existing test kept passing. |

### A3 — Photo upload and idempotent Draft sync (SR-6)

| # | Criterion | How measured |
|---|---|---|
| A3-0 | If `INTERNET` is not already present (A1 not built yet), A3 adds it in the same change as sync (audit O-6); no other new permission. | Manifest diff. |
| A3-1 | Sync runs automatically when the network returns, without the app in the foreground, and never reads location in the background. | Device: create 3 Drafts in airplane mode, close app, disable airplane mode → all 3 appear server-side within 15 minutes; manifest has no background-location permission. |
| A3-2 | **Idempotency:** replaying the same push 3 times yields exactly one server row per Draft `uuid` and one media row per photo uuid. | Instrumented/fake-server test + staging row count by uuid. |
| A3-3 | Interrupted sync (kill app or toggle airplane mode mid-upload) loses nothing and duplicates nothing; it resumes on next run. | Device drill, 5 repetitions, row counts unchanged after final sync. |
| A3-4 | Only Contributor-writable fields are sent (allowlist, S-3); `status`, `claimed_by`, `taxon_uuid`, `created_by`, `archived_at`, `public_location` never appear in a request body. | Unit test serializes a Draft and asserts the key set. |
| A3-5 | Photos > 10 MB or of a type outside `image/jpeg|png|webp` are rejected locally before upload (L-4, L-5). | Existing `DraftValidationTest` extended. |
| A3-6 | Status mapping: 2xx → mark synced; 403 `CONSENT_REQUIRED` → stop and show Consent; other 4xx → mark failed with message, no automatic retry; 5xx/network → retry with backoff (max interval ≤ 1 h). | Unit test table, one row per class. |
| A3-7 | A Draft edited after a successful sync is pushed again with a newer `updated_at`; an unedited Draft is not re-sent. | Unit test on the dirty predicate (`synchronized_at` vs `updated_at`, db-design-choices §6). |
| A3-8 | Room schema bumps to v2 with a migration; upgrade from a v1 database containing Drafts keeps every Draft and photo. `app/schemas/.../2.json` committed. | `MigrationTestHelper` instrumented test on device. |
| A3-9 | Exact coordinates never appear in logcat during capture or sync. | `adb logcat` capture grepped for the synthetic test latitude. |
| A3-10 | A synced Draft whose photo was stripped server-side is never re-uploaded. | Fake-server test. |

### A4 — My Observations, status, AI suggestion (SR-7, SR-8)

| # | Criterion | How measured |
|---|---|---|
| A4-1 | My Observations lists local Drafts and server Observations together, each with its status in the **API vocabulary** (D-1), and refreshes on pull-to-refresh and after sync. | Device + unit tests for every status value. |
| A4-2 | Edit is offered only in `needs_changes`; withdraw only before a Claim; other actions hidden. Server 409/`INVALID_STATUS_TRANSITION` shows its message and refreshes. | Unit tests per status. |
| A4-3 | The AI suggestion is shown only for the user's own Observations, always labeled exactly "AI-assisted suggestion — not verified", and its absence or failure never blocks submission. | Compose test for the label string; device check with AI disabled server-side. |
| A4-4 | Retry AI available only after a failed analysis; returns `AI_ANALYSIS_QUEUED`. | Unit test. |
| A4-5 | Exact Location is shown only on the owner's own Observations; nothing in the Android app shows other people's Observations (Explore stays off unless the spec changes). | `FeatureFlags.EXPLORE_ENABLED == false` test; device walkthrough. |

### A5 — Release hardening

| # | Criterion | How measured |
|---|---|---|
| A5-1 | Release build with R8 runs the full flow (sign-in → consent → capture → sync → status) on the device without crashes. | Device run of the signed release APK. |
| A5-2 | Cold start to first interactive screen ≤ 2 s on the device (median of 5). | Android Studio profiler / `adb shell am start -W`. |
| A5-3 | Capture-to-Draft-saved ≤ 3 s with a fix available, and capture works with location denied (Draft saved without location and flagged as missing). | Device stopwatch, 5 runs; existing validation test. |
| A5-4 | TalkBack can complete sign-in, consent, capture, and edit; touch targets ≥ 48 dp; text scales to 200 % without clipping key actions. | Manual accessibility drill on device. |
| A5-5 | `versionCode` increments; release tag follows `ACN.01.0.00Z` rules in `deployment/git-guidelines.md`. | Tag review. |
| A5-6 | No unhandled exception from unknown enum values (L-1 `textToCategory` `.first{}`) — unknown server values map to a safe fallback. | Unit test with an unknown category. **Met 2026-12-08** (LT8 Milestone 4, Defect 1): unknown values read as no category; `MalformedDataTest`. |

---

## 5. Changes that are out of scope for Android (by spec)

Reviewer and Administrator work, Reports, Explore tab, offline editing of already-submitted Observations, self-serve deletion, community features. Revisit only after `business-logic` changes.
