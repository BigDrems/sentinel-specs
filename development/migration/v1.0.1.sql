-- Contributor observation lifecycle operations.
--
-- Keep observation writes, media attachment and their Audit Log entry in one
-- transaction. The API still validates and sanitizes media before calling
-- this function; the database rechecks ownership and lifecycle state.
begin;

create or replace function public.apply_contributor_observation_action(
  p_operation text,
  p_actor uuid,
  p_observation_uuid uuid,
  p_payload jsonb,
  p_media_uuids uuid[]
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_observation public.observation%rowtype;
  v_inserted_uuid uuid;
  v_media_count integer;
  v_taxon_uuid uuid;
  v_taxon_category public.wildlife_category;
  v_taxon_sensitive boolean := false;
  v_sensitive boolean;
  v_audit_action text;
  v_removed_paths jsonb := '[]'::jsonb;
begin
  if p_actor is null or p_observation_uuid is null
     or p_payload is null or jsonb_typeof(p_payload) <> 'object' then
    raise exception 'Invalid contributor observation action'
      using errcode = '22023';
  end if;

  if p_operation not in ('submit', 'update', 'withdraw') then
    raise exception 'Invalid contributor observation action'
      using errcode = '22023';
  end if;

  if p_operation = 'submit' then
    -- Serialize concurrent requests for the same clientUuid before media checks.
    perform pg_advisory_xact_lock(
      hashtextextended(p_observation_uuid::text, 0)
    );
  end if;

  if exists (
    select 1
      from jsonb_object_keys(p_payload) as fields(field_name)
     where field_name not in (
       'taxon_uuid', 'claimed_common_name', 'claimed_scientific_name',
       'wildlife_category', 'observed_at', 'description', 'habitat_notes',
       'behavior_notes', 'latitude', 'longitude', 'location_accuracy_m',
       'is_sensitive'
     )
  ) then
    raise exception 'Invalid contributor observation fields'
      using errcode = '22023';
  end if;

  if p_operation = 'withdraw' and p_payload <> '{}'::jsonb then
    raise exception 'Invalid withdrawal payload'
      using errcode = '22023';
  end if;

  if p_operation in ('submit', 'update')
     and not public.has_current_consent(p_actor) then
    raise exception 'Consent to the current Privacy Notice is required'
      using errcode = '42501';
  end if;

  if p_operation = 'submit' then
    v_audit_action := 'observation.submitted';
    select * into v_observation
      from public.observation
     where uuid = p_observation_uuid
     for update;
    if found then
      if v_observation.created_by is distinct from p_actor then
        return jsonb_build_object('outcome', 'conflict');
      end if;
      return jsonb_build_object('outcome', 'replayed');
    end if;

    if p_media_uuids is null
       or cardinality(p_media_uuids) < 1
       or cardinality(p_media_uuids) > 5 then
      return jsonb_build_object('outcome', 'invalid_media');
    end if;

    perform 1
      from public.observation_media
     where uuid = any(p_media_uuids)
     order by uuid
     for update;
    get diagnostics v_media_count = row_count;
    if v_media_count <> cardinality(p_media_uuids)
       or exists (
         select 1
           from public.observation_media m
          where m.uuid = any(p_media_uuids)
            and (m.created_by is distinct from p_actor
                 or m.observation_uuid is not null
                 or m.archived_at is not null
                 or m.exif_stripped_at is null)
       ) then
      return jsonb_build_object('outcome', 'media_conflict');
    end if;

    v_taxon_uuid := nullif(p_payload ->> 'taxon_uuid', '')::uuid;
    if v_taxon_uuid is not null then
      select t.category, t.is_sensitive_default
        into v_taxon_category, v_taxon_sensitive
        from public.taxon t
       where t.uuid = v_taxon_uuid
         and t.archived_at is null;
      if not found then
        return jsonb_build_object('outcome', 'taxon_not_found');
      end if;
    end if;

    v_sensitive := coalesce((p_payload ->> 'is_sensitive')::boolean, false)
                   or v_taxon_sensitive;
    insert into public.observation (
      uuid, taxon_uuid, claimed_common_name, claimed_scientific_name,
      wildlife_category, observed_at, description, habitat_notes,
      behavior_notes, exact_location, location_accuracy_m, is_sensitive,
      created_by
    )
    values (
      p_observation_uuid, v_taxon_uuid,
      nullif(p_payload ->> 'claimed_common_name', ''),
      nullif(p_payload ->> 'claimed_scientific_name', ''),
      coalesce(v_taxon_category, (p_payload ->> 'wildlife_category')::public.wildlife_category),
      (p_payload ->> 'observed_at')::timestamptz,
      nullif(p_payload ->> 'description', ''),
      nullif(p_payload ->> 'habitat_notes', ''),
      nullif(p_payload ->> 'behavior_notes', ''),
      st_setsrid(
        st_makepoint(
          (p_payload ->> 'longitude')::double precision,
          (p_payload ->> 'latitude')::double precision
        ),
        4326
      )::geography,
      nullif(p_payload ->> 'location_accuracy_m', '')::numeric,
      v_sensitive,
      p_actor
    )
    on conflict (uuid) do nothing
    returning uuid into v_inserted_uuid;

    if v_inserted_uuid is null then
      select * into v_observation
        from public.observation
       where uuid = p_observation_uuid
       for update;
      if v_observation.created_by is distinct from p_actor then
        return jsonb_build_object('outcome', 'conflict');
      end if;
      return jsonb_build_object('outcome', 'replayed');
    end if;

    update public.observation_media
       set observation_uuid = p_observation_uuid,
           attached_at = now()
     where uuid = any(p_media_uuids)
       and created_by = p_actor
       and observation_uuid is null
       and archived_at is null
       and exif_stripped_at is not null;

    insert into public.audit_log (action, entity_type, entity_uuid, created_by)
    values (v_audit_action, 'observation', p_observation_uuid, p_actor);
    return jsonb_build_object('outcome', 'created');
  end if;

  select * into v_observation
    from public.observation
   where uuid = p_observation_uuid
   for update;
  if not found or v_observation.created_by is distinct from p_actor then
    return jsonb_build_object('outcome', 'not_found');
  end if;

  if p_operation = 'withdraw' then
    if v_observation.status not in ('submitted', 'needs_changes')
       or v_observation.claimed_by is not null then
      return jsonb_build_object('outcome', 'invalid_status');
    end if;

    update public.observation
       set status = 'withdrawn'
     where uuid = p_observation_uuid;
    insert into public.audit_log (action, entity_type, entity_uuid, created_by)
    values ('observation.withdrawn', 'observation', p_observation_uuid, p_actor);
    return jsonb_build_object('outcome', 'withdrawn');
  end if;

  if v_observation.status <> 'needs_changes' then
    return jsonb_build_object('outcome', 'invalid_status');
  end if;

  if p_media_uuids is not null then
    if cardinality(p_media_uuids) < 1 or cardinality(p_media_uuids) > 5 then
      return jsonb_build_object('outcome', 'invalid_media');
    end if;

    perform 1
      from public.observation_media
     where uuid = any(p_media_uuids)
     order by uuid
     for update;
    get diagnostics v_media_count = row_count;
    if v_media_count <> cardinality(p_media_uuids)
       or exists (
         select 1
           from public.observation_media m
          where m.uuid = any(p_media_uuids)
             and (m.created_by is distinct from p_actor
                  or (m.observation_uuid is not null
                      and m.observation_uuid <> p_observation_uuid)
                 or m.archived_at is not null
                 or m.exif_stripped_at is null)
       ) then
      return jsonb_build_object('outcome', 'media_conflict');
    end if;
  end if;

  v_taxon_uuid := case
    when p_payload ? 'taxon_uuid' then nullif(p_payload ->> 'taxon_uuid', '')::uuid
    else v_observation.taxon_uuid
  end;
  if v_taxon_uuid is not null then
    select t.category, t.is_sensitive_default
      into v_taxon_category, v_taxon_sensitive
      from public.taxon t
     where t.uuid = v_taxon_uuid
       and t.archived_at is null;
    if not found then
      return jsonb_build_object('outcome', 'taxon_not_found');
    end if;
  end if;

  v_sensitive := case
    when v_taxon_sensitive then true
    when p_payload ? 'is_sensitive'
      then (p_payload ->> 'is_sensitive')::boolean
    else v_observation.is_sensitive
  end;

  if p_media_uuids is not null then
    select coalesce(jsonb_agg(m.storage_path), '[]'::jsonb)
      into v_removed_paths
      from public.observation_media m
     where m.observation_uuid = p_observation_uuid
       and m.created_by = p_actor
       and m.archived_at is null
       and not (m.uuid = any(p_media_uuids));

    update public.observation_media
       set archived_at = now()
     where observation_uuid = p_observation_uuid
       and created_by = p_actor
       and archived_at is null
       and not (uuid = any(p_media_uuids));

    update public.observation_media
       set observation_uuid = p_observation_uuid,
           attached_at = now()
     where uuid = any(p_media_uuids)
       and created_by = p_actor
       and observation_uuid is null
       and archived_at is null
       and exif_stripped_at is not null;
  end if;

  update public.observation
     set taxon_uuid = v_taxon_uuid,
         claimed_common_name = case
           when p_payload ? 'claimed_common_name'
             then nullif(p_payload ->> 'claimed_common_name', '')
           when p_payload ? 'taxon_uuid' and v_taxon_uuid is not null
             then null
           else claimed_common_name
         end,
         claimed_scientific_name = case
           when p_payload ? 'claimed_scientific_name'
             then nullif(p_payload ->> 'claimed_scientific_name', '')
           when p_payload ? 'taxon_uuid' and v_taxon_uuid is not null
             then null
           else claimed_scientific_name
         end,
         wildlife_category = coalesce(
           v_taxon_category,
           case when p_payload ? 'wildlife_category'
             then (p_payload ->> 'wildlife_category')::public.wildlife_category
             else wildlife_category
           end
         ),
         observed_at = case when p_payload ? 'observed_at'
           then (p_payload ->> 'observed_at')::timestamptz else observed_at end,
         description = case when p_payload ? 'description'
           then nullif(p_payload ->> 'description', '') else description end,
         habitat_notes = case when p_payload ? 'habitat_notes'
           then nullif(p_payload ->> 'habitat_notes', '') else habitat_notes end,
         behavior_notes = case when p_payload ? 'behavior_notes'
           then nullif(p_payload ->> 'behavior_notes', '') else behavior_notes end,
         exact_location = case
           when p_payload ? 'latitude' and p_payload ? 'longitude'
             then st_setsrid(
               st_makepoint(
                 (p_payload ->> 'longitude')::double precision,
                 (p_payload ->> 'latitude')::double precision
               ),
               4326
             )::geography
           else exact_location
         end,
         location_accuracy_m = case when p_payload ? 'location_accuracy_m'
           then nullif(p_payload ->> 'location_accuracy_m', '')::numeric
           else location_accuracy_m end,
         is_sensitive = v_sensitive,
         status = 'submitted',
         claimed_by = null
   where uuid = p_observation_uuid;

  insert into public.audit_log (action, entity_type, entity_uuid, created_by)
  values ('observation.updated', 'observation', p_observation_uuid, p_actor);
  return jsonb_build_object(
    'outcome', 'updated',
    'removedStoragePaths', v_removed_paths
  );
end;
$$;

revoke execute on function public.apply_contributor_observation_action(
  text, uuid, uuid, jsonb, uuid[]
) from public, anon, authenticated;
grant execute on function public.apply_contributor_observation_action(
  text, uuid, uuid, jsonb, uuid[]
) to service_role;

commit;
