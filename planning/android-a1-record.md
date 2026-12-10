# Android milestone record — A1 (Google Sign-In and Contributor Consent)

Record for acceptance milestone **A1** ([android-milestone-acceptance.md](android-milestone-acceptance.md) §4, SR-1 and SR-2 of [business-logic-v1.1](../analysis/business-logic-v1.1.md)). Earlier records: [A0](android-milestone-a0-record.md), [LT8 M3](android-lt8-milestone-3-record.md), [M4](android-lt8-milestone-4-record.md), [M5](android-lt8-milestone-5-record.md).

| | |
|---|---|
| Repository | `sentinel-android`, **uncommitted working tree** on top of `main` @ `c4a70f7`. The owner reviews and commits |
| Team decision | "Way 1": native Google account popup (Credential Manager) → Google ID token → Supabase Auth `POST /auth/v1/token?grant_type=id_token` → Supabase access token → `sentinel-api` with `Authorization: Bearer`. Sign-in = sign-up; Google only; no email/password; no guest |
| API used | `vsubjcalapre/sentinel-api` `main` (PR #23 merged, `b959a7e`): `GET /v1/privacy-notice`, `GET /v1/me`, `POST /v1/me/consent`. `PATCH /v1/me` is left for A2 |
| Status 2026-12-10 | Hand-check sessions 1 (§7) and 2 (§8) done on the SM-A176B (Android 17), debug build. **314 JVM tests pass** (baseline 170); lint 0 errors; D1 device tests pass. Open: offline wording (F-9), H5 skipped on purpose, **H9 release build not done yet** |

## 1. Owner decisions (2026-12-10)

| # | Decision |
|---|---|
| D-A1-a | HTTP stack: platform `HttpURLConnection` + `org.json`. No supabase-kt, no Ktor, no OkHttp, no JSON library |
| D-A1-b | Navigation (plan §5 items 1–5) approved: Welcome link renamed "Sign in with Google"; Profile offers sign-in when signed out (fixes "sign-in unreachable after Get started"); new `Route.Consent` after sign-in, from Profile, and once per launch when Consent is missing/outdated; Back/"Not now" keeps the session; sign-out on Profile with a confirm |
| D-A1-c | Remove the merged `USE_BIOMETRIC` and `USE_FINGERPRINT` permissions (brought in by `androidx.biometric` via Credential Manager) |
| D-A1-d | Attribution on the **first** Consent: nothing preselected; the user must choose `display_name` or `anonymous` before "Agree and continue" works. On **re-consent**: start from the server's current value |
| D-A1-e | `sentinel-web` compliance update is **not** part of this change: follow-up F-1 below |

## 2. Configuration (all public, in `sentinel-android/gradle.properties`)

| Property | Value | Notes |
|---|---|---|
| `biomap.supabaseUrl` | `https://jblycndxaetoxuqchqqw.supabase.co` | Only `/auth/v1` is called |
| `biomap.supabasePublishableKey` | `sb_publishable_Gdgo…` | Build fails on an `sb_secret_`/`service_role` key |
| `biomap.googleWebClientId` | `1017246891971-v7v2…apps.googleusercontent.com` | Web client = Credential Manager `serverClientId` = ID-token audience |
| `biomap.apiBaseUrl` | `https://sentinel-api-six-jade.vercel.app` | Owner checked: `GET /v1/privacy-notice` → v1.0, uuid `392269ae-8923-4a41-9e93-8ede1a7f8ef9` |
| `biomap.webBaseUrl` | `https://biomap-leyte.vercel.app` | The API returns the notice URL as `/privacy` (`PUBLIC_WEB_BASE_URL` unset); the app joins it to this |

Checked by `app/build.gradle.kts` (https only, key prefix, client-ID suffix), copied to `BuildConfig`, read only through `config/AppConfig.kt`. A blank API or web URL keeps the sign-in button disabled.

Owner-confirmed outside the app (2026-12-10): Supabase Google provider on, Web client ID configured there, "Skip nonce checks" **off**, "Allow new users to sign up" **on**; `v1.0.0.sql` applied (`on_auth_user_created` exists, notice v1.0 in effect); deployed API uses the same project. Android OAuth clients in Google Cloud project 1017246891971 for `com.makersphere.biomapleyte`: debug SHA-1 `34:40:…:21:BB` (owner's PC debug keystore) and upload-key SHA-1 `16:3A:…:AF:5C`. Play App Signing SHA-1: later (F-3).

## 3. Dependencies added

| Library | Version | Why |
|---|---|---|
| `androidx.credentials:credentials` | 1.6.0 | Credential Manager (the account popup) |
| `androidx.credentials:credentials-play-services-auth` | 1.6.0 | Google provider on Android 8–13 |
| `com.google.android.libraries.identity.googleid:googleid` | **1.2.0** | `GetSignInWithGoogleOption`, `GoogleIdTokenCredential` |

**Deviation from the approved plan (1.2.1 → 1.2.0):** `googleid` 1.2.1 is compiled with Kotlin metadata **2.4.0**; our Kotlin 2.2.10 reads at most 2.3, so the build failed. 1.2.0 (metadata 2.1.0) has the same API (including the `…_SIWG_CREDENTIAL` type) and depends on credentials 1.6.0-beta01, which resolves to our 1.6.0. The plan checked the POM's stdlib version, not the metadata version. **Upgrade `googleid` only together with Kotlin.** Lint reports 1.2.1 as "newer version available"; that warning is expected.

Resolved (debug runtime): credentials 1.6.0, play-services-auth 21.1.1, play-services-identity-credentials 16.0.0-alpha08 (alpha, transitive), play-services-fido 21.0.0, play-services-auth-blockstore 16.4.0, androidx.biometric 1.1.0, androidx.core 1.16.0 (unchanged), kotlinx-coroutines 1.9.0. No new test dependencies.

## 4. What changed (summary)

- **Manifest:** `INTERNET` added; `USE_BIOMETRIC`, `USE_FINGERPRINT` removed. Merged manifests (debug and release) list exactly `CAMERA`, `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION`, `INTERNET`, `com.makersphere.biomapleyte.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`. No `ACCESS_NETWORK_STATE`.
- **New on-device storage:** `shared_prefs/auth_session.xml`: access token, refresh token, expiry, AES-256-GCM with an Android Keystore key. Excluded in `backup_rules.xml` and `data_extraction_rules.xml` (cloud and device transfer; lockstep 04 #11). No email, no name, no Google ID token stored. The Google given name is kept in memory only, for the first Consent pre-fill.
- **R8:** new `app/src/main/keepRules/credentials.keep` (Google's documented rule for `androidx.credentials.playservices.**`).
- **Code:** `config/AppConfig.kt`; `data/remote/` (`HttpTransport`, `ApiEnvelope`, `SentinelApi`); `data/auth/` (`SupabaseAuthClient`, `SessionStore` + `KeystoreTokenCipher`, `GoogleIdTokenSource` + `Nonce`, `AuthRepository`); `data/account/AccountRepository`; screens `SignInViewModel`, `ConsentForm`/`ConsentViewModel`/`ConsentScreen`; changed `Onboarding.kt` (Welcome, `LoginScreen`, `SignInScreen`), `ProfileScreens.kt`, `ProfileViewModel.kt`, `MainActivity.kt`, `SentinelApplication.kt`, `Navigation.kt`.
- **Session rules:** refresh 60 s before expiry (expiry counted from `expires_in` and the phone's clock); one refresh at a time (Supabase rotates refresh tokens); 401 → one refresh + one retry → second 401 ends the session; a network failure never signs out.
- **Nothing logs** tokens, names or bodies; `toString()` is redacted on every class that holds them.

## 5. Drift, follow-ups and open items

| ID | Item | Owner | Status |
|---|---|---|---|
| D-A1-1 | **Given-name drift.** Spec SR-2: display name pre-filled from the Google *given name*. Supabase does **not** store `given_name` for Google users (owner checked `raw_user_meta_data`: `full_name, name, picture, avatar_url, email, email_verified, sub, iss, provider_id, phone_verified`), so `handle_new_user` falls back to the **first word of `full_name`** ("Maria Clara Santos" → "Maria"). Android pre-fills from `GoogleIdTokenCredential.givenName` on the first Consent; after an app restart before consenting, the server's first-word name is used instead. Web sign-in will hit the same gap | specs / API / web | Open |
| D-A1-2 | 401 has two meanings: the API answers `AUTH_REQUIRED` both for a bad token and for a missing/archived profile (`auth.py`). The app can't tell them apart; a user without a profile row is signed straight out again ("Couldn't open your account") | API | Open |
| D-A1-3 | Acceptance A1-6 says UI text comes from `feedback.message`; for `CONFLICT` and `VALIDATION_ERROR` the server text is generic, so the app uses its own words for known codes and the server message only for unknown ones. A1-6 wording should say so | specs | Open |
| D-A1-4 | `PUBLIC_WEB_BASE_URL` is not set on the deployed API; the app resolves `/privacy` against `biomap.webBaseUrl`. If the API sets it later, nothing breaks (absolute https URLs are used as-is) | API | Worked around |
| F-1 | **`sentinel-web` compliance update (web owner).** Per `sentinel-web/AGENTS.md` rules 1–3 and audit D-21/O-4: disclose the Android on-device session store (`shared_prefs/auth_session.xml`: encrypted Supabase access + refresh token, kept until sign-out or session end, excluded from backup/transfer), Google Sign-In on Android via Credential Manager, and the existing on-device Drafts/photos/`start_choice.xml`. Acceptance A1-8 stays open until this lands | web owner | **Open, required before a public release** |
| F-2 | ~~The in-app `Route.PrivacyNotice` is a placeholder~~ → **Superseded 2026-12-10:** it now shows the Privacy Notice v1.0 text duplicated from sentinel-web (§7.2). **Switch back to the web link once the web app is deployed**, then remove the duplicate | Android | Open (F-7) |
| F-3 | Add the Play App Signing SHA-1 as another Android OAuth client before a Play release; each other developer's debug keystore SHA-1 too, or their debug builds get Google's "[28444] developer error" | team | Open |
| F-4 | R8: the Play-services provider path (Android 8–13) can't be exercised on the SM-A176B. After the first release build, confirm `androidx.credentials.playservices.CredentialProviderPlayServicesImpl` keeps its name in `app/build/outputs/mapping/release/mapping.txt` and the rule appears in `configuration.txt` | Android | Open (release build not made yet) |
| F-5 | A3 must check `AccountRepository.needsConsent` before any Contributor write; Drafts are not tied to an account on the phone (a second account signing in on the same phone would sync the first one's Drafts) | Android (A3) | Open |
| F-7 | **Notice text duplicated from `sentinel-web` at commit `0784659`** into `sentinel-android/app/src/main/java/com/makersphere/biomapleyte/data/legal/PrivacyNoticeV1.kt`. Until the web app is deployed, every change to `privacy.vue` / `compliance.ts` needs a new copy here and a matching `PrivacyNoticeV1.VERSION`; `PrivacyNoticeTextTest` fails on drift when `sentinel-web` sits next to `sentinel-android`. Once deployed, open `biomap.webBaseUrl` + notice URL again (`SentinelApi.resolveNoticeUrl` is kept for that) | Android + web owner | Open |
| F-8 | The web notice contains developer notes (§7.2, list) that the published notice should not show; also, it doesn't describe the Android app's on-device data (F-1) | web owner | Open |
| F-9 | Offline wording (session 2, S2-5): with airplane mode on, the app doesn't crash and recovers once online, but its message doesn't clearly say "No connection". Minor wording follow-up | Android | Open |
| F-6 | Skills 01/08/13/15 are stale (API routes, new dependencies). Not edited: `development/skills/` is on hold until the team approves the rewrite | specs | Held |

## 6. Device evidence (SM-A176B) — to fill in

Record: build type, Android version and One UI version (Settings → About phone → Software information), date/time, network. No names, emails or tokens in this record.

| # | Step | Result | Notes |
|---|---|---|---|
| D1 | `./gradlew connectedDebugAndroidTest` (only the SM-A176B attached) | ___ / ___ passed | includes `KeystoreSessionTest` |
| H1 | First sign-in and Consent | ___ | |
| H2 | Close the popup | ___ | |
| H3 | Offline | ___ | |
| H4 | Rotation and "Don't keep activities" | ___ | |
| H5 | Re-consent and 409 (only with team agreement) | ___ | |
| H6 | Silent refresh after > 1 h | ___ | |
| H7 | Sign out, restart, sign in again | ___ | |
| H8 | Logs contain no tokens | ___ | |
| H9 | Release build (later) | ___ | |

## 7. Hand-check session 1 (2026-12-10, SM-A176B, debug) and fixes

Owner's results: H1 steps 1–3 pass (popup, sign-in, full given name pre-filled). H4a rotation pass. **Two false "No connection" messages** with the internet working (right after the first sign-in; and H4b after "Don't keep activities" → Home → reopen); TRY AGAIN worked both times, form intact. **H1 step 6 fail:** "Read the Privacy Notice" opened `https://biomap-leyte.vercel.app/privacy` → 404 (web app not deployed). D1 not run. Phone log: `C:\LT8-evidence\a1\h1-h4-logcat.txt` (outside the repositories; UTF-16; not copied).

### 7.1 Fix 1: false "No connection" — cause

**Found in the log (verified):** both failures were **DNS lookups by the app that timed out on a working network**, not missing network, stale connections or timeouts of ours:

| Time | Event (system log, app uid 10411) | Meaning |
|---|---|---|
| 19:09:21.948 | `DNS Requested … SUCCESS, 27ms` | Supabase sign-in host resolved; sign-in worked |
| 19:09:29.911 | `DNS Requested … 255(TIMEOUT), isBlocked=false, 6011ms` | next lookup (the API host, for `GET /v1/me`) timed out → "connection error" |
| 19:09:40.683 | `… SUCCESS, 50ms` | TRY AGAIN: lookup worked |
| 19:14:45 / 19:14:53 | `always_finish_activities` set; MainActivity recreated | H4b |
| 19:14:59, 19:15:09, 19:15:18 | `… 255(TIMEOUT), isBlocked=false, ~6010ms` each | the notice request's lookups timed out → "No connection" |
| 19:15:25 | `… SUCCESS, 96ms` | lookup worked; TRY AGAIN succeeded |

- `isBlocked=false`: Android did not block the app's network; the DNS server didn't answer in time. A failed lookup ends in `UnknownHostException`, which the app mapped to "No connection". The app logs no exceptions, so the exception class is **inferred** from the DNS events, not read from the log.
- (a) **Stale keep-alive connections:** the log shows Android destroying the app's TCP sockets when it went to the background (`InetDiagMessage: Destroyed live tcp sockets for uids={10411}` at 19:10:54, 19:13:02, 19:14:29, 19:19:15), so a pooled connection *can* be dead when reused. **No reported failure coincides with it**; both failures happened at the DNS step, before any connection.
- (b) **Vercel cold start vs our timeouts (10 s connect, 15 s read):** not the cause. The failures came 6 s into the DNS lookup, before connecting; our timeouts were never reached.
- Unverified: why this network's DNS times out for the Vercel host after a pause (DNS server or Private DNS setting). Android also remembers a failed lookup for a few seconds, so an immediate retry can fail at once (inferred from libcore behavior, not seen in this log).

**Fix (code):** `data/remote/HttpTransport.kt`:
- `classifyNetworkFailure` sorts every failure, using the time it took: `UnknownHostException` in under 1.5 s → `NoNetwork`; slower → `DnsFailed`; `SocketTimeoutException` → `TimedOut`; reset/abort/broken pipe/EOF (also inside TLS errors) → `ConnectionLost`; no route/`ENETUNREACH` → `NoNetwork`; else `Other`.
- **Only `NoNetwork` is worded "No connection".** Everything else says the server didn't answer and to wait a few seconds (`AccountProblem.Unreachable`, `SignInProblem.SignInUnreachable` / `AccountCheckUnreachable`).
- `RetryGetOnceTransport` (renamed from `RetryStaleGetTransport`) retries a **GET once**: at once on `ConnectionLost`, and after **2 s** on `DnsFailed` (slow DNS on a working network; owner's request, 2026-12-10). Never a POST (`/v1/me/consent`, Supabase token calls), never a timeout or no-network. Tests: `NetworkFailureTest` (incl. "consent POST is sent exactly once when its connection breaks" and "slow-DNS GET waits 2 s and retries once; POST never").

### 7.2 Fix 2: Privacy Notice inside the app (owner decision: option A)

- `Route.PrivacyNotice` now shows the **Privacy Notice v1.0 text copied word for word** from `sentinel-web` commit `0784659` (`app/pages/privacy.vue`, `app/data/compliance.ts` `COMPLIANCE_META.policyVersion = '1.0'`, title/version/effective date from `app/layouts/compliance.vue`). Code: `data/legal/PrivacyNoticeV1.kt`; layout only in `ui/screens/PrivacyNoticeScreen.kt` (web tables as one card per row). No wording written or changed.
- Consent's "Read the Privacy Notice" opens this screen (not the browser); the license link is unchanged.
- If `GET /v1/privacy-notice` returns a version other than `PrivacyNoticeV1.VERSION` ("1.0"), the Consent screen says the in-app text is out of date and **Agree stays disabled**.
- **Web text left out (developer notes), for the web owner:**
  1. ~~Opening callout, second sentence~~ (the "Active now" / "On launch" explanation, which mentions `v1.0.0.sql`). **Put back word for word on the owner's request (2026-12-10)**; now shown in the app.
  2. Section 2 introduction: "Every server-side dataset below is derived directly from the `sentinel-web` runtime, `sentinel-api`, and the `v1.0.0.sql` database schema:"
  3. Third-party processor "Supabase Inc.", note column: "Client-side Supabase Auth is active for sign-in; database and private object storage tables activate as sentinel-api endpoints launch."
- Kept as plain text although the web pages they point to are not online yet: "/explore", "Cookie Policy", "Data Deletion page … prefilled request button", the `privacy@makersphere.ph` address (not a tappable link).
- Observed while copying (no action taken): the notice describes web browser storage only and nothing of the Android app's on-device data (F-1).

## 8. Device evidence, session 2 (2026-12-10, SM-A176B, Android 17, debug)

Owner's results. No names, emails or tokens recorded.

| # | Step | Result | Notes |
|---|---|---|---|
| D1 | `connectedDebugAndroidTest` | **Pass** (BUILD SUCCESSFUL) | First run failed: Espresso 3.5.1 calls the hidden `InputManager.getInstance()`, removed in Android 17, so both Compose device tests (`DraftJourneyTest`, `DraftRecreationTest`) failed before any check. Bumped test-only libraries to Espresso 3.7.0 / `androidx.test.ext:junit` 1.3.0 (`gradle/libs.versions.toml`); re-run passed |
| S2-1 | In-app Privacy Notice from Consent | **Skipped** | Consent was already given in session 1, so the Consent screen no longer opens |
| S2-2 | In-app Privacy Notice from Profile | **Pass** | After re-installing: the first Run from Android Studio didn't install the update |
| S2-3 | Pause, then first request (Fix 1) | **Pass** | |
| S2-4 | "Don't keep activities" again (H4b) | **Pass** | |
| S2-5 | True offline | **Pass with follow-up** | No crash; recovers once online. The message doesn't clearly say "No connection" (F-9) |
| H7.1–4 | Sign out (Cancel, Sign out), restart, sign in again | **Pass** | |
| H2 | Close the popup | **Pass** | |
| H6 | Silent refresh | **Pass** | Signed in about 20:37; still signed in after 65+ minutes |
| H8 | Logs | **Pass** | 0 matches for `eyJ`, 0 matches for the account email |
| H5 | Re-consent and 409 | **Skipped on purpose** | Would change the live Privacy Notice for every user (single shared Supabase project). Covered by `ConsentViewModelTest` (re-consent pre-fill, 409 untick/reload, version gate) |
| H9 | Release build | **Not done yet** | Also needed for F-4 (R8 `mapping.txt` check) |

**Other observations:**
- One sign-in attempt failed with `GetCredentialCustomException`, and some requests failed at the DNS step. The owner traced both to the Wi-Fi's slow DNS: at the same time, `git` on the laptop on the same Wi-Fi also failed with "Could not resolve host". This matches the session 1 cause (§7.1). It is a network condition, not an app defect.
