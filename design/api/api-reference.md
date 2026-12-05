# Sentinel API Reference

This reference describes the Flask API implemented under `/api`. The API uses
the shared response envelope below. Requests and responses use JSON unless
otherwise noted.

## Access and response format

Protected routes require `Authorization: Bearer <Supabase access token>`.
Roles are `contributor`, `reviewer`, and `admin`; the server resolves the
account, role, and current Privacy Notice consent from Supabase for each
request. A client-supplied role or account identifier is never authoritative.

Browser requests must go through the web application's same-origin API proxy.
Direct cross-origin requests are restricted by the web-proxy guard and the
configured CORS origin allow-list. Native clients use the API with a bearer
token.

Successful response:

```json
{
  "data": {},
  "feedback": {
    "opCode": "PUBLIC_DATA_READY",
    "message": "Public information is ready."
  }
}
```

Errors use the same shape with `data: null`. Common HTTP/error-code pairs:

| HTTP | `opCode` values |
| --- | --- |
| 400 | `BAD_REQUEST` |
| 401 | `AUTH_REQUIRED` |
| 403 | `FORBIDDEN`, `CONSENT_REQUIRED`, `WEB_PROXY_FORBIDDEN`, `CORS_ORIGIN_DENIED` |
| 404 | `NOT_FOUND` |
| 409 | `CONFLICT` |
| 413 | `PAYLOAD_TOO_LARGE` |
| 429 | `RATE_LIMITED` |
| 500 | `INTERNAL_ERROR` |
| 503 | `AUTH_NOT_CONFIGURED`, `AUTH_UNAVAILABLE`, `DATABASE_UNAVAILABLE`, `SERVICE_UNAVAILABLE` |

All list routes that accept `limit` and `offset` default to `limit=50`,
`offset=0`; `limit` must be 1–100 and `offset` non-negative. Sync and report
routes document their specialized limits below.

## Public exploration

| Method and path | Access | Success |
| --- | --- | --- |
| `GET /api/health` | Public health probe; database queried with the server key | `200 HEALTH_OK` |
| `GET /api/privacy-notice` | Public | `200 PUBLIC_DATA_READY` |
| `GET /api/taxa` | Public | `200 TAXA_READY` |
| `GET /api/observations` | Public; approved, non-archived records only | `200 OBSERVATION_LISTED` |
| `GET /api/observations/<observation_uuid>` | Public; approved, non-archived record only | `200 OBSERVATION_LISTED` |
| `GET /api/observations/<observation_uuid>/media` | Public for approved records; owner or review staff for other records | `200 PUBLIC_DATA_READY` |

`GET /api/observations` accepts optional `category`, `from`, and `to` query
parameters. Category is one of `bird`, `mammal`, `reptile`, `amphibian`,
`insect`, or `other`; dates are ISO-8601 dates and the range is inclusive.
Public observation rows contain a date-only `observed_at`, coarse
`public_location`, and display-name attribution or `Anonymous Contributor`.
They do not contain exact coordinates, account identifiers, or AI output.
Taxa and public observations are paged with `limit` and `offset`.

The media-list response contains short-lived signed URLs (five minutes) and
only media whose server-side EXIF stripping has completed.

## Profile and consent

| Method and path | Access | Request | Success |
| --- | --- | --- | --- |
| `GET /api/profile` | Signed-in user; own profile | — | `200 PUBLIC_DATA_READY` |
| `PATCH /api/profile` | Signed-in user with current consent; own profile | JSON with `display_name` and/or `public_attribution_enabled` | `200 PROFILE_UPDATED` |
| `POST /api/onboarding/consent` | Signed-in user; consent need not already be current | See below | `200 CONSENT_RECORDED` |

Profile updates allow only a non-empty `display_name` (up to 80 characters)
and a boolean `public_attribution_enabled`.

Consent requires exactly:

```json
{
  "notice_uuid": "uuid",
  "display_name": "Field Contributor",
  "public_attribution_enabled": false,
  "accept_license": true
}
```

The submitted notice must be the latest effective Privacy Notice. The API
records the notice and license acceptance server-side. An outdated notice
returns `409 CONFLICT`.

## Observations

| Method and path | Access | Request | Success |
| --- | --- | --- | --- |
| `POST /api/observations` | Signed-in user with current consent | Observation JSON | `201 OBSERVATION_CREATED` (or `200` for an idempotent repeat) |
| `GET /api/observations/mine` | Signed-in user; own records | `limit`, `offset` | `200 OBSERVATION_LISTED` |
| `GET /api/my-observations/<observation_uuid>` | Signed-in user; own record | — | `200 OBSERVATION_LISTED` |
| `PATCH /api/observations/<observation_uuid>` | Signed-in owner with current consent; before review claim | Editable Observation fields | `200 OBSERVATION_UPDATED` |
| `POST /api/observations/<observation_uuid>/withdraw` | Signed-in owner with current consent; before review claim | No body | `200 OBSERVATION_WITHDRAWN` |
| `POST /api/observations/<observation_uuid>/ai/retry` | Signed-in user with current consent; contributors may retry only their own analysis | No body | `200 AI_ANALYSIS_READY`, `202 AI_RETRY_QUEUED`, or `503 AI_ANALYSIS_FAILED` |

Observation submission requires `wildlife_category`, `observed_at`, and
`exact_location`. The exact location is a GeoJSON Point:

```json
{
  "wildlife_category": "bird",
  "observed_at": "2026-06-05T10:20:30+08:00",
  "exact_location": {
    "type": "Point",
    "coordinates": [124.8, 11.2]
  },
  "description": "Optional field notes",
  "claimed_common_name": "Optional name",
  "claimed_scientific_name": "Optional name",
  "habitat_notes": "Optional notes",
  "behavior_notes": "Optional notes",
  "location_accuracy_m": 10,
  "is_sensitive": false
}
```

An optional client UUID may be supplied for idempotent submission. The API
does not accept server-managed review fields such as status, claim, or
reviewer-confirmed `taxon_uuid`. Updates are limited to editable fields and
are rejected after the record is claimed or leaves the editable statuses.
Withdrawal is idempotent for an already withdrawn record.

AI suggestions are decision support only, labeled “not verified,” and never
appear in public observation responses. AI provider failure does not block
observation submission.

## Media uploads

| Method and path | Access | Request | Success |
| --- | --- | --- | --- |
| `POST /api/media/upload-url` | Signed-in user with current consent | `uuid`, `file_type`, `file_size`, optional `caption` | `201 MEDIA_UPLOAD_READY` |
| `POST /api/media/<media_uuid>/complete` | Upload owner with current consent | No body; server downloads and sanitizes the uploaded image | `200 MEDIA_ATTACHED` |
| `POST /api/media/<media_uuid>/attach` | Upload owner with current consent; own Observation | `{"observation_uuid":"uuid"}` | `200 MEDIA_ATTACHED` |

Allowed types are JPEG, PNG, and WebP; maximum upload size is 10 MB. The upload
URL response includes a private storage path, signed URL, token, and expiry.
The client uploads to that URL, then calls `complete` before attaching media.
Repeated completion and attachment to the same Observation are idempotent.

## Review

Reviewer and administrator routes never expose contributor account identifiers;
review context uses display names and may include the private AI analysis.

| Method and path | Access | Request | Success |
| --- | --- | --- | --- |
| `GET /api/review/queue` | Reviewer or admin; excludes own records | `limit`, `offset` | `200 REVIEW_QUEUE_READY` |
| `GET /api/review/observations/<observation_uuid>` | Reviewer or admin; not own record | — | `200 REVIEW_QUEUE_READY` |
| `POST /api/observations/<observation_uuid>/claim` | Reviewer or admin | `Idempotency-Key: <UUID>` | `200 REVIEW_CLAIMED` |
| `POST /api/observations/<observation_uuid>/unclaim` | Reviewer may release own claim; admin may release any claim | `Idempotency-Key: <UUID>` | `200 REVIEW_UNCLAIMED` |
| `POST /api/observations/<observation_uuid>/decision` | Reviewer or admin; requires an active claim | See below; `Idempotency-Key` required | `200 REVIEW_DECIDED` |
| `POST /api/observations/<observation_uuid>/sensitivity` | Reviewer or admin | `{"is_sensitive":true}`; `Idempotency-Key` required | `200 SENSITIVITY_UPDATED` |

Decision payload:

```json
{
  "action": "approve",
  "taxon_uuid": "uuid",
  "corrections": {}
}
```

`action` is `approve`, `request_changes`, or `reject`. `taxon_uuid` is required
for approval. `reason` is required for `request_changes` and `reject`;
`corrections` is optional and must be an object. Claim, unclaim, decision, and
sensitivity mutations require a UUID `Idempotency-Key`.

## Reports and retention

| Method and path | Access | Request | Success |
| --- | --- | --- | --- |
| `GET /api/reports?from=YYYY-MM-DD&to=YYYY-MM-DD` | Admin | Required inclusive date range, at most 366 days | `200 REPORTS_READY` |
| `GET /api/reports/csv?from=YYYY-MM-DD&to=YYYY-MM-DD` | Admin | Same as report | `200 REPORTS_READY` |
| `GET /api/internal/retention/purge` | Scheduled caller with `Authorization: Bearer <CRON_SECRET>` | No body | `200 RETENTION_COMPLETED` |

Reports include counts by status, category, and month plus total contributors.
Breakdown counts below five are returned as `<5`. The CSV route returns a
JSON envelope whose `data` contains `filename`, `content_type`, and CSV
`content`. Retention processes a bounded batch of at most 100 records; storage
objects returned by the database purge are deleted through Supabase Storage.

## Synchronization

Sync routes require a bearer token. Reads are scoped server-side; clients
cannot supply an account scope. Tables available for pull/count are
`privacy_notice`, `profile`, `taxon`, `observation`, `observation_media`,
`ai_analysis`, and `review_event`. `audit_log` is not exposed to sync.

| Method and path | Access | Query/body | Success |
| --- | --- | --- | --- |
| `GET /api/sync/<table>` | Signed-in role allowed by the table registry | `limit` (default 50, max 100), `offset` (default 0), optional timezone-aware ISO-8601 `since` | `200 SYNC_PULL_READY` |
| `GET /api/sync/<table>/count` | Same table read access | Optional `since` | `200 SYNC_COUNT_READY` |
| `POST /api/sync/<table>` | Signed-in role allowed to write the table; current consent required | `{"rows":[...]}`, at most 100 rows | `200 SYNC_PUSH_READY` |
| `GET /api/sync/full` | Admin only | `limit` (default 20, max 100), `offset`, optional `since` | `200 FULL_SYNC_COMPLETED` |

Pull response data contains `rows`, `has_more`, and `next_offset` (null when
there is no next page). `since` filters the table's change timestamp
inclusively. Results are ordered by change timestamp and UUID; clients should
deduplicate by UUID because inclusive timestamp pages can overlap.

Push rows are identified by `uuid`. The server validates every column against
the table registry, enforces ownership and parent relationships, and treats
`updated_at` as last-write-wins. Older or equal writes return the stored row
with a stale/unchanged status. Repeated UUIDs with identical row data in one
batch are collapsed; conflicting duplicates are rejected. Rows whose declared
parent UUID does not exist are skipped and returned in `orphans` with
`uuid`, `parent`, and `parent_uuid`; retry them after syncing the parent.
Profile, Observation, and media writes are the only generic sync pushes
enabled. Media records must first be registered through the upload endpoint.

Table scopes:

| Table | Read scope | Push scope |
| --- | --- | --- |
| `privacy_notice` | All signed-in roles | None |
| `profile` | Own profile only | Own profile only |
| `taxon` | All signed-in roles | None |
| `observation` | Contributor: own and approved records; reviewer/admin: all | Owner only |
| `observation_media` | Contributor: own uploads and media for own/approved records; reviewer/admin: all | Owner only |
| `ai_analysis` | Contributor: own Observations; reviewer/admin: all | None |
| `review_event` | Reviewer/admin only | None |

Sync also removes internal columns from returned rows. For contributors,
another person's Observation has exact location and account/claim metadata
removed and its observation time reduced to a date. Public exploration remains
available without authentication but is a separate API from authenticated
sync.

## Operation-code registry

Success codes used by the routes above are `AI_ANALYSIS_FAILED`,
`AI_ANALYSIS_READY`, `AI_RETRY_QUEUED`, `CONSENT_RECORDED`,
`FULL_SYNC_COMPLETED`, `HEALTH_OK`, `MEDIA_ATTACHED`, `MEDIA_UPLOAD_READY`,
`OBSERVATION_CREATED`, `OBSERVATION_LISTED`, `OBSERVATION_UPDATED`,
`OBSERVATION_WITHDRAWN`, `PROFILE_UPDATED`, `PUBLIC_DATA_READY`,
`REPORTS_READY`, `RETENTION_COMPLETED`, `REVIEW_CLAIMED`, `REVIEW_DECIDED`,
`REVIEW_QUEUE_READY`, `REVIEW_UNCLAIMED`, `SENSITIVITY_UPDATED`,
`SYNC_COUNT_READY`, `SYNC_PULL_READY`, `SYNC_PUSH_READY`, and `TAXA_READY`.
The registry also defines `AUTH_NOT_CONFIGURED`, `AUTH_REQUIRED`,
`AUTH_UNAVAILABLE`, `BAD_REQUEST`, `CONFLICT`, `CORS_ORIGIN_DENIED`,
`CORS_PREFLIGHT_OK`, `DATABASE_UNAVAILABLE`, `FORBIDDEN`,
`INTERNAL_ERROR`, `METHOD_NOT_ALLOWED`, `NOT_FOUND`, `PAYLOAD_TOO_LARGE`,
`RATE_LIMITED`, `SERVICE_UNAVAILABLE`, and `WEB_PROXY_FORBIDDEN` for
non-success outcomes.

## Known contract gaps

- The planning document names `GET /v1/openapi.json` as the contract, but that
  route is not implemented. This reference documents the implemented `/api`
  routes instead.
- Business logic allows a Contributor to provide an optional Taxon at
  submission, while the schema/registry treats `taxon_uuid` as a
  reviewer-confirmed field. Submission currently supports claimed names, not
  contributor-selected Taxa.
- The new backend API, migration, and reference are based on the available
  v1.1 business logic and v1.0.0 schema; the requested updated planning and
  design/access/API/database specs and forward migrations were not present in
  the specs branch when this implementation was prepared.
