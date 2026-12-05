-- Sentinel API support functions.
-- Apply after v1.0.0.sql and before deploying the matching API.
begin;

create or replace function public.get_request_context(p_account uuid)
returns jsonb
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select to_jsonb(p) || jsonb_build_object(
    'consent_current',
    public.has_current_consent(p_account)
  )
  from public.profile p
  where p.uuid = p_account
    and p.archived_at is null;
$$;

create or replace function public.sync_pull_rows(
  p_table text,
  p_account uuid,
  p_role text,
  p_since timestamptz,
  p_limit integer,
  p_offset integer
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_scope text;
  v_change_column text;
  v_rows jsonb;
  v_has_more boolean;
begin
  if p_limit < 1 or p_limit > 100 or p_offset < 0 then
    raise exception 'invalid sync page';
  end if;

  case p_table
    when 'privacy_notice' then
      v_scope := 'true';
      v_change_column := 'created_at';
    when 'profile' then
      v_scope := 't.uuid = $3';
      v_change_column := 'updated_at';
    when 'taxon' then
      v_scope := 'true';
      v_change_column := 'updated_at';
    when 'observation' then
      v_scope := case
        when p_role in ('reviewer', 'admin') then 'true'
        else '(t.created_by = $3 OR t.status = ''approved'')'
      end;
      v_change_column := 'updated_at';
    when 'observation_media' then
      v_scope := case
        when p_role in ('reviewer', 'admin') then 'true'
        else '(t.created_by = $3 OR EXISTS (
          SELECT 1 FROM public.observation o
          WHERE o.uuid = t.observation_uuid
            AND (o.status = ''approved'' OR o.created_by = $3)
        ))'
      end;
      v_change_column := 'updated_at';
    when 'ai_analysis' then
      v_scope := case
        when p_role in ('reviewer', 'admin') then 'true'
        else 'EXISTS (
          SELECT 1 FROM public.observation o
          WHERE o.uuid = t.observation_uuid
            AND o.created_by = $3
        )'
      end;
      v_change_column := 'updated_at';
    when 'review_event' then
      v_scope := 'true';
      v_change_column := 'created_at';
    else
      raise exception 'table is not available for sync';
  end case;

  execute format(
    'SELECT coalesce(jsonb_agg(to_jsonb(page_row) ' ||
    'ORDER BY page_row.%I, page_row.uuid), ''[]''::jsonb) ' ||
    'FROM (SELECT * FROM public.%I t WHERE (%s) ' ||
    'AND ($4 IS NULL OR t.%I >= $4) ' ||
    'ORDER BY t.%I, t.uuid LIMIT $1 OFFSET $2) page_row',
    v_change_column,
    p_table,
    v_scope,
    v_change_column,
    v_change_column
  )
  into v_rows
  using p_limit + 1, p_offset, p_account, p_since;

  v_has_more := jsonb_array_length(v_rows) > p_limit;
  if v_has_more then
    select coalesce(jsonb_agg(value order by ordinal), '[]'::jsonb)
      into v_rows
      from jsonb_array_elements(v_rows) with ordinality as rows(value, ordinal)
     where ordinal <= p_limit;
  end if;

  return jsonb_build_object('rows', v_rows, 'has_more', v_has_more);
end;
$$;

create or replace function public.sync_count_rows(
  p_table text,
  p_account uuid,
  p_role text,
  p_since timestamptz
)
returns bigint
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_scope text;
  v_change_column text;
  v_count bigint;
begin
  case p_table
    when 'privacy_notice' then
      v_scope := 'true';
      v_change_column := 'created_at';
    when 'profile' then
      v_scope := 't.uuid = $1';
      v_change_column := 'updated_at';
    when 'taxon' then
      v_scope := 'true';
      v_change_column := 'updated_at';
    when 'observation' then
      v_scope := case
        when p_role in ('reviewer', 'admin') then 'true'
        else '(t.created_by = $1 OR t.status = ''approved'')'
      end;
      v_change_column := 'updated_at';
    when 'observation_media' then
      v_scope := case
        when p_role in ('reviewer', 'admin') then 'true'
        else '(t.created_by = $1 OR EXISTS (
          SELECT 1 FROM public.observation o
          WHERE o.uuid = t.observation_uuid
            AND (o.status = ''approved'' OR o.created_by = $1)
        ))'
      end;
      v_change_column := 'updated_at';
    when 'ai_analysis' then
      v_scope := case
        when p_role in ('reviewer', 'admin') then 'true'
        else 'EXISTS (
          SELECT 1 FROM public.observation o
          WHERE o.uuid = t.observation_uuid
            AND o.created_by = $1
        )'
      end;
      v_change_column := 'updated_at';
    when 'review_event' then
      v_scope := 'true';
      v_change_column := 'created_at';
    else
      raise exception 'table is not available for sync';
  end case;

  execute format(
    'SELECT count(*) FROM public.%I t WHERE (%s) ' ||
    'AND ($2 IS NULL OR t.%I >= $2)',
    p_table,
    v_scope,
    v_change_column
  )
  into v_count
  using p_account, p_since;
  return v_count;
end;
$$;

create or replace function public.sync_push_batch(
  p_table text,
  p_account uuid,
  p_rows jsonb,
  p_allowed_columns text[],
  p_parent_tables jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_row jsonb;
  v_key text;
  v_parent_table text;
  v_parent_uuid uuid;
  v_uuid uuid;
  v_existing jsonb;
  v_result jsonb;
  v_rows jsonb := '[]'::jsonb;
  v_orphans jsonb := '[]'::jsonb;
  v_insert_columns text[];
  v_update_columns text[];
  v_column_list text;
  v_value_list text;
  v_set_list text;
  v_sql text;
  v_updated_at timestamptz;
  v_existing_updated_at timestamptz;
  v_inserted boolean;
begin
  if p_table not in ('profile', 'observation', 'observation_media')
     or jsonb_typeof(p_rows) <> 'array'
     or jsonb_array_length(p_rows) > 100 then
    return jsonb_build_object('error', 'invalid_batch');
  end if;

  -- Validate the entire batch before making any writes.
  for v_row in select value from jsonb_array_elements(p_rows)
  loop
    if jsonb_typeof(v_row) <> 'object'
       or not (v_row ? 'uuid')
       or not (v_row ? 'updated_at') then
      return jsonb_build_object('error', 'invalid_batch');
    end if;
    begin
      v_uuid := (v_row ->> 'uuid')::uuid;
      v_updated_at := (v_row ->> 'updated_at')::timestamptz;
    exception when others then
      return jsonb_build_object('error', 'invalid_batch');
    end;
    if p_table = 'profile' and v_uuid <> p_account then
      return jsonb_build_object('error', 'forbidden');
    end if;
    for v_key in select key from jsonb_object_keys(v_row) as keys(key)
    loop
      if v_key in ('id', 'created_by')
         or (v_key <> 'uuid' and not (v_key = any(p_allowed_columns))) then
        return jsonb_build_object('error', 'invalid_column');
      end if;
    end loop;
    execute format(
      'SELECT to_jsonb(t) FROM public.%I t WHERE t.uuid = $1',
      p_table
    )
    into v_existing
    using v_uuid;
    if v_existing is not null
       and coalesce(v_existing ->> 'created_by', v_existing ->> 'uuid')
           <> p_account::text then
      return jsonb_build_object('error', 'forbidden');
    end if;
  end loop;

  <<sync_row_loop>>
  for v_row in select value from jsonb_array_elements(p_rows)
  loop
    v_uuid := (v_row ->> 'uuid')::uuid;
    v_updated_at := (v_row ->> 'updated_at')::timestamptz;

    for v_key, v_parent_table in
      select key, value from jsonb_each_text(p_parent_tables)
    loop
      if v_row ? v_key and nullif(v_row ->> v_key, '') is not null then
        begin
          v_parent_uuid := (v_row ->> v_key)::uuid;
        exception when others then
          return jsonb_build_object('error', 'invalid_batch');
        end;
        if v_parent_table !~ '^[a-z][a-z0-9_]*$' then
          return jsonb_build_object('error', 'invalid_batch');
        end if;
        execute format(
          'SELECT EXISTS (SELECT 1 FROM public.%I WHERE uuid = $1)',
          v_parent_table
        )
        into v_inserted
        using v_parent_uuid;
        if not v_inserted then
          v_orphans := v_orphans || jsonb_build_array(
            jsonb_build_object(
              'uuid', v_uuid,
              'parent', v_key,
              'parent_uuid', v_parent_uuid
            )
          );
          continue sync_row_loop;
        end if;
      end if;
    end loop;

    execute format(
      'SELECT to_jsonb(t) FROM public.%I t WHERE t.uuid = $1 FOR UPDATE',
      p_table
    )
    into v_existing
    using v_uuid;

    if v_existing is not null
       and coalesce(v_existing ->> 'created_by', v_existing ->> 'uuid')
           <> p_account::text then
      raise exception 'sync ownership changed during write'
        using errcode = '42501';
    end if;

    if p_table = 'observation_media'
       and v_existing is not null
       and v_row ? 'observation_uuid'
       and nullif(v_existing ->> 'observation_uuid', '') is not null
       and v_existing ->> 'observation_uuid' <> v_row ->> 'observation_uuid' then
      return jsonb_build_object('error', 'conflict');
    end if;

    if p_table = 'observation_media' and v_existing is null then
      return jsonb_build_object('error', 'invalid_batch');
    end if;

    if p_table = 'observation_media'
       and v_existing is not null
       and nullif(v_existing ->> 'observation_uuid', '') is null
       and nullif(v_row ->> 'observation_uuid', '') is not null then
      v_row := v_row || jsonb_build_object('attached_at', now());
    end if;

    if v_existing is not null then
      v_existing_updated_at := nullif(v_existing ->> 'updated_at', '')::timestamptz;
      if v_updated_at < v_existing_updated_at
         or (v_updated_at = v_existing_updated_at
             and not (
               nullif(v_row ->> 'archived_at', '') is not null
               and nullif(v_existing ->> 'archived_at', '') is null
             )) then
        v_rows := v_rows || jsonb_build_array(
          jsonb_build_object('uuid', v_uuid, 'status', 'stale', 'row', v_existing)
        );
        continue;
      end if;
    end if;

    v_insert_columns := array['uuid', 'created_by'];
    v_update_columns := array[]::text[];
    for v_key in select key from jsonb_object_keys(v_row) as keys(key)
    loop
      if v_key not in ('uuid', 'created_by', 'created_at') then
        v_insert_columns := array_append(v_insert_columns, v_key);
        v_update_columns := array_append(v_update_columns, v_key);
      elsif v_key = 'created_at' and v_existing is null then
        v_insert_columns := array_append(v_insert_columns, v_key);
      end if;
    end loop;

    select string_agg(format('%I', column_name), ',')
      into v_column_list
      from unnest(v_insert_columns) as columns(column_name);
    select string_agg(
      case
        when column_name = 'created_by' then '$2'
        else format(
          '(jsonb_populate_record(null::public.%I, $1)).%I',
          p_table,
          column_name
        )
      end,
      ','
    )
      into v_value_list
      from unnest(v_insert_columns) as columns(column_name);

    if v_existing is null then
      v_sql := format(
        'INSERT INTO public.%I AS target (%s) VALUES (%s) ' ||
        'ON CONFLICT (uuid) DO NOTHING RETURNING to_jsonb(target)',
        p_table,
        v_column_list,
        v_value_list
      );
      execute v_sql into v_result using v_row, p_account;
      v_inserted := v_result is not null;
      if not v_inserted then
        execute format(
          'SELECT to_jsonb(t) FROM public.%I t WHERE t.uuid = $1 FOR UPDATE',
          p_table
        )
        into v_existing
        using v_uuid;
        if coalesce(v_existing ->> 'created_by', v_existing ->> 'uuid')
           <> p_account::text then
          raise exception 'sync ownership changed during insert'
            using errcode = '42501';
        end if;
        v_existing_updated_at := nullif(v_existing ->> 'updated_at', '')::timestamptz;
        if v_updated_at <= v_existing_updated_at then
          v_rows := v_rows || jsonb_build_array(
            jsonb_build_object('uuid', v_uuid, 'status', 'stale', 'row', v_existing)
          );
          continue;
        end if;
      else
        v_rows := v_rows || jsonb_build_array(
          jsonb_build_object('uuid', v_uuid, 'status', 'inserted', 'row', v_result)
        );
        continue;
      end if;
    end if;

    if v_existing is not null and cardinality(v_update_columns) > 0 then
      select string_agg(
        format('%1$I = (jsonb_populate_record(null::public.%2$I, $1)).%1$I',
               column_name, p_table),
        ','
      )
        into v_set_list
        from unnest(v_update_columns) as columns(column_name);
      execute format(
        'UPDATE public.%I AS target SET %s WHERE target.uuid = $2 ' ||
        'RETURNING to_jsonb(target)',
        p_table,
        v_set_list
      )
      into v_result
      using v_row, v_uuid;
      v_rows := v_rows || jsonb_build_array(
        jsonb_build_object('uuid', v_uuid, 'status', 'updated', 'row', v_result)
      );
    else
      v_rows := v_rows || jsonb_build_array(
        jsonb_build_object('uuid', v_uuid, 'status', 'unchanged', 'row', v_existing)
      );
    end if;
  end loop;

  return jsonb_build_object('rows', v_rows, 'orphans', v_orphans);
end;
$$;

create or replace function public.record_consent(
  p_account uuid,
  p_notice uuid,
  p_display_name text,
  p_attribution_enabled boolean
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_profile public.profile%rowtype;
begin
  if public.current_privacy_notice_uuid() is distinct from p_notice then
    return jsonb_build_object('error', 'stale_notice');
  end if;

  update public.profile
     set display_name = p_display_name,
         public_attribution_enabled = p_attribution_enabled,
         consent_notice_uuid = p_notice,
         consent_given_at = now(),
         license_accepted_at = now(),
         updated_at = now()
   where uuid = p_account
     and archived_at is null
     and consent_notice_uuid is distinct from p_notice
  returning * into v_profile;

  if not found then
    select * into v_profile
      from public.profile
     where uuid = p_account
       and archived_at is null
       and consent_notice_uuid = p_notice
       and license_accepted_at is not null;
  end if;
  if not found then
    return jsonb_build_object('error', 'not_found');
  end if;
  return to_jsonb(v_profile);
end;
$$;

create or replace function public.register_media_upload(
  p_uuid uuid,
  p_account uuid,
  p_file_type text,
  p_file_size integer,
  p_caption text
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_media public.observation_media%rowtype;
  v_type public.media_file_type;
begin
  if p_file_size < 1 or p_file_size > 10485760 then
    return jsonb_build_object('error', 'conflict');
  end if;
  begin
    v_type := p_file_type::public.media_file_type;
  exception when others then
    return jsonb_build_object('error', 'conflict');
  end;
  select * into v_media
    from public.observation_media
   where uuid = p_uuid
   for update;
  if found then
    if v_media.created_by <> p_account then
      return jsonb_build_object('error', 'forbidden');
    end if;
    if v_media.file_type <> v_type
       or v_media.file_size <> p_file_size
       or v_media.observation_uuid is not null
       or v_media.exif_stripped_at is not null then
      return jsonb_build_object('error', 'conflict');
    end if;
    return jsonb_build_object(
      'row', to_jsonb(v_media),
      'ready', false
    );
  end if;

  insert into public.observation_media (
    uuid, storage_path, file_type, file_size, caption,
    created_by, created_at, updated_at
  )
  values (
    p_uuid, 'observations/' || p_uuid::text, v_type, p_file_size,
    p_caption, p_account, now(), now()
  )
  returning * into v_media;
  return jsonb_build_object('row', to_jsonb(v_media), 'ready', false);
end;
$$;

create or replace function public.transition_observation(
  p_observation uuid,
  p_actor uuid,
  p_role text,
  p_action text,
  p_reason text,
  p_taxon uuid,
  p_corrections jsonb,
  p_idempotency_key uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_observation public.observation%rowtype;
  v_event public.review_event%rowtype;
  v_previous public.observation_status;
  v_next public.observation_status;
begin
  if p_role not in ('reviewer', 'admin') then
    return jsonb_build_object('error', 'forbidden');
  end if;

  select * into v_event
    from public.review_event
   where uuid = p_idempotency_key;
  if found then
    if v_event.observation_uuid <> p_observation or v_event.action::text <> p_action then
      return jsonb_build_object('error', 'conflict');
    end if;
    select * into v_observation
      from public.observation
     where uuid = p_observation;
    return jsonb_build_object('row', to_jsonb(v_observation));
  end if;

  select * into v_observation
    from public.observation
   where uuid = p_observation
     and archived_at is null
   for update;
  if not found then
    return jsonb_build_object('error', 'not_found');
  end if;
  if v_observation.created_by = p_actor then
    return jsonb_build_object('error', 'forbidden');
  end if;

  v_previous := v_observation.status;
  case p_action
    when 'claim' then
      if v_observation.status <> 'submitted' or v_observation.claimed_by is not null then
        return jsonb_build_object('error', 'conflict');
      end if;
      v_next := 'under_review';
      update public.observation
         set status = v_next, claimed_by = p_actor, updated_at = now()
       where uuid = p_observation
      returning * into v_observation;
    when 'unclaim' then
      if v_observation.status <> 'under_review'
         or (p_role <> 'admin' and v_observation.claimed_by <> p_actor) then
        return jsonb_build_object('error', 'conflict');
      end if;
      v_next := 'submitted';
      update public.observation
         set status = v_next, claimed_by = null, updated_at = now()
       where uuid = p_observation
      returning * into v_observation;
    when 'approve' then
      if v_observation.status <> 'under_review'
         or v_observation.claimed_by <> p_actor
         or p_taxon is null
         or not exists (select 1 from public.taxon where uuid = p_taxon and archived_at is null) then
        return jsonb_build_object('error', 'conflict');
      end if;
      v_next := 'approved';
      update public.observation
         set status = v_next, taxon_uuid = p_taxon, claimed_by = null, updated_at = now()
       where uuid = p_observation
      returning * into v_observation;
    when 'request_changes' then
      if v_observation.status <> 'under_review'
         or v_observation.claimed_by <> p_actor
         or nullif(trim(p_reason), '') is null then
        return jsonb_build_object('error', 'conflict');
      end if;
      v_next := 'needs_changes';
      update public.observation
         set status = v_next, claimed_by = null, updated_at = now()
       where uuid = p_observation
      returning * into v_observation;
    when 'reject' then
      if v_observation.status <> 'under_review'
         or v_observation.claimed_by <> p_actor
         or nullif(trim(p_reason), '') is null then
        return jsonb_build_object('error', 'conflict');
      end if;
      v_next := 'rejected';
      update public.observation
         set status = v_next, claimed_by = null, updated_at = now()
       where uuid = p_observation
      returning * into v_observation;
    else
      return jsonb_build_object('error', 'conflict');
  end case;

  insert into public.review_event (
    uuid, observation_uuid, action, reason, corrections,
    previous_status, new_status, created_by
  )
  values (
    p_idempotency_key, p_observation, p_action::public.review_action,
    nullif(trim(p_reason), ''), p_corrections,
    v_previous, v_next, p_actor
  );
  insert into public.audit_log (action, entity_type, entity_uuid, created_by)
  values (p_action, 'observation', p_observation, p_actor);
  return jsonb_build_object('row', to_jsonb(v_observation));
end;
$$;

create or replace function public.set_observation_sensitivity(
  p_observation uuid,
  p_actor uuid,
  p_sensitive boolean,
  p_idempotency_key uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_observation public.observation%rowtype;
  v_event public.review_event%rowtype;
  v_action public.review_action;
begin
  select * into v_event
    from public.review_event
   where uuid = p_idempotency_key;
  if found then
    if v_event.observation_uuid <> p_observation then
      return jsonb_build_object('error', 'conflict');
    end if;
    select * into v_observation from public.observation where uuid = p_observation;
    return jsonb_build_object('row', to_jsonb(v_observation));
  end if;
  select * into v_observation
    from public.observation
   where uuid = p_observation
     and archived_at is null
   for update;
  if not found then
    return jsonb_build_object('error', 'not_found');
  end if;
  if v_observation.is_sensitive = p_sensitive then
    return jsonb_build_object('row', to_jsonb(v_observation));
  end if;
  v_action := case when p_sensitive then 'flag_sensitive' else 'unflag_sensitive' end;
  update public.observation
     set is_sensitive = p_sensitive, updated_at = now()
   where uuid = p_observation
  returning * into v_observation;
  insert into public.review_event (
    uuid, observation_uuid, action, previous_status, new_status, created_by
  )
  values (
    p_idempotency_key, p_observation, v_action,
    v_observation.status, v_observation.status, p_actor
  );
  insert into public.audit_log (action, entity_type, entity_uuid, created_by)
  values (v_action::text, 'observation', p_observation, p_actor);
  return jsonb_build_object('row', to_jsonb(v_observation));
end;
$$;

create or replace function public.queue_ai_analysis(
  p_observation uuid,
  p_account uuid,
  p_role text
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_observation public.observation%rowtype;
  v_analysis public.ai_analysis%rowtype;
  v_should_run boolean := false;
begin
  select * into v_observation
    from public.observation
   where uuid = p_observation
     and archived_at is null;
  if not found then
    return jsonb_build_object('error', 'not_found');
  end if;
  if p_role = 'contributor'
     and v_observation.created_by is distinct from p_account then
    return jsonb_build_object('error', 'forbidden');
  end if;
  if p_role not in ('contributor', 'reviewer', 'admin') then
    return jsonb_build_object('error', 'forbidden');
  end if;

  select * into v_analysis
    from public.ai_analysis
   where observation_uuid = p_observation
     and analysis_type = 'species_suggestion'
   for update;
  if not found then
    insert into public.ai_analysis (
      observation_uuid, status, started_at
    )
    values (p_observation, 'processing', now())
    returning * into v_analysis;
    v_should_run := true;
  elsif v_analysis.status = 'failed' then
    update public.ai_analysis
       set status = 'processing', started_at = now(),
           structured_result = null, error_message = null, updated_at = now()
     where uuid = v_analysis.uuid
    returning * into v_analysis;
    v_should_run := true;
  end if;
  return jsonb_build_object(
    'uuid', v_analysis.uuid,
    'status', v_analysis.status,
    'analysis', to_jsonb(v_analysis),
    'should_run', v_should_run
  );
end;
$$;

create or replace function public.complete_ai_analysis(
  p_analysis uuid,
  p_result jsonb,
  p_error text
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_analysis public.ai_analysis%rowtype;
begin
  update public.ai_analysis
     set status = case when p_result is null then 'failed'::public.ai_status
                       else 'completed'::public.ai_status end,
         structured_result = p_result,
         error_message = p_error,
         updated_at = now()
   where uuid = p_analysis
  returning * into v_analysis;
  if not found then
    return jsonb_build_object('error', 'not_found');
  end if;
  return to_jsonb(v_analysis);
end;
$$;

create or replace function public.run_retention_purge_batch(p_limit integer default 100)
returns table (storage_path text)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if p_limit < 1 or p_limit > 100 then
    raise exception 'invalid purge limit';
  end if;
  perform set_config('app.retention_purge', 'on', true);
  return query
  with doomed as materialized (
    select o.uuid
      from public.observation o
     where o.status in ('rejected', 'withdrawn')
       and o.status_changed_at < now() - interval '90 days'
     order by o.status_changed_at
     limit p_limit
     for update skip locked
  ),
  del_events as (
    delete from public.review_event e
     using doomed d where e.observation_uuid = d.uuid
    returning 1
  ),
  del_ai as (
    delete from public.ai_analysis a
     using doomed d where a.observation_uuid = d.uuid
    returning 1
  ),
  media_to_delete as (
     select m.id
       from public.observation_media m
      where m.observation_uuid in (select d.uuid from doomed d)
         or (m.observation_uuid is null
             and m.created_at < now() - interval '24 hours')
      order by m.created_at
      limit p_limit
      for update skip locked
  ),
  del_media as (
    delete from public.observation_media m
      where m.id in (select mtd.id from media_to_delete mtd)
    returning m.storage_path
  ),
  del_audit as (
    delete from public.audit_log a
     where a.id in (
       select id from public.audit_log
        where created_at < now() - interval '1 year'
        order by created_at
        limit p_limit
        for update skip locked
     )
    returning 1
  )
  select m.storage_path from del_media m;
  delete from public.observation o
   where o.uuid in (
     select candidate.uuid
       from public.observation candidate
      where candidate.status in ('rejected', 'withdrawn')
        and candidate.status_changed_at < now() - interval '90 days'
        and not exists (
          select 1
            from public.observation_media m
           where m.observation_uuid = candidate.uuid
        )
      order by candidate.status_changed_at
      limit p_limit
      for update skip locked
   );
  perform set_config('app.retention_purge', 'off', true);
end;
$$;

revoke all on function public.get_request_context(uuid) from public, anon, authenticated;
revoke all on function public.sync_pull_rows(text, uuid, text, timestamptz, integer, integer)
  from public, anon, authenticated;
revoke all on function public.sync_count_rows(text, uuid, text, timestamptz)
  from public, anon, authenticated;
revoke all on function public.sync_push_batch(text, uuid, jsonb, text[], jsonb)
  from public, anon, authenticated;
revoke all on function public.record_consent(uuid, uuid, text, boolean)
  from public, anon, authenticated;
revoke all on function public.register_media_upload(uuid, uuid, text, integer, text)
  from public, anon, authenticated;
revoke all on function public.transition_observation(uuid, uuid, text, text, text, uuid, jsonb, uuid)
  from public, anon, authenticated;
revoke all on function public.set_observation_sensitivity(uuid, uuid, boolean, uuid)
  from public, anon, authenticated;
revoke all on function public.queue_ai_analysis(uuid, uuid, text)
  from public, anon, authenticated;
revoke all on function public.complete_ai_analysis(uuid, jsonb, text)
  from public, anon, authenticated;
revoke all on function public.run_retention_purge_batch(integer)
  from public, anon, authenticated;

grant execute on function public.get_request_context(uuid) to service_role;
grant execute on function public.sync_pull_rows(text, uuid, text, timestamptz, integer, integer)
  to service_role;
grant execute on function public.sync_count_rows(text, uuid, text, timestamptz)
  to service_role;
grant execute on function public.sync_push_batch(text, uuid, jsonb, text[], jsonb)
  to service_role;
grant execute on function public.record_consent(uuid, uuid, text, boolean)
  to service_role;
grant execute on function public.register_media_upload(uuid, uuid, text, integer, text)
  to service_role;
grant execute on function public.transition_observation(uuid, uuid, text, text, text, uuid, jsonb, uuid)
  to service_role;
grant execute on function public.set_observation_sensitivity(uuid, uuid, boolean, uuid)
  to service_role;
grant execute on function public.queue_ai_analysis(uuid, uuid, text)
  to service_role;
grant execute on function public.complete_ai_analysis(uuid, jsonb, text)
  to service_role;
grant execute on function public.run_retention_purge_batch(integer)
  to service_role;

commit;
