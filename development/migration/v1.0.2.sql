-- Reviewer workflow operations (issue #11, SR-9).
--
-- One function applies every Reviewer action: claim, unclaim, approve,
-- request changes, reject, and set sensitivity. Each call locks the
-- Observation, checks the transition rules below, and writes the Observation
-- change, its immutable review_event, and its identifier-only Audit Log entry
-- in one transaction. The API validates input first; this function rechecks
-- role, Consent, claim, and status so it never trusts the caller.
--
-- Transitions (database statuses):
--   claim            submitted (unclaimed)          -> under_review, claimed_by = actor
--                    not the author; repeat by the same Reviewer is a no-op
--   unclaim          under_review                   -> submitted, claim cleared
--                    the claimer, or any Administrator
--   approve          under_review, claimed by actor -> approved   (Taxon required)
--   request_changes  under_review, claimed by actor -> needs_changes (reason required)
--   reject           under_review, claimed by actor -> rejected   (reason required)
--   set_sensitivity  any status except rejected/withdrawn, no claim needed;
--                    status unchanged. A Taxon that is sensitive by default
--                    keeps the Observation sensitive.
-- Every decision clears claimed_by; review_event keeps who decided.
begin;

create or replace function public.apply_review_action(
  p_operation text,
  p_actor uuid,
  p_observation_uuid uuid,
  p_payload jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_role public.user_role;
  v_observation public.observation%rowtype;
  v_reason text;
  v_taxon_uuid uuid;
  v_taxon_category public.wildlife_category;
  v_taxon_sensitive boolean := false;
  v_corrections jsonb;
  v_new_status public.observation_status;
  v_review_action public.review_action;
  v_audit_action text;
  v_outcome text;
  v_sensitive boolean;
begin
  if p_actor is null or p_observation_uuid is null
     or p_payload is null or jsonb_typeof(p_payload) <> 'object' then
    raise exception 'Invalid review action'
      using errcode = '22023';
  end if;

  if p_operation is null or p_operation not in (
    'claim', 'unclaim', 'approve', 'request_changes', 'reject', 'set_sensitivity'
  ) then
    raise exception 'Invalid review action'
      using errcode = '22023';
  end if;

  -- Each operation accepts only its own fields.
  if exists (
    select 1
      from jsonb_object_keys(p_payload) as fields(field_name)
     where field_name not in (
       select allowed
         from unnest(case p_operation
           when 'approve' then array['taxon_uuid']
           when 'request_changes' then array['reason', 'taxon_uuid']
           when 'reject' then array['reason']
           when 'set_sensitivity' then array['is_sensitive']
           else array[]::text[]
         end) as allowed_fields(allowed)
     )
  ) then
    raise exception 'Invalid review fields'
      using errcode = '22023';
  end if;

  if p_payload ? 'taxon_uuid' and jsonb_typeof(p_payload -> 'taxon_uuid') <> 'string' then
    raise exception 'Invalid review fields'
      using errcode = '22023';
  end if;
  if p_payload ? 'reason' and jsonb_typeof(p_payload -> 'reason') <> 'string' then
    raise exception 'Invalid review fields'
      using errcode = '22023';
  end if;
  if p_operation = 'set_sensitivity'
     and jsonb_typeof(p_payload -> 'is_sensitive') is distinct from 'boolean' then
    raise exception 'Invalid review fields'
      using errcode = '22023';
  end if;

  select p.role
    into v_role
    from public.profile p
   where p.uuid = p_actor
     and p.archived_at is null;
  if not found or v_role not in ('reviewer', 'admin') then
    return jsonb_build_object('outcome', 'forbidden');
  end if;

  if not public.has_current_consent(p_actor) then
    raise exception 'Consent to the current Privacy Notice is required'
      using errcode = '42501';
  end if;

  select *
    into v_observation
    from public.observation o
   where o.uuid = p_observation_uuid
     and o.archived_at is null
   for update;
  if not found then
    return jsonb_build_object('outcome', 'not_found');
  end if;

  -- Claim -------------------------------------------------------------------
  if p_operation = 'claim' then
    if v_observation.created_by = p_actor then
      return jsonb_build_object('outcome', 'self_claim');
    end if;
    if v_observation.status = 'under_review' then
      if v_observation.claimed_by = p_actor then
        return jsonb_build_object(
          'outcome', 'claimed', 'replayed', true, 'status', 'under_review'
        );
      end if;
      return jsonb_build_object('outcome', 'already_claimed');
    end if;
    if v_observation.status <> 'submitted' then
      return jsonb_build_object('outcome', 'invalid_status');
    end if;

    update public.observation
       set status = 'under_review',
           claimed_by = p_actor
     where uuid = p_observation_uuid;
    insert into public.review_event
      (observation_uuid, action, previous_status, new_status, created_by)
    values
      (p_observation_uuid, 'claim', 'submitted', 'under_review', p_actor);
    insert into public.audit_log (action, entity_type, entity_uuid, created_by)
    values ('observation.claimed', 'observation', p_observation_uuid, p_actor);
    return jsonb_build_object(
      'outcome', 'claimed', 'replayed', false, 'status', 'under_review'
    );
  end if;

  -- Unclaim -----------------------------------------------------------------
  if p_operation = 'unclaim' then
    if v_observation.status <> 'under_review' then
      return jsonb_build_object('outcome', 'invalid_status');
    end if;
    if v_observation.claimed_by is distinct from p_actor and v_role <> 'admin' then
      return jsonb_build_object('outcome', 'claim_required');
    end if;

    update public.observation
       set status = 'submitted',
           claimed_by = null
     where uuid = p_observation_uuid;
    insert into public.review_event
      (observation_uuid, action, previous_status, new_status, created_by)
    values
      (p_observation_uuid, 'unclaim', 'under_review', 'submitted', p_actor);
    insert into public.audit_log (action, entity_type, entity_uuid, created_by)
    values ('observation.unclaimed', 'observation', p_observation_uuid, p_actor);
    return jsonb_build_object('outcome', 'unclaimed', 'status', 'submitted');
  end if;

  -- Sensitivity -------------------------------------------------------------
  if p_operation = 'set_sensitivity' then
    if v_observation.status in ('rejected', 'withdrawn') then
      return jsonb_build_object('outcome', 'invalid_status');
    end if;
    if v_observation.taxon_uuid is not null then
      select t.is_sensitive_default
        into v_taxon_sensitive
        from public.taxon t
       where t.uuid = v_observation.taxon_uuid;
    end if;
    v_sensitive := (p_payload ->> 'is_sensitive')::boolean
                   or coalesce(v_taxon_sensitive, false);

    if v_sensitive = v_observation.is_sensitive then
      return jsonb_build_object(
        'outcome', 'sensitivity_updated',
        'changed', false,
        'isSensitive', v_sensitive,
        'status', v_observation.status
      );
    end if;

    update public.observation
       set is_sensitive = v_sensitive
     where uuid = p_observation_uuid;
    insert into public.review_event
      (observation_uuid, action, previous_status, new_status, created_by)
    values (
      p_observation_uuid,
      case when v_sensitive then 'flag_sensitive' else 'unflag_sensitive' end::public.review_action,
      v_observation.status,
      v_observation.status,
      p_actor
    );
    insert into public.audit_log (action, entity_type, entity_uuid, created_by)
    values (
      case when v_sensitive
        then 'observation.sensitivity_flagged'
        else 'observation.sensitivity_unflagged'
      end,
      'observation',
      p_observation_uuid,
      p_actor
    );
    return jsonb_build_object(
      'outcome', 'sensitivity_updated',
      'changed', true,
      'isSensitive', v_sensitive,
      'status', v_observation.status
    );
  end if;

  -- Decisions: approve, request_changes, reject -----------------------------
  if v_observation.status <> 'under_review' then
    return jsonb_build_object('outcome', 'invalid_status');
  end if;
  if v_observation.claimed_by is distinct from p_actor then
    return jsonb_build_object('outcome', 'claim_required');
  end if;

  if p_operation in ('request_changes', 'reject') then
    v_reason := btrim(p_payload ->> 'reason');
    if v_reason is null or v_reason = '' then
      return jsonb_build_object('outcome', 'reason_required');
    end if;
    if char_length(v_reason) > 1000 or v_reason ~ '[[:cntrl:]]' then
      raise exception 'Invalid review reason'
        using errcode = '22023';
    end if;
  end if;

  v_taxon_uuid := v_observation.taxon_uuid;
  if p_payload ? 'taxon_uuid' then
    v_taxon_uuid := (p_payload ->> 'taxon_uuid')::uuid;
    select t.category
      into v_taxon_category
      from public.taxon t
     where t.uuid = v_taxon_uuid
       and t.archived_at is null;
    if not found then
      return jsonb_build_object('outcome', 'taxon_not_found');
    end if;
    if v_taxon_uuid is distinct from v_observation.taxon_uuid then
      v_corrections := jsonb_build_object(
        'taxon_uuid', jsonb_build_object(
          'from', v_observation.taxon_uuid, 'to', v_taxon_uuid
        )
      );
      if v_taxon_category is distinct from v_observation.wildlife_category then
        v_corrections := v_corrections || jsonb_build_object(
          'wildlife_category', jsonb_build_object(
            'from', v_observation.wildlife_category, 'to', v_taxon_category
          )
        );
      end if;
    end if;
  end if;

  if p_operation = 'approve' and v_taxon_uuid is null then
    return jsonb_build_object('outcome', 'taxon_required');
  end if;

  case p_operation
    when 'approve' then
      v_new_status := 'approved';
      v_review_action := 'approve';
      v_audit_action := 'observation.approved';
      v_outcome := 'approved';
    when 'request_changes' then
      v_new_status := 'needs_changes';
      v_review_action := 'request_changes';
      v_audit_action := 'observation.changes_requested';
      v_outcome := 'changes_requested';
    else
      v_new_status := 'rejected';
      v_review_action := 'reject';
      v_audit_action := 'observation.rejected';
      v_outcome := 'rejected';
  end case;

  update public.observation
     set status = v_new_status,
         claimed_by = null,
         taxon_uuid = v_taxon_uuid,
         wildlife_category = coalesce(v_taxon_category, wildlife_category)
   where uuid = p_observation_uuid;
  insert into public.review_event
    (observation_uuid, action, reason, corrections, previous_status, new_status, created_by)
  values
    (p_observation_uuid, v_review_action, v_reason, v_corrections,
     'under_review', v_new_status, p_actor);
  insert into public.audit_log (action, entity_type, entity_uuid, created_by)
  values (v_audit_action, 'observation', p_observation_uuid, p_actor);
  return jsonb_build_object('outcome', v_outcome, 'status', v_new_status);
end;
$$;

revoke execute on function public.apply_review_action(text, uuid, uuid, jsonb)
  from public, anon, authenticated;
grant execute on function public.apply_review_action(text, uuid, uuid, jsonb)
  to service_role;

commit;

/*
-- ---------------------------------------------------------------------------
-- Manual checks. Run after applying v1.0.0, v1.0.1 and this file, as a role
-- that can write these tables (for example the SQL editor). Everything runs in
-- one transaction that is rolled back, so no data is kept. Each ASSERT raises
-- if a rule is broken; success prints "review checks passed".
-- ---------------------------------------------------------------------------
begin;

do $$
declare
  c_notice      uuid := '0f000000-0000-4000-8000-000000000001';
  c_author      uuid := '0a000000-0000-4000-8000-000000000001';
  c_reviewer    uuid := '0b000000-0000-4000-8000-000000000001';
  c_reviewer2   uuid := '0b000000-0000-4000-8000-000000000002';
  c_admin       uuid := '0c000000-0000-4000-8000-000000000001';
  c_contributor uuid := '0a000000-0000-4000-8000-000000000002';
  c_no_consent  uuid := '0b000000-0000-4000-8000-000000000003';
  c_taxon       uuid := '0d000000-0000-4000-8000-000000000001';
  c_sens_taxon  uuid := '0d000000-0000-4000-8000-000000000002';
  c_old_taxon   uuid := '0d000000-0000-4000-8000-000000000003';
  c_obs         uuid := '0e000000-0000-4000-8000-000000000001';
  c_obs2        uuid := '0e000000-0000-4000-8000-000000000002';
  c_obs3        uuid := '0e000000-0000-4000-8000-000000000003';
  c_reviewer_obs uuid := '0e000000-0000-4000-8000-000000000004';
  r jsonb;
  v_text text;
  v_count integer;
  v_failed boolean;
begin
  -- now() is fixed for the transaction, so this notice becomes the current one.
  insert into public.privacy_notice (uuid, version, url, effective_at)
  values (c_notice, 'review-check', '/privacy', now());

  insert into public.profile (uuid, display_name, role, consent_notice_uuid, consent_given_at, license_accepted_at)
  select u, n, r::public.user_role, c_notice, now(), now()
    from (values
      (c_author, 'Author', 'contributor'),
      (c_contributor, 'Other Contributor', 'contributor'),
      (c_reviewer, 'Reviewer One', 'reviewer'),
      (c_reviewer2, 'Reviewer Two', 'reviewer'),
      (c_admin, 'Admin', 'admin')
    ) as people(u, n, r);
  insert into public.profile (uuid, display_name, role)
  values (c_no_consent, 'Unconsented Reviewer', 'reviewer');

  insert into public.taxon (uuid, common_name, category, taxonomic_rank, is_sensitive_default, archived_at)
  values
    (c_taxon, 'Check Bird', 'bird', 'species', false, null),
    (c_sens_taxon, 'Check Pangolin', 'mammal', 'species', true, null),
    (c_old_taxon, 'Archived Taxon', 'bird', 'species', false, now());

  insert into public.observation (uuid, wildlife_category, observed_at, exact_location, created_by)
  select o, 'other', now(), 'SRID=4326;POINT(124.8 10.7)'::geography, a
    from (values (c_obs, c_author), (c_obs2, c_author), (c_obs3, c_author),
                 (c_reviewer_obs, c_reviewer)) as obs(o, a);

  -- Role and Consent.
  r := public.apply_review_action('claim', c_contributor, c_obs, '{}');
  assert r ->> 'outcome' = 'forbidden', 'contributor must be forbidden';
  v_failed := false;
  begin
    perform public.apply_review_action('claim', c_no_consent, c_obs, '{}');
  exception when sqlstate '42501' then v_failed := true;
  end;
  assert v_failed, 'reviewer without Consent must get 42501';

  -- Unknown operation and fields.
  v_failed := false;
  begin
    perform public.apply_review_action('delete', c_reviewer, c_obs, '{}');
  exception when sqlstate '22023' then v_failed := true;
  end;
  assert v_failed, 'unknown operation must be refused';
  v_failed := false;
  begin
    perform public.apply_review_action('claim', c_reviewer, c_obs, '{"status":"approved"}');
  exception when sqlstate '22023' then v_failed := true;
  end;
  assert v_failed, 'fields on claim must be refused';

  -- Not found and self claim.
  r := public.apply_review_action('claim', c_reviewer, '0e000000-0000-4000-8000-0000000000ff', '{}');
  assert r ->> 'outcome' = 'not_found';
  r := public.apply_review_action('claim', c_reviewer, c_reviewer_obs, '{}');
  assert r ->> 'outcome' = 'self_claim';

  -- Decisions need a claim.
  r := public.apply_review_action('approve', c_reviewer, c_obs, jsonb_build_object('taxon_uuid', c_taxon));
  assert r ->> 'outcome' = 'invalid_status', 'approve before claim';

  -- Claim, repeat, and a second Reviewer.
  r := public.apply_review_action('claim', c_reviewer, c_obs, '{}');
  assert r ->> 'outcome' = 'claimed' and (r ->> 'replayed')::boolean = false;
  r := public.apply_review_action('claim', c_reviewer, c_obs, '{}');
  assert r ->> 'outcome' = 'claimed' and (r ->> 'replayed')::boolean = true;
  r := public.apply_review_action('claim', c_reviewer2, c_obs, '{}');
  assert r ->> 'outcome' = 'already_claimed';
  select count(*) into v_count from public.review_event where observation_uuid = c_obs and action = 'claim';
  assert v_count = 1, 'a repeated claim must not add a review_event';

  -- Only the claimer decides; another Reviewer cannot unclaim; Admin can.
  r := public.apply_review_action('approve', c_reviewer2, c_obs, jsonb_build_object('taxon_uuid', c_taxon));
  assert r ->> 'outcome' = 'claim_required';
  r := public.apply_review_action('unclaim', c_reviewer2, c_obs, '{}');
  assert r ->> 'outcome' = 'claim_required';
  r := public.apply_review_action('unclaim', c_admin, c_obs, '{}');
  assert r ->> 'outcome' = 'unclaimed';
  assert (select status = 'submitted' and claimed_by is null from public.observation where uuid = c_obs);

  -- Approve: Taxon required, archived Taxon refused, then approved.
  r := public.apply_review_action('claim', c_reviewer, c_obs, '{}');
  r := public.apply_review_action('approve', c_reviewer, c_obs, '{}');
  assert r ->> 'outcome' = 'taxon_required';
  r := public.apply_review_action('approve', c_reviewer, c_obs, jsonb_build_object('taxon_uuid', c_old_taxon));
  assert r ->> 'outcome' = 'taxon_not_found';
  r := public.apply_review_action('approve', c_reviewer, c_obs, jsonb_build_object('taxon_uuid', c_taxon));
  assert r ->> 'outcome' = 'approved' and r ->> 'status' = 'approved';
  assert (select status = 'approved' and claimed_by is null and taxon_uuid = c_taxon
                 and wildlife_category = 'bird'
            from public.observation where uuid = c_obs);
  assert (select corrections -> 'taxon_uuid' ->> 'to' = c_taxon::text
            from public.review_event where observation_uuid = c_obs and action = 'approve');
  assert exists (select 1 from public.audit_log
                  where entity_uuid = c_obs and action = 'observation.approved' and created_by = c_reviewer);

  -- Request changes and reject need a reason.
  r := public.apply_review_action('claim', c_reviewer, c_obs2, '{}');
  r := public.apply_review_action('request_changes', c_reviewer, c_obs2, '{"reason":"   "}');
  assert r ->> 'outcome' = 'reason_required';
  v_failed := false;
  begin
    perform public.apply_review_action('request_changes', c_reviewer, c_obs2,
      jsonb_build_object('reason', repeat('x', 1001)));
  exception when sqlstate '22023' then v_failed := true;
  end;
  assert v_failed, 'reason over 1000 characters must be refused';
  r := public.apply_review_action('request_changes', c_reviewer, c_obs2, '{"reason":" Add a clearer photo. "}');
  assert r ->> 'outcome' = 'changes_requested';
  select reason into v_text from public.review_event
   where observation_uuid = c_obs2 and action = 'request_changes';
  assert v_text = 'Add a clearer photo.', 'reason is stored trimmed';
  assert (select status = 'needs_changes' and claimed_by is null from public.observation where uuid = c_obs2);

  r := public.apply_review_action('claim', c_reviewer, c_obs3, '{}');
  r := public.apply_review_action('reject', c_reviewer, c_obs3, '{}');
  assert r ->> 'outcome' = 'reason_required';
  r := public.apply_review_action('reject', c_reviewer, c_obs3, '{"reason":"Not a wildlife photo."}');
  assert r ->> 'outcome' = 'rejected';

  -- Sensitivity: works without a claim, refused on rejected, and a Taxon that
  -- is sensitive by default keeps the Observation sensitive.
  r := public.apply_review_action('set_sensitivity', c_reviewer2, c_obs, '{"is_sensitive":true}');
  assert r ->> 'outcome' = 'sensitivity_updated' and (r ->> 'isSensitive')::boolean
         and (r ->> 'changed')::boolean;
  assert (select location_precision = 'grid_5km' from public.observation where uuid = c_obs);
  r := public.apply_review_action('set_sensitivity', c_reviewer2, c_obs, '{"is_sensitive":true}');
  assert (r ->> 'changed')::boolean = false, 'unchanged sensitivity writes nothing';
  r := public.apply_review_action('set_sensitivity', c_reviewer2, c_obs3, '{"is_sensitive":true}');
  assert r ->> 'outcome' = 'invalid_status', 'rejected Observation';
  v_failed := false;
  begin
    perform public.apply_review_action('set_sensitivity', c_reviewer2, c_obs, '{"is_sensitive":"yes"}');
  exception when sqlstate '22023' then v_failed := true;
  end;
  assert v_failed, 'non-boolean is_sensitive must be refused';

  update public.observation set taxon_uuid = c_sens_taxon where uuid = c_obs2;
  r := public.apply_review_action('set_sensitivity', c_reviewer2, c_obs2, '{"is_sensitive":false}');
  assert (r ->> 'isSensitive')::boolean, 'sensitive-by-default Taxon stays sensitive';

  select count(*) into v_count from public.audit_log
   where entity_uuid in (c_obs, c_obs2, c_obs3)
     and action like 'observation.sensitivity_%';
  assert v_count = 2, 'one audit entry per real sensitivity change';

  raise notice 'review checks passed';
end;
$$;

rollback;
*/
