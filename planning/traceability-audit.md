# Traceability audit: specifications ↔ API ↔ web ↔ Android

**Purpose:** Map every requirement in the agreed business logic to where it is (or is not) implemented, the data/API contract it depends on, its security behavior, and the tests that prove it. Record drift, contradictions, missing endpoints, schema issues, and undocumented configuration so they can be resolved by the owning repository before Android integration work starts.

**Historical matrix note:** Sections 2–12 retain the 2026-12-08 audit baseline and are superseded for Issue #9, Privacy Notice/Profile, AI Analysis, and current repository snapshots by the update immediately below. Do not treat older status symbols or test counts in those sections as current. The code wins; this document is a bug wherever it disagrees with code.

| Repository | Branch / commit | Remote | How verified |
|---|---|---|---|
| `sentinel-specs` | `main` @ `cfef77e` (equal to `origin/main`) | `BigDrems/sentinel-specs` | Current Issue #9 addendum and migration reviewed; tree clean |
| `sentinel-api` | `feature/issue-9-observation-management` @ `acda2d2` plus local edits | `vsubjcalapre/sentinel-api` | Local tests: **373 passed**; no live PostgreSQL/Supabase or Gemini verification |
| `sentinel-web` | `main` @ `0784659` (equal to `origin/main`) | `BigDrems/sentinel-web` | Submission, observation and consent contracts inspected; live API integration not run |
| `sentinel-android` | `feature/9-observation-management` @ `c4a70f7` (one commit behind `origin/main`) | `BigDrems/sentinel-android` | Local Draft/sync implementation inspected; no automatic API sync |

Branches **excluded** as non-authoritative: `sentinel-api` `feature/sentinel-api-backend` (old, unmerged, superseded by `main` per project owner), `feature/sentinel-api-web-proxy` and `sentinel-web` `feature/sentinel-web-api-proxy` (unmerged). They are mentioned only where they create a trap (see D-14, D-15).

**Historical Android update (2026-12-08):** Android fixes for D-16 and D-17 were recorded in the working tree; see §10. The current Issue #9 feature branch is behind `origin/main` and must not be conflated with that newer remote state.

**Contributor lifecycle update:** `sentinel-api` implements upload, per-Observation submit/replay, owner-scoped reads, Needs Changes edit/resubmit, pre-claim withdrawal, media sanitization, and lifecycle auditing. The API includes the Web's `/v1/privacy-notice/current` compatibility alias. The latest full local API suite passes (**373 passed**). The migration has not been executed against PostgreSQL/Supabase; live Web-to-API and Gemini behavior are unverified. Android Draft sync remains unimplemented.

Legend: ✅ implemented and tested · 🟡 partial · ❌ not implemented · ⛔ contradicts spec · — not applicable to this component.

---

## Current Issue #9 follow-up (supersedes historical rows above)

| Repository | Audited state | Issue #9 relevance |
|---|---|---|
| `sentinel-api` | Local `feature/issue-9-observation-management` at `acda2d2`; three commits ahead of `origin/feature/issue-9-observation-management`, no commits behind; approved local follow-up edits remain uncommitted. | API provides upload, idempotent per-Observation submit/replay, owner-scoped reads, Needs Changes edit/resubmit, withdrawal, and transactional lifecycle audit. |
| `sentinel-specs` | `main` at `cfef77e`, fast-forwarded to `origin/main`; clean. | `development/migration/v1.0.1.sql` contains the lifecycle RPC and now serializes submissions by `clientUuid` using a transaction advisory lock. Migration has not been run against PostgreSQL/Supabase. |
| `sentinel-web` | `main` at `0784659`, equal to `origin/main`; clean. | Existing upload/submit/edit/withdraw/AI retry calls match API behavior by code inspection. Consent onboarding uses `/v1/privacy-notice/current`; API now supports it as an alias. Live web-to-API execution is unverified. |
| `sentinel-android` | Local `feature/9-observation-management` at `c4a70f7`, one commit behind `origin/main` at `db11a8d`; no same-name remote branch; clean. | Local branch still has local-only Drafts and no automatic network sync. The newer remote-main commit is sign-in/consent work that the local feature branch has not incorporated. Do not assume remote-main changes exist on this feature branch. |

| Requirement area | Current implementation and evidence | Remaining verification/work |
|---|---|---|
| Observation lifecycle | API submission/replay, ownership checks, reads, Needs Changes updates and pre-claim withdrawal use the lifecycle RPC. API also sanitizes media before attachment and records lifecycle audits. | PostgreSQL has not executed the migration. API tests use fakes; actual SQL transaction behavior needs staging or a PostgreSQL integration test. |
| Idempotency | Same-owner sequential replay returns the existing Observation; foreign-owner UUID reuse is rejected. The migration serializes concurrent submissions for the same UUID before media validation. | Advisory-lock behavior has not been run against PostgreSQL in this environment; the API suite cannot prove lock semantics. |
| Web compatibility | Web upload, create, PATCH alias, own-list, withdrawal and AI retry request shapes are supported. `/v1/privacy-notice/current` is now an alias for `/v1/privacy-notice`. | Web tests use a mock client; live Web-to-API and Storage verification remains outstanding. |
| Android | API supplies per-record submit and own-read primitives. | Offline Draft synchronization, media upload mapping, durable retry/conflict handling and network sync tests remain unimplemented on the local Issue #9 branch; authentication/sync design must be agreed before this work. |
| AI Analysis | Gemini provider, best-effort lifecycle hook and authenticated `/v1/me/observations/{uuid}/ai/retry` endpoint exist; mocked provider and route tests exist. | Live Gemini/provider behavior is unverified. The Android milestone's queued `/ai-analysis` contract still differs from the synchronous `/ai/retry` API contract and needs an owner decision. |
| Validation | Focused Privacy Notice/OpenAPI/observation tests: **82 passed**. Full API suite: **373 passed**. | These are local automated tests, not live infrastructure tests. |

---

## 1. Sources of truth (in precedence order)

1. **Product behavior:** [`analysis/business-logic-v1.1.md`](../analysis/business-logic-v1.1.md) (says so itself).
2. **Data:** [`development/migration/v1.0.0.sql`](../development/migration/v1.0.0.sql) plus forward migrations in `development/migration/`.
3. **HTTP contract:** `GET /v1/openapi.json` served by `sentinel-api` (business logic, Notes). Generated by `sentinel_api/openapi.py`; it documents registered non-internal routes.
4. **Sync conventions:** [`db-design-choices.md`](../db-design-choices.md) (generic; see D-5, D-6 for where v1.0.0.sql/API diverge from it).
5. **API decisions:** `sentinel-api/docs/adr/0001-service-role-database-access.md`, `0002-signed-upload-and-server-exif-stripping.md`, `sentinel-api/CLAUDE.md`.
6. **Web decisions:** `sentinel-web/docs/adr/0001-nuxt-web-stack.md`, `sentinel-web/AGENTS.md` (Policy Maintenance Rule).

---

## 2. Requirement traceability matrix

Requirement IDs are the numbered System Requirements (SR) in business-logic-v1.1. Paths are relative to each repository root.

| ID | Requirement (short) | Schema (v1.0.0.sql) | API `main` | Web `main` | Android `main` | Tests | Status |
|---|---|---|---|---|---|---|---|
| SR-1 | Google Sign-In; email/password only for seeded test accounts | `handle_new_user()` trigger on `auth.users` creates `profile` (no email copied) | Verifies Supabase JWTs locally: `sentinel_api/jwt_verifier.py` (`SupabaseJwtVerifier`, ES256/RS256 via JWKS, HS256 fallback), `sentinel_api/auth.py` (`require_auth`, profile lookup, archived → 401). No sign-in route (Supabase Auth is the IdP). | ❌ none | ✅ (honest) `ui/screens/Onboarding.kt` `LoginScreen`: one disabled "Sign in with Google" button marked not yet available; no sign-in is simulated (was ⛔, §10.1) | API `tests/test_auth.py` (8 fns), `tests/test_app.py::test_bearer_session_stub_fails_closed_until_configured` | 🟡 API verify only |
| SR-2 | Consent (current Privacy Notice + CC BY-NC 4.0 + display name + attribution) before contributing; renew on notice change | `privacy_notice`, `profile.consent_*`, `profile_consent_complete_chk`, `current_privacy_notice_uuid()`, `has_current_consent()`, `trg_observation_consent` | `auth.require_current_consent` decorator (compares `profile.consentNoticeUuid` to `current_privacy_notice_uuid` RPC). Op codes `PRIVACY_NOTICE_OK`, `CONSENT_RECORDED`, `CONSENT_REQUIRED` registered. **No route** to read the notice or record consent. | Compliance pages describe it; no capture UI | `ui/screens/PrivacyNoticeScreen.kt` is an explicit placeholder | `test_auth.py` (consent gate cases) | ❌ endpoints missing |
| SR-3 | Explore approved Observations: map + list, filter category/date, Public Location, date-only | `public_location` trigger, `idx_observation_status_observed_cat` | ✅ `GET /v1/observations` (`category`, `date_from`, `date_to`, `limit` ≤100 default 50, `offset`); Manila-day bounds; `sentinel_api/public_exploration.py` | ❌ no map/list page | Deferred by spec; `config/FeatureFlags.kt` `EXPLORE_ENABLED=false` | `tests/test_public_exploration.py` | 🟡 API only |
| SR-4 | Approved Observation detail: photos, confirmed Taxon, date, Public Location, attribution, license | as above + `observation_media.exif_stripped_at` | ✅ `GET /v1/observations/{uuid}` → 404 `NOT_FOUND` for unknown/unapproved/invalid uuid; `photoUrls` signed 300 s | ❌ | Deferred (`Route.Detail` disabled) | `test_public_exploration.py` | 🟡 API only |
| SR-5 | Submit on Web: location (GPS/pin/manual), photos, notes, optional Taxon/Claimed Name, sensitive flag | `observation`, `observation_media` | 🟡 `POST /v1/uploads` issues a server-minted media UUID; `POST /v1/observations` creates an Observation and sanitizes/attaches its media. Web's PATCH path is retained as a compatibility alias. | Existing submission forms/mock behavior; live API integration is not verified | — | API parser/media tests; included in full 289-test pass | 🟡 API implemented; clients not live-verified |
| SR-6 | Android offline Drafts that sync automatically and idempotently | client-minted `uuid`, `touch_updated_at()` (keeps client `updated_at`) | 🟡 `POST /v1/observations` is an idempotent per-Observation push keyed by `clientUuid`; own reads support `updated_since`. This is not a batch sync API. | — | 🟡 Local Drafts only: Room `data/local/*` (`observation`, `observation_media` tables, schema v1 exported to `app/schemas/.../1.json`), CameraX capture, one-shot location, validation `missingForSubmit`. No network, no `INTERNET` permission, no sync state beyond `LOCAL_DRAFT` | Android `DraftRepositoryTest`, `DraftValidationTest`, `CaptureFlowTest`, `DraftFormTest`; API suite: 289 passed | 🟡 API capability only; Android sync remains out of scope |
| SR-7 | AI species suggestion labeled "not verified", own Observations only | `ai_analysis` (one row per observation+type) | ❌ `GEMINI_API_KEY` parsed (`Settings.require_gemini`) but no client, worker, or route | ❌ | ❌ (disabled `Route.Analysis` is prototype UI) | none | ❌ |
| SR-8 | My Observations: status, edit in Needs Changes, withdraw before Claim, retry AI | status enum, `observation_claim_state_chk` | 🟡 Own list/detail, Needs Changes-only edit/resubmit, and pre-claim withdrawal routes are implemented. The existing AI retry route remains separate. | Existing mock behavior; live API integration is not verified | 🟡 `FieldLogScreen.kt` lists **local** Drafts only | API suite: 289 passed; `FieldLogTextTest` | 🟡 API implemented; client integration pending |
| SR-9 | Reviewer claim, inspect Exact Location + AI, link Taxon, change sensitivity, approve / request changes / reject (reason) | `review_event` (immutable), `observation_no_self_claim_chk`, `observation_approved_taxon_chk` | ❌ Op codes reserved (`OBSERVATION_CLAIMED`, `ALREADY_CLAIMED`, `SELF_CLAIM_NOT_ALLOWED`, `REASON_REQUIRED`, `TAXON_REQUIRED`, …); `require_role` exists, unused | ❌ | — (Web only by spec) | none | ❌ |
| SR-10 | Admin Reports by status/category/month + total Contributors, CSV, `<5` suppression | `report_observation_counts(p_from,p_to)` | 🟡 adapter `SupabaseDatabase.report_observation_counts` + `translation.report_count_row_to_api`; no route, no CSV | ❌ | — | `test_database.py`, `test_translation.py` | 🟡 adapter only |
| SR-11 | Read Privacy Notice; request access/correction/erasure via Data Protection Contact | `privacy_notice` seed `1.0` → `/privacy`; `erase_contributor(p_account)` | 🟡 `SupabaseDatabase.erase_contributor` adapter (console-only by spec, so no route is correct) | ✅ `/privacy`, `/data-deletion` (mailto builder `buildDataDeletionMailto`), prerendered | Placeholder notice screen | web `tests/compliance.test.ts` (not run here) | 🟡 Web ✅, Android ❌ |
| SR-12 | Change display name + attribution; sign out | `profile.display_name`, `public_attribution_enabled` | ❌ `PROFILE_OK`/`PROFILE_UPDATED` reserved; no `/v1/me` | ❌ | 🟡 `ProfileScreens.kt` `ProfileContent`: "Not signed in" + real local Draft count only (gamification removed, §10.1); server profile still ❌ | none | ❌ |

### 2.1 Required Solution Layers (security and privacy by design)

| Rule (business logic) | Where enforced | Evidence / test | Status |
|---|---|---|---|
| Authorization in the API on every route; RLS as defense in depth | `auth.require_auth`, `require_role(UserRole…)`, `require_current_consent`; service role bypasses RLS (ADR-0001) | `test_auth.py`; no protected route exists yet, so "every route" is vacuously true | 🟡 |
| Public endpoints never return Exact Location or AI output | `public_exploration._OBSERVATION_LIST_COLUMNS` / `_DETAIL_COLUMNS` select `publicLocation` only; OpenAPI `additionalProperties: false` | `test_public_exploration.py` | ✅ |
| Sensitive Records publish ~5 km grid centroid | `snap_to_grid_5km` (0.045°) + `compute_public_location` trigger; API exposes `isGridMasked`, `gridPrecisionKm=5` | schema logic untested (no DB tests); API projection tested | 🟡 |
| EXIF/GPS stripped server-side; signed URLs only after strip | Pillow re-encoding in `sentinel_api/observation_media.py`; `SupabaseStorage._validate_exif_stripped_at` gate; public and Contributor projections filter `exifStrippedAt IS NOT NULL` | `test_storage.py`, `test_public_exploration.py`, `test_observations.py`; API suite: 289 passed | 🟡 sanitization tested; DB integration/migration not run |
| Private bucket, short-lived signed URLs | `DEFAULT_SIGNED_READ_TTL_SECONDS=300`, max 900 | `test_storage.py` | ✅ (bucket privacy not in migration — S-12) |
| Daily Retention Purge (90 d / 24 h / 1 y) | `run_retention_purge()` RPC + adapter | `test_database.py` | ❌ no route, no scheduler (`vercel.json` has no `crons`), `CRON_SECRET` unused |
| Audit Log: identifiers only | `sentinel_api/audit.py` `record_audit_event`; lifecycle RPC inserts audit rows in the same transaction | `test_audit.py`, observation upload test; API suite: 289 passed | 🟡 profile/upload events use the validated writer; submit/update/withdraw are transactional in migration |
| App logs exclude IP, bodies, tokens | `errors.py` logs generic messages; secrets `repr=False` | `test_app.py::test_unexpected_error_is_logged_but_not_exposed` | 🟡 see R-6 (chained PostgREST details) |
| No per-user trails (no contributor id publicly) | public projection omits `createdBy`; attribution = display name or "Anonymous Contributor" | `test_public_exploration.py` | ✅ API · ✅ Android gamification removed (§10.1) |
| Aggregation threshold `<5` | `report_observation_counts` CASE | none (no DB tests) | 🟡 |
| Android reads location only at capture, never background | `location/LocationReader.kt` one-shot `getCurrentLocation`, 15 s timeout; manifest has no `ACCESS_BACKGROUND_LOCATION` | `CaptureFlowTest` | ✅ |
| Drafts never leave the phone via backup | `res/xml/data_extraction_rules.xml`, `backup_rules.xml`, `allowBackup=false` | manual only | ✅ (untested) |
| AI never authoritative / never public / failures never block | — | — | ❌ (nothing built) |

---

## 3. API contract inventory (what exists on `main`)

Envelope for every JSON response except `GET /v1/openapi.json`: `{ "data": <payload|null>, "feedback": { "opCode": <OperationCode>, "message": <string> } }` (`sentinel_api/envelope.py`). Errors always have `data: null`; exception text is never returned (`sentinel_api/errors.py`).

| Method + path | Auth | Success | Errors (status → opCode) | Notes |
|---|---|---|---|---|
| `GET /v1/health` | none | 200 `HEALTH_OK`, `{status:"ok"}` | — | Works with no credentials |
| `GET /api/health` | none | same | — | Legacy alias, **deliberately absent** from OpenAPI |
| `GET /v1/openapi.json` | none | 200 raw OpenAPI 3.1.0, `info.version` `1.2.0` | — | Not enveloped |
| `GET /v1/taxa?limit&offset` | none | 200 `TAXA_LISTED`, `TaxonSummary[]` `{id, commonName, scientificName, category, sensitiveByDefault}` ordered by `commonName` | 400 `VALIDATION_ERROR`, 503 `DATABASE_UNAVAILABLE` | default limit 100 |
| `GET /v1/observations?category&date_from&date_to&limit&offset` | none | 200 `OBSERVATIONS_LISTED`, `PublicObservation[]` | 400 `VALIDATION_ERROR`, 503 `DATABASE_UNAVAILABLE` / `SERVICE_UNAVAILABLE` | ordered `observedAt desc, uuid desc`; dates are Asia/Manila calendar days |
| `GET /v1/observations/{uuid}` | none | 200 `OBSERVATION_OK`, `PublicObservationDetail` (+`description`, `habitatNotes`, `behaviorNotes`, `photoUrls`) | 404 `NOT_FOUND`, 503 | invalid uuid → 404, not 400 |
| `POST /v1/uploads` | auth + current Consent | 201 `UPLOAD_URL_ISSUED`, server-minted media id, signed URL and storage path | 400, 401, 403, 503 | file types jpeg/png/webp; 10 MB request-size limit |
| `POST /v1/observations` | auth + current Consent | 201 `OBSERVATION_SUBMITTED`; 200 for same-owner replay | 400, 401, 403, 409, 503 | `clientUuid` is the idempotent identity; server sanitizes and attaches owned media |
| `GET /v1/me/observations?updated_since&limit&offset` | auth | 200 `OBSERVATIONS_LISTED`, own Observation array | 400, 401, 503 | own Exact Location/status/AI; API status vocabulary; Android network sync not implemented |
| `GET /v1/me/observations/{uuid}` | auth | 200 `OBSERVATION_OK`, owned Observation detail | 401, 404, 503 | foreign and missing UUIDs both return 404 |
| `PATCH /v1/me/observations/{uuid}` | auth + current Consent | 200 `OBSERVATION_UPDATED` | 400, 401, 403, 404, 409, 503 | only Needs Changes; `PATCH /v1/observations/{uuid}` is a web compatibility alias |
| `POST /v1/observations/{uuid}/withdraw` | auth | 200 `OBSERVATION_WITHDRAWN` | 401, 404, 409, 503 | allowed only while unclaimed and submitted/Needs Changes |

`PublicObservation` = `{id, taxon:TaxonSummary, observedOn:"YYYY-MM-DD", publicLocation:{latitude, longitude, isGridMasked, gridPrecisionKm:5|null}, isSensitive, attribution, license:"CC BY-NC 4.0", thumbnailUrl|null}`.

Cross-cutting errors from `errors.py`: 401 `AUTH_REQUIRED` (missing/invalid bearer, unknown or archived profile, unknown role), 503 `AUTH_NOT_CONFIGURED` (no JWKS URL and no JWT secret), 403 `FORBIDDEN` (role or ownership conflict), 403 `CONSENT_REQUIRED`, 405 `METHOD_NOT_ALLOWED`, 413 `PAYLOAD_TOO_LARGE`, 429 `RATE_LIMITED`, 500 `INTERNAL_ERROR`. CORS preflight: 200 `CORS_PREFLIGHT_OK` or 403 `CORS_ORIGIN_DENIED` (`CORS_ALLOWED_ORIGINS`, no wildcard). Android does not send `Origin`, so CORS does not apply to it.

### 3.1 Missing endpoints (required by spec, absent on `main`)

Paths below are **proposals** derived from reserved op codes and ADRs. They are not a contract until they appear in `GET /v1/openapi.json`; the API owner decides naming. Android must not code against them before that.

| # | Capability (SR) | Evidence it is expected | Proposed shape | Blocks Android milestone |
|---|---|---|---|---|
| E-1 | Current Privacy Notice (SR-2, SR-11) | `PRIVACY_NOTICE_OK` | `GET /v1/privacy-notice` → `{uuid, version, url, effectiveAt}` | A1 |
| E-2 | Own profile read (SR-2, SR-12) | `PROFILE_OK` | `GET /v1/me` → role, displayName, publicAttributionEnabled, consent state vs current notice | A1, A2 |
| E-3 | Record Consent (SR-2) | `CONSENT_RECORDED` | `POST /v1/me/consent` `{privacyNoticeUuid, acceptPrivacyNotice: true, acceptLicense: true, displayName, attributionPreference}`; the server sets the consent and license times. Defined in open PR #23 (`sentinel-api` `feature/6-privacy-consent-profile` @ `bd7c3f1`), not merged (updated 2026-12-08, DR-5) | A1 |
| E-4 | Update profile (SR-12) | `PROFILE_UPDATED` | `PATCH /v1/me` | A2 |
| E-5 | Signed upload URL (SR-5, SR-6) | ADR-0002, `UPLOAD_URL_ISSUED` | ✅ `POST /v1/uploads` accepts `{fileType,fileSize}` and creates an unattached row with a server-minted media UUID. Apply migration `v1.0.1.sql` before deploying. | API delivered; Android integration pending |
| E-6 | Create/sync Observations (SR-5, SR-6) | `OBSERVATION_SUBMITTED`, `MEDIA_NOT_READY`, forward migration | ✅ per-record `POST /v1/observations` keyed by `clientUuid`; strict API/RPC allowlists, transactional owner/status checks and audit, media attach + EXIF strip. No batch push or Android sync worker. | API delivered; Android integration pending |
| E-7 | Own Observations pull (SR-6, SR-8) | `OBSERVATIONS_LISTED` reuse; auth-scoped ownership filter | ✅ `GET /v1/me/observations?updated_since` includes API status vocabulary, Exact Location and own AI suggestion; detail uses the same ownership boundary. | API delivered; Android integration pending |
| E-8 | Edit in Needs Changes / withdraw (SR-8) | `OBSERVATION_UPDATED`, `OBSERVATION_WITHDRAWN`, `INVALID_STATUS_TRANSITION` | ✅ `PATCH /v1/me/observations/{uuid}` (plus web compatibility alias) and `POST /v1/observations/{uuid}/withdraw`; DB locks and validates lifecycle state and audits atomically. | API delivered; client integration pending |
| E-9 | AI Analysis run + retry (SR-7, SR-8) | `AI_ANALYSIS_QUEUED`, `AI_ANALYSIS_UNAVAILABLE` | worker + `POST /v1/me/observations/{uuid}/ai-analysis` | A4 |
| E-10 | Review Queue, claim/unclaim, decide, sensitivity (SR-9) | `REVIEW_QUEUE_LISTED`, `OBSERVATION_CLAIMED`, … | `/v1/review/*` | — (Web) |
| E-11 | Reports + CSV (SR-10) | `REPORT_GENERATED` | `GET /v1/reports`, `GET /v1/reports.csv` | — |
| E-12 | Retention Purge trigger | `RETENTION_PURGE_COMPLETED`, `CRON_SECRET` | `POST /v1/internal/retention-purge` + Vercel cron | — (but A3 relies on it for orphaned uploads) |

---

## 4. Data contract and lockstep inventory

| # | Fact | Copies (must change together) | State |
|---|---|---|---|
| L-1 | Wildlife categories `bird, mammal, reptile, amphibian, insect, other` | `v1.0.0.sql` enum `wildlife_category`; API `translation.WILDLIFE_CATEGORIES`; OpenAPI `WildlifeCategory`; Android `data/local/DraftEntities.kt` `WildlifeCategory` + `Converters.categoryToText/textToCategory` | ✅ match. Android `textToCategory` crash on an unknown value **fixed 2026-12-08** (LT8 Milestone 4, Defect 1): unknown values read as no category and are logged; `MalformedDataTest` |
| L-2 | Observation status | SQL `observation_status` (`submitted, under_review, needs_changes, approved, rejected, withdrawn`); API `OBSERVATION_STATUS_DB_TO_API` (`pending, claimed, needs_changes, approved, rejected, withdrawn`) | ⚠️ two vocabularies (D-1) |
| L-3 | Role | SQL `user_role` (`admin`); API `UserRole.ADMINISTRATOR` (`administrator`) + module-level assert in `auth.py` | ⚠️ D-2 |
| L-4 | 10 MB photo cap | SQL `observation_media.file_size ≤ 10485760`; API `storage.MAX_OBJECT_BYTES`; Android `DraftValidation.MAX_PHOTO_BYTES`; web `compliance.ts` text | ✅ |
| L-5 | Media types `image/jpeg, image/png, image/webp` | SQL `media_file_type`; Android `DraftMedia.fileType` default `image/jpeg`; web text | ✅ (no API validator yet) |
| L-6 | ~5 km grid | SQL `0.045`; API `GRID_PRECISION_KM=5`; web `privacy.vue` "0.045°" | ✅ |
| L-7 | Policy version / effective date | SQL seed `privacy_notice('1.0', '/privacy', 2026-11-01+08)`; web `COMPLIANCE_META.policyVersion/policyEffectiveDate`; `nuxt.config.ts` `runtimeConfig.public.policyVersion/policyEffectiveDate`; `.env.example` `NUXT_PUBLIC_POLICY_*`; `utils/cookieConsent.ts` `COOKIE_CONSENT_VERSION` | ⚠️ five copies; web `AGENTS.md` names `POLICY_VERSION`/`POLICY_EFFECTIVE_DATE` constants that do not exist (D-10) |
| L-8 | Envelope + op codes | API `operation_codes.py` (single registry, tests assert every code has a message); OpenAPI enum; unmerged web proxy invents `BACKEND_UNAVAILABLE` (not in registry) | ✅ main; ⚠️ branch |
| L-9 | Signed-URL TTL | API 300 s default / 900 max; web privacy "short-lived" | ✅ |
| L-10 | Table/column names | SQL snake_case; API camelCase via `translation.snake_to_camel/camel_to_snake`; Android Room uses SQL names (`observation`, `observation_media`, `observed_at`, …) except `latitude`/`longitude`/`local_path`/`sync_state` | ⚠️ D-7, D-8 |
| L-11 | Time zone for public dates | SQL report `Asia/Manila`; API `_MANILA_TZ` UTC+8 for `observedOn` and date filters | ✅ |
| L-12 | Consent check | SQL `has_current_consent()` (unused by API auth); API `AuthenticatedUser.has_consent_for` + `current_privacy_notice_uuid` RPC | ⚠️ two implementations; equivalent only because `profile_consent_complete_chk` forces all-or-none |

---

## 5. Drift and contradictions register

Severity: **H** blocks or endangers a milestone / privacy promise · **M** causes rework or confusion · **L** cosmetic.

| # | Sev | Drift / contradiction | Evidence | Owner to resolve |
|---|---|---|---|---|
| D-1 | H | Status vocabulary differs between DB and API (`submitted`→`pending`, `under_review`→`claimed`). Business logic uses "Needs Changes", "Claim". Android must render the **API** values; no API route yet returns status, so OpenAPI does not pin it. | `sentinel_api/translation.py` | API + specs |
| D-2 | M | Role `admin` (DB) vs `administrator` (API). | `translation.USER_ROLE_DB_TO_API` | specs |
| D-3 | L | Query params snake_case (`date_from`) while JSON is camelCase. | `public_exploration.parse_observation_filters` | API |
| D-4 | M | Report "total Contributors" counts `profile.role='contributor'` only: excludes Reviewers/Admins who contribute, includes users who never consented. Glossary defines Contributor as a consented user. | `report_observation_counts` | specs |
| D-5 | H | Push rules disagree. `db-design-choices.md` §6: LWW `WHERE note.updated_at < EXCLUDED.updated_at`, actor columns excluded. `v1.0.0.sql` comment: upsert `WHERE created_by = <session>`. API `upsert_batch`: non-atomic ownership pre-check, then plain merge-upsert (no LWW, no field allowlist). | `sentinel_api/database.py` `upsert_batch`; commit `28e1d33` replaced an atomic `update … eq(created_by)` with this | API + specs |
| D-6 | M | `db-design-choices.md` makes `archived_at` the delete signal; business logic deletes via `withdrawn` status and purge. Android has no `archived_at`; local "delete Draft" is a hard delete of a never-synced row (fine) but undefined for synced rows. | `DraftDao.deleteObservation` | specs |
| D-7 | H | No wire format for **writing** a location. Android stores `latitude`, `longitude`, `location_accuracy_m`; server column is `exact_location geography(Point,4326)`. OpenAPI only defines the read shape `{latitude, longitude}`. | `DraftEntities.kt`; `v1.0.0.sql` | API |
| D-8 | M | Media identity: Android `DraftMedia.uuid` + `local_path`; server `observation_media.uuid` + `storage_path` (API-minted `observations/<media uuid>` per schema comment). Whether the server accepts the Android-minted media uuid is undefined. | `DraftEntities.kt`; schema §2.5 | API |
| D-9 | L | Web `/api/health` returns `{status, service, timestamp}` (not the API envelope). Web-only route; acceptable but inconsistent. | `sentinel-web/server/api/health.get.ts` | web |
| D-10 | M | Web `AGENTS.md` rule 4 names `POLICY_VERSION` and `POLICY_EFFECTIVE_DATE` in `app/data/compliance.ts`; actual fields are `COMPLIANCE_META.policyVersion/policyEffectiveDate`, duplicated in `nuxt.config.ts` and `.env.example` (L-7). `SERVER_RECORDED_DATA` lists `public.cookie_consent (future)`, which no migration defines. | `app/data/compliance.ts` | web |
| D-11 | L | Design system mandates system font stacks with no font packages; web ships `@fontsource/newsreader` (self-hosted, so no third-party request, but the doc is stale). Android bundles Inter, Montserrat, Libre Baskerville, Freckle Face with no Android design spec at all. | `nuxt.config.ts` `css`; `sentinel-android/app/src/main/res/font/` | specs |
| D-12 | M | Business logic: "`GET /v1/openapi.json` is the contract", but OpenAPI covers 5 of ~30 needed operations. Clients have no contract for anything authenticated. | `openapi.py` | API |
| D-13 | M | Instruction paths are stale: root `AGENTS.md` says `*-specs/skills/*.md` and `*-specs/git-guidelines.md` (actual `development/skills/`, `deployment/git-guidelines.md`); `development/development-prompt.md` says `*-specs/planning/business-logic.md` (actual `analysis/business-logic-v1.1.md`) and `*-specs/design/` "access rules, API, database" (none exist; only `design/UI/UX/design-system.md`). `handoff.md` says `*-specs/skills/`. | files named | specs |
| D-14 | M | Template placeholder leaked into code on unmerged branches: env vars `CODE_NAME_API_BASE`, `CODE_NAME_WEB_PROXY_KEY`, `CODE_NAME_API_PROXY_KEY`, headers `x-code-name-*-proxy-key`. The web proxy also forwards a client IP. | `origin/feature/sentinel-web-api-proxy`, `origin/feature/sentinel-api-web-proxy` | web + API |
| D-15 | M | Old API branch uses `SUPABASE_MEDIA_BUCKET`; `main` uses `STORAGE_BUCKET`. Merging or copying from it reintroduces a dead variable. | `origin/feature/sentinel-api-backend` | API |
| D-16 | H | **Fixed in working tree (§10.1).** Android `LoginScreen` offers email/password and **Sign up**; spec: public registration is Google-only. All buttons call `onLoggedIn` without authenticating. | `ui/screens/Onboarding.kt` | Android |
| D-17 | H | **Fixed in working tree (§10.1).** Android Profile shows fabricated gamification ("Forest Ranger · Level 3", badges, "16 more verified sightings to reach Eagle Eye"). Contradicts "no per-user trails" intent and MVP scope; it is also fake data presented as the user's. | `ui/screens/ProfileScreens.kt` | Android |
| D-18 | H | **Deferred until the first network feature (§10.2, O-6 resolved).** Android manifest has no `android.permission.INTERNET`; any network milestone fails at first request. | `AndroidManifest.xml` | Android |
| D-19 | L | OpenAPI `OperationCode` enum still advertises codes for unimplemented reviewer/report routes. Implemented Contributor routes now document their operation-specific codes. | `openapi.py` | API |
| D-20 | M | CORS allows an `Idempotency-Key` header that no route reads; observation submission instead uses `clientUuid` as its idempotent identity. | `app.py` `apply_cors`; `openapi.py`; `v1.0.1.sql` | API |
| D-21 | H | The Privacy Notice and compliance inventory describe **browser** storage only. Android stores exact locations and photos on-device (`sentinel.db`, `files/observations/`) and will store auth tokens; none of this is disclosed. Web `AGENTS.md` Policy Maintenance Rule covers `sentinel-android` changes, so Android storage additions must update `compliance.ts` and `/privacy`. | `sentinel-web/app/data/compliance.ts`; `privacy.vue` §4 | web + Android |
| D-22 | M | Android `Route.PrivacyNotice` is a placeholder; spec requires the **server's current** notice, versioned. `privacy_notice.url` is relative (`/privacy`), so Android needs a web base URL to open it. | `PrivacyNoticeScreen.kt`; SQL seed | API + Android |
| D-23 | L | Android commit scope is `sentinel-app/…` while the repo is `sentinel-android`; matches git-guidelines `code-name-app` and is correct. Recorded so nobody "fixes" it. | `git log` | — |
| D-24 | M | `errors.handle_http_error` maps 400/401/403/404/405/413/429/503 only. Contributor lifecycle 409s use explicit exception handlers; future reviewer endpoints still need explicit conflict mapping. | `sentinel_api/errors.py` | API |

---

## 6. Schema issues (v1.0.0.sql)

| # | Sev | Issue | Consequence | Suggested resolution (needs a forward migration `v1.0.1.sql`) |
|---|---|---|---|---|
| S-1 | H | Resolved for the new per-Observation Contributor lifecycle endpoints by `apply_contributor_observation_action` in `v1.0.1.sql`: row locks and ownership checks are in the same transaction as inserts/updates. This is not a batch sync RPC. | The API no longer relies on a read-then-upsert ownership check for these routes. The migration must be applied before deploying this API code. | Keep lifecycle writes in the RPC; design a separate guarded RPC if a batch sync API is later approved. |
| S-2 | H | No LWW guard; `touch_updated_at` keeps any client-supplied `updated_at` (including a future one). | A stale offline push overwrites a newer server edit; a fast phone clock wins every conflict. | LWW `WHERE` in the RPC; clamp `updated_at ≤ now() + skew`. |
| S-3 | **Critical** | Resolved for the new lifecycle routes: the API parser and `apply_contributor_observation_action` allow only Contributor-editable fields; status, claim, archive, and public-location fields cannot be supplied. | Contributor lifecycle writes cannot set reviewer/server-owned columns through this RPC. A future batch API needs the same independent allowlist. | Keep parser and RPC field allowlists synchronized; add focused regression tests. |
| S-4 | H | The new POST/PATCH routes check current Consent before the RPC, and the RPC rechecks `has_current_consent` for submit/update. `ConsentRejectedByDatabaseError` maps to 403 `CONSENT_REQUIRED`. | The previously identified consent-driven retry-as-503 path is closed for these routes; the migration must be applied for the DB-side recheck. | Retain both API and DB checks; test a Privacy Notice renewal in a deployed database. |
| S-5 | M | Unbounded `text` columns (`display_name`, notes, `caption`, claimed names, `reason`). | Large payloads, UI breakage, log bloat. | Define limits in spec; enforce in API validators and Android form. |
| S-6 | M | No coordinate sanity/region rule. Spec says "for Leyte"; schema accepts any point. | Out-of-region or (0,0) records. | Decide: reject, warn, or accept; document. |
| S-7 | M | Contributor upload/create endpoints enforce image MIME types, 10 MB per file, and 1–5 media UUIDs. The broader product specification still lacks one shared limit statement for clients. | Web/API behavior is bounded; Android must follow the published API contract when network sync is implemented. | Record the shared photo-count limits in product behavior before Android sync. |
| S-8 | M | Contributor transitions are enforced in the new RPC (Needs Changes-only edit; withdraw only while submitted/Needs Changes and unclaimed). Reviewer transitions remain unimplemented and the full transition table is still absent. | Contributor endpoints reject invalid lifecycle transitions; reviewer behavior still needs a single source of truth. | Document the full transition table before reviewer endpoints. |
| S-9 | M | `erase_contributor` deletes from `auth.users` inside a `security definer` function. Whether the function owner may do that on hosted Supabase is **unverified**. | Erasure could fail halfway (rows anonymized, account kept). | Test in a staging project; else delete the auth user through the Admin API. |
| S-10 | M | `run_retention_purge` / `erase_contributor` delete DB rows and return storage paths; the API must then delete objects. If the API fails after the RPC, objects become permanent orphans (no reconciliation). | Photos outlive their retention promise. | Reconciliation sweep or two-phase delete. |
| S-11 | L | `ai_analysis.error_message` is readable by the owner via RLS `ai_analysis_select_own` if a client ever reads Supabase directly. | Provider error text exposed. | Keep all reads through API (ADR-0001). |
| S-12 | M | Storage bucket creation and its private setting are not in any migration. | A public bucket would bypass signed URLs and the EXIF gate. | Document bucket setup in `10_DEPLOYMENT`; add a startup check. |
| S-13 | L | Forward migration `v1.0.1.sql` now defines the RPC used by Contributor lifecycle routes, but it has not been applied to a live/staging database. | Deploying the API before migration application will fail lifecycle writes. | Apply and verify `v1.0.1.sql` before deploying the API; retain `db-design-choices.md` §9 rollout order. |

---

## 7. Environment variable inventory

Names only; never values.

| Variable | Repo | Read in | In `.env.example` | Documented in | Used by a route on `main`? |
|---|---|---|---|---|---|
| `CORS_ALLOWED_ORIGINS` | API | `config.py` | ✅ | `CLAUDE.md` | ✅ |
| `SUPABASE_URL` | API | `config.py` | ✅ | ✅ | ✅ |
| `SUPABASE_SERVICE_ROLE_KEY` | API | `config.py` | ✅ | ✅ | ✅ |
| `SUPABASE_KEY` | API | `config.py` (deprecated fallback) | ❌ | `CLAUDE.md` only | ✅ fallback — **undocumented in `.env.example`** |
| `SUPABASE_JWKS_URL` | API | `config.py` | ✅ | ✅ | ✅ (auth) |
| `SUPABASE_JWT_SECRET` | API | `config.py` | ✅ | ✅ | ✅ (auth) |
| `SUPABASE_JWT_AUDIENCE` | API | `config.py` | ✅ | ✅ | ✅ |
| `STORAGE_BUCKET` | API | `config.py` | ✅ | ✅ | ✅ |
| `GEMINI_API_KEY` | API | `config.py` | ✅ | ✅ | ❌ unused |
| `CRON_SECRET` | API | `config.py` | ✅ | ✅ | ❌ unused |
| `PORT` | API | `app.py` (`__main__` only) | ✅ | ✅ | local only |
| `NUXT_PUBLIC_APP_NAME`, `_OPERATOR_NAME`, `_APP_URL`, `_CONTACT_EMAIL`, `_POLICY_VERSION`, `_POLICY_EFFECTIVE_DATE` | web | Nuxt `runtimeConfig.public` | ✅ | `.env.example` only | ✅ — but pages read `COMPLIANCE_META` constants, so overriding these env vars does **not** change the legal pages (L-7) |
| `CODE_NAME_API_BASE`, `CODE_NAME_WEB_PROXY_KEY`, `CODE_NAME_API_PROXY_KEY`, `VERCEL_ENV` | web + API branches | unmerged branches | partial | nowhere on `main` | ❌ (D-14) |
| `SUPABASE_MEDIA_BUCKET` | API old branch | `feature/sentinel-api-backend` | — | — | ❌ dead (D-15) |
| *(none)* | Android | — | — | — | Android has no API base URL, Supabase URL, or publishable key configuration yet; must be added as build config, not hard-coded strings, before A1 |

---

## 8. Risk register (ranked)

| # | Risk | Likelihood | Impact | Mitigation / owner |
|---|---|---|---|---|
| R-1 | Android network sync is implemented against an assumed batch protocol rather than the published per-Observation API | Medium | High | E-5–E-8 now have documented API contracts; Android sync remains out of scope and must map its local/server media identities and per-record retry behavior before implementation (Android) |
| R-2 | Missing push allowlist (S-3) lets a Contributor change `status`/sensitivity | Medium | Critical (privacy, integrity) | API allowlist + RPC; tests (API) |
| R-3 | 42501 consent failure surfaces as 503 → infinite Android retry (S-4) | High once notices change | High | API maps to 403 `CONSENT_REQUIRED`; Android treats 4xx as terminal (API + Android) |
| R-4 | EXIF strip of a 10 MB photo exceeds Vercel `maxDuration: 10` with 5 s storage timeouts | Medium | High (attach fails, photos never readable) | Measure; cap client upload size/dimensions; async strip (API) |
| R-5 | Fabricated UI (D-16, D-17) shipped to testers is mistaken for real behavior | High | Medium | Remove or gate before any build leaves the developer (Android) |
| R-6 | `errors.py` logs `exc_info` with chained PostgREST errors; a constraint violation's `details` can contain row values (e.g. "Failing row contains (…)"), including `exact_location` | Medium (suspected, unverified) | High (privacy) | Log error class + SQLSTATE only (API) |
| R-7 | Privacy Notice silent on Android on-device data (D-21) | High | High (RA 10173 transparency) | Update web compliance pages in the same PR as Android storage changes (web + Android) |
| R-8 | No CI in any repo; test suites run only when someone remembers | High | Medium | Add CI per repo |
| R-9 | Storage orphans after purge/erasure (S-10) | Low | Medium | Reconciliation job (API) |
| R-10 | Client clock skew wins LWW (S-2) | Medium | Medium | Server clamp (API/specs) |
| R-11 | Android coarse-location fixes (km accuracy) stored as `exact_location` | Medium | Medium (bad data, mis-masked records) | Spec an accuracy threshold; show accuracy to user (specs + Android) |
| R-12 | Retention promises published (`/privacy`) but no purge scheduler | High | High (published claim untrue once data exists) | E-12 + cron before first real Contributor data (API) |

---

## 9. Open questions for repository owners

1. Will Android authenticate directly with Supabase Auth (Google ID token → `signInWithIdToken`, needs the project URL and publishable key on device) and then call only `sentinel-api` with the access token? ADR-0001 covers data access but not sign-in. (API owner + specs)
2. Which status vocabulary is canonical for clients: API (`pending`, `claimed`) or DB/business-logic wording? (D-1)
3. One sync endpoint (batch push of Observations + media) or separate create/edit routes shared with Web? (E-6)
4. Does the server accept Android-minted media uuids, and who mints `storage_path`? (D-8)
5. Region rule, accuracy threshold, photo count limits, text length limits (S-5–S-7, R-11).
6. `Idempotency-Key` header: keep or drop? (D-20)
7. Does Android need Explore before MVP? Spec says deferred; flags agree.

---

## 10. Resolution log (agreed changes)

### 10.1 Applied in `sentinel-android` (2026-12-08, working tree, not committed)

| Item | Change | Files | Evidence |
|---|---|---|---|
| D-16 Login | Removed email/password, Log in/Sign up switch, "Forgot password?", "Continue with Google", and "Explore as guest". One **disabled** "Sign in with Google" button plus a notice that sign-in is not available yet. `LoginScreen` no longer has an `onLoggedIn` callback, so it cannot simulate a session. | `ui/screens/Onboarding.kt`, `MainActivity.kt` | `OnboardingScreensTest` (6 tests) |
| D-17 Profile | Removed levels, progress bar, stat tiles, badges, weekly league, placeholder "Your name", and Log out (nothing to log out of). Shows "Not signed in" and the real Room Draft count. Split into stateless `ProfileContent` for testing. | `ui/screens/ProfileScreens.kt`, `MainActivity.kt` | `ProfileContentTest` (5 tests) |
| Welcome name | "Sentinel" → "BioMap Leyte" (`APP_DISPLAY_NAME`); "Sentinel" stays only in internal class/theme names. | `ui/screens/Onboarding.kt` | `OnboardingScreensTest.welcome_showsPublicNameNotCodeName` |
| Entry without an account | **Decision (approved 2026-12-08, O-7):** "Get started" opens My Observations in local-only mode (capture and edit Drafts on the phone; nothing syncs; Profile says "Not signed in"). "I already have an account" opens the disabled sign-in screen. Without this, removing the fake login would make capture unreachable. Revisit when real sign-in lands. | `MainActivity.kt` | Owner tested on SM-A176B 2026-12-08: welcome → disabled sign-in → Get started → capture → Draft saved → Profile shows "Not signed in" and the real Draft count ✅ |
| Test setup | Compose UI tests run on the JVM through Robolectric: `testImplementation(platform(compose-bom))`, `testImplementation(ui-test-junit4)`, `testOptions.unitTests.isIncludeAndroidResources = true`. | `app/build.gradle.kts` | `./gradlew testDebugUnitTest`: **85 passed, 0 failed** (74 existing + 11 new) |

### 10.2 Deferred by decision

| Item | Decision | Consequence to track |
|---|---|---|
| D-18 `INTERNET` permission | Add `android.permission.INTERNET` in the same change as the first feature that actually uses the network (real sign-in or sync), whichever comes first; never ahead of it. | Whichever of A1 (sign-in) or A3 (sync) is built first carries the permission (O-6). |

---

## 11. Open items for later discussion

Not changed in any repository. Each needs its owner's agreement before work starts.

| # | Item | Refs | Owner | Why it matters | Blocks |
|---|---|---|---|---|---|
| O-1 | Sync field allowlist in `SupabaseDatabase.upsert_batch` (plus atomic ownership and LWW) | S-1, S-2, S-3, D-5, R-2 | `sentinel-api` | Without an allowlist a Contributor's push can set `status`, `claimed_by`, `taxon_uuid`, `archived_at`, or unmask a Sensitive Record. | A3 |
| O-2 | Consent failures returned as 503 `DATABASE_UNAVAILABLE` (SQLSTATE 42501 from `trg_observation_consent`) instead of 403 `CONSENT_REQUIRED` | S-4, R-3, 06 #2 | `sentinel-api` | Android would retry forever after a Privacy Notice change instead of asking for renewed consent. | A1, A3 |
| O-3 | Missing authenticated API routes (notice, `me`, consent, profile, uploads, sync, own Observations, edit/withdraw, AI) | E-1 – E-9, D-12, R-1 | `sentinel-api` | Android A1–A4 cannot start without them appearing in `GET /v1/openapi.json`. | A1–A4 |
| O-4 | Privacy Notice and compliance inventory do not cover Android on-device data (Drafts with exact locations, photos, future tokens) | D-21, R-7 | `sentinel-web` (+ Android input) | RA 10173 transparency; web `AGENTS.md` rule requires the update in the same change set as Android storage changes. | A1 (token store), A3 |
| O-5 | Wrong paths in instructions: root `AGENTS.md` (`*-specs/skills/*.md`, `*-specs/git-guidelines.md`) and `development/development-prompt.md` (`*-specs/planning/business-logic.md`, `*-specs/design/` access rules, API, database) | D-13 | workspace / `sentinel-specs` | Agents and new engineers read files that do not exist and miss the real ones. | — |
| O-6 | **Resolved 2026-12-08 (project owner).** Milestone ordering vs `INTERNET`: add `android.permission.INTERNET` in the same change as the first feature that actually uses the network (real sign-in or sync), whichever comes first; never ahead of it. | D-18, §10.2 | — | Keeps the permission tied to real network use, so no build requests it without needing it. | — |
| O-8 | AI retry contract drift (milestone record DR-6): E-9 and acceptance A4-4 expect `POST /v1/me/observations/{uuid}/ai-analysis` returning `AI_ANALYSIS_QUEUED`; `sentinel-api` `main` has a synchronous `POST /v1/me/observations/{uuid}/ai/retry` (`AI_ANALYSIS_COMPLETED` / `AI_ANALYSIS_UNAVAILABLE`), and `AI_ANALYSIS_QUEUED` is not in the operation code registry. E-9 and A4-4 are unchanged until the owner decides. | E-9, A4-4 | AI (#10) owner | Android would test for an op code the API never returns. | A4 |
| O-7 | **Resolved 2026-12-08 (project owner): approved.** "Get started" stays local-only (capture and edit Drafts on the phone, nothing syncs, Profile says "Not signed in") until real sign-in exists. Verified by the owner on the SM-A176B. | §10.1 | — | — | — |

---

## 12. Decision log

| Date | Decision | By | Recorded in |
|---|---|---|---|
| 2026-12-08 | O-7 approved: "Get started" stays local-only until real sign-in exists. Full flow verified on the SM-A176B (welcome, disabled sign-in, Get started → capture → Draft saved → Profile "Not signed in" with the real Draft count). | project owner | §10.1, §11 |
| 2026-12-08 | O-6 resolved: `INTERNET` is added in the same change as the first network feature (real sign-in or sync), whichever comes first. | project owner | §10.2, §11, `android-milestone-acceptance.md` A1-7 / A3-0 |
| 2026-12-08 | `development/development-prompt.md` goes into the `sentinel-specs` commit; its location is set by LT8 Procedure 5 step 3. | project owner | — |
| 2026-12-08 | `development/skills/` rewrite stays out of commits until the team approves it. | project owner | — |
| 2026-12-08 | D-A0-1: Oracle JDK 25 is the team standard for running Gradle (installed per LT8 Procedure 1); the toolchain stays Java 25 with no vendor lock. | project owner | `android-milestone-a0-record.md` §2, §6 |
| 2026-12-08 | D-A0-2: `versionName` → `"1.0.0"`; `versionCode` stays 1. | project owner | `android-milestone-a0-record.md` §1 |
| 2026-12-08 | D-A0-3: declare `lifecycle-runtime-compose`, align Lifecycle to one version, add signing patterns to `.gitignore` (done in the `sentinel-android` working tree). | project owner | `android-milestone-a0-record.md` §2, §6 |
| 2026-12-08 | D-A0-4: acceptance doc (DR-4) and E-3 (DR-5) updated now; DR-6 recorded as O-8 for the AI (#10) owner, AI criteria unchanged. | project owner | §3.1, §11, `android-milestone-acceptance.md` |
| 2026-12-08 | R-A0-2: the My Observations test is added in LT8 Procedure 5 Milestone 3 (Application Development), the next handout milestone. | project owner | `android-milestone-a0-record.md` §6 |
