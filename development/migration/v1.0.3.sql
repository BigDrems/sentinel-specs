-- ============================================================================
-- Sentinel (BioMap Leyte) — Forward migration v1.0.3
-- ============================================================================
-- Seed Privacy Notice v1.1 (effective December 17, 2026, Asia/Manila) to match
-- the MVP compliance disclosure audit in sentinel-web (Issue #13).
--
-- Material changes in v1.1:
--   * Live wildlife Observation submissions, EXIF-stripped private media,
--     Gemini 2.5 Flash AI Analysis, review history, Audit Logs, and daily
--     automated retention purges are now active.
--   * Existing Contributors whose consent_notice_uuid points to v1.0 will
--     receive a Consent Re-prompt before resuming Contributor or Reviewer
--     write actions.
-- ============================================================================

insert into public.privacy_notice (version, url, effective_at)
values ('1.1', '/privacy', '2026-12-17 00:00:00+08')
on conflict (version) do nothing;
