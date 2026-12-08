-- Console modernisée, statistiques détaillées et rôle « modérateur »
-- (étape 3 du plan validé le 08/12/2026, choix B et F du porteur).
-- Modérateur : examine les signalements et gère les alertes ; seuls les
-- administrateurs gèrent les comptes et lisent le journal.

create or replace function public.is_staff()
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce(
    (auth.jwt() -> 'app_metadata' ->> 'role') in ('admin', 'moderateur'),
    false
  );
$$;

alter policy "admin lit les signalements" on public.reports
  using (public.is_staff());
alter policy "admin lit toutes les alertes" on public.alerts
  using (public.is_staff());
alter policy "captures lues par les administrateurs" on storage.objects
  using (bucket_id = 'signalements' and public.is_staff());

-- Opérateur ou service visé par un signalement, d'après son texte.
create or replace function public.report_operator(
  element text,
  excerpt text,
  comment text
)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when t ~* '(orange|max ?it|\*144)' then 'orange'
    when t ~* '(moov|flooz|\*555)' then 'moov'
    when t ~* 'wave' then 'wave'
    when t ~* 'coris' then 'coris'
    when t ~* '(telecel|sank)' then 'telecel'
    when t ~* 'lonab' then 'lonab'
    when t ~* '(whatsapp|facebook|messenger|instagram)' then 'meta'
    else 'autre'
  end
  from (select coalesce(element, '') || ' ' || coalesce(excerpt, '') || ' '
    || coalesce(comment, '') as t) s;
$$;

create or replace function public.admin_stats(days integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  since timestamptz;
  previous timestamptz;
  result jsonb;
begin
  if not public.is_staff() then
    raise exception 'staff only' using errcode = '42501';
  end if;
  days := least(greatest(coalesce(days, 30), 1), 365);
  since := date_trunc('day', now()) - make_interval(days => days - 1);
  previous := since - make_interval(days => days);
  select jsonb_build_object(
    'days', days,
    'reports', (
      select jsonb_build_object(
        'total', count(*),
        'pending', count(*) filter (where status = 'pending'),
        'validated', count(*) filter (where status = 'validated'),
        'rejected', count(*) filter (where status = 'rejected'),
        'today', count(*) filter (where created_at >= date_trunc('day', now())),
        'period', count(*) filter (where created_at >= since),
        'with_account', count(*) filter (where user_id is not null),
        'oldest_pending', min(created_at) filter (where status = 'pending'),
        'review_hours', round((extract(epoch from avg(reviewed_at - created_at)
          filter (where reviewed_at is not null)) / 3600)::numeric, 1)
      ) from public.reports
    ),
    'by_kind', (
      select coalesce(jsonb_object_agg(kind, n), '{}') from (
        select kind, count(*) as n from public.reports
        where created_at >= since group by kind
      ) k
    ),
    'by_motive', (
      select coalesce(jsonb_object_agg(motive, n), '{}') from (
        select motive, count(*) as n from public.reports
        where created_at >= since group by motive
      ) m
    ),
    'by_level', (
      select coalesce(jsonb_object_agg(level, n), '{}') from (
        select level, count(*) as n from public.reports
        where created_at >= since group by level
      ) l
    ),
    'per_day', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'day', to_char(d.day, 'YYYY-MM-DD'),
        'received', (select count(*) from public.reports r
          where r.created_at >= d.day and r.created_at < d.day + interval '1 day'),
        'validated', (select count(*) from public.reports r
          where r.status = 'validated' and r.reviewed_at >= d.day
            and r.reviewed_at < d.day + interval '1 day'),
        'rejected', (select count(*) from public.reports r
          where r.status = 'rejected' and r.reviewed_at >= d.day
            and r.reviewed_at < d.day + interval '1 day'),
        'accounts', (select count(*) from auth.users u
          where u.created_at >= d.day and u.created_at < d.day + interval '1 day')
      ) order by d.day), '[]')
      from generate_series(since, date_trunc('day', now()), interval '1 day')
        as d(day)
    ),
    'top', (
      select coalesce(jsonb_agg(t order by t.n desc, t.last_at desc), '[]') from (
        select kind, element, count(*) as n, max(created_at) as last_at,
          count(*) filter (where status = 'pending') as pending
        from public.reports where created_at >= since
        group by kind, element
        order by count(*) desc, max(created_at) desc
        limit 10
      ) t
    ),
    'alerts', (
      select jsonb_build_object(
        'total', count(*),
        'active', count(*) filter (where retracted_at is null),
        'retracted', count(*) filter (where retracted_at is not null),
        'notified', count(*) filter (where notified_at is not null),
        'period', count(*) filter (where published_at >= since)
      ) from public.alerts
    ),
    -- Période précédente, de même durée, pour comparer.
    'previous', jsonb_build_object(
      'received', (select count(*) from public.reports
        where created_at >= previous and created_at < since),
      'validated', (select count(*) from public.reports
        where status = 'validated' and reviewed_at >= previous and reviewed_at < since),
      'rejected', (select count(*) from public.reports
        where status = 'rejected' and reviewed_at >= previous and reviewed_at < since),
      'alerts', (select count(*) from public.alerts
        where published_at >= previous and published_at < since),
      'confirmations', (select count(*) from public.alert_confirmations
        where created_at >= previous and created_at < since),
      'accounts', (select count(*) from auth.users
        where created_at >= previous and created_at < since)
    ),
    'current', jsonb_build_object(
      'validated', (select count(*) from public.reports
        where status = 'validated' and reviewed_at >= since),
      'rejected', (select count(*) from public.reports
        where status = 'rejected' and reviewed_at >= since),
      'confirmations', (select count(*) from public.alert_confirmations
        where created_at >= since)
    ),
    -- Opérateur ou service visé, deviné d'après l'élément, l'extrait et le
    -- commentaire.
    'by_operator', (
      select coalesce(jsonb_object_agg(op, n), '{}') from (
        select public.report_operator(r.element, r.excerpt, r.comment) as op,
          count(*) as n
        from public.reports r where r.created_at >= since group by 1
      ) o
    ),
    'by_weekday', (
      select coalesce(jsonb_object_agg(d, n), '{}') from (
        select extract(isodow from created_at at time zone 'UTC')::int as d,
          count(*) as n
        from public.reports where created_at >= since group by 1
      ) w
    ),
    'by_hour', (
      select coalesce(jsonb_object_agg(h, n), '{}') from (
        select extract(hour from created_at at time zone 'UTC')::int as h,
          count(*) as n
        from public.reports where created_at >= since group by 1
      ) h
    ),
    'top_alerts', (
      select coalesce(jsonb_agg(a order by a.people desc), '[]') from (
        select id, kind, title, reports_count + confirmations as people,
          confirmations, published_at
        from public.alerts where retracted_at is null
        order by reports_count + confirmations desc, published_at desc
        limit 5
      ) a
    ),
    -- Examens par membre de l'équipe (administrateurs seulement).
    'by_reviewer', case when public.is_admin() then (
      select coalesce(jsonb_agg(x order by x.n desc), '[]') from (
        select coalesce(u.email::text, '?') as email, count(*) as n,
          count(*) filter (where r.status = 'validated') as validated
        from public.reports r left join auth.users u on u.id = r.reviewed_by
        where r.reviewed_at >= since and r.reviewed_by is not null
        group by 1 order by 2 desc limit 10
      ) x
    ) else '[]'::jsonb end,
    'accounts', (
      select jsonb_build_object(
        'total', count(*),
        'admins', count(*) filter (where raw_app_meta_data ->> 'role' = 'admin'),
        'moderators', count(*) filter (where raw_app_meta_data ->> 'role' = 'moderateur'),
        'google', count(*) filter (where raw_app_meta_data ->> 'provider' = 'google'),
        'confirmed', count(*) filter (where email_confirmed_at is not null),
        'period', count(*) filter (where created_at >= since),
        'week', count(*) filter (where created_at >= now() - interval '7 days'),
        'active', count(*) filter (where last_sign_in_at >= since),
        'blocked', count(*) filter (where banned_until > now())
      ) from auth.users
    )
  ) into result;
  return result;
end;
$$;


revoke all on function public.admin_stats(integer) from public, anon;
grant execute on function public.admin_stats(integer) to authenticated;

create or replace function public.admin_reports(
  status_filter text default null,
  kind_filter text default null,
  search text default null,
  max_rows integer default 50,
  skip integer default 0
)
returns table (
  id uuid,
  created_at timestamptz,
  kind text,
  element text,
  excerpt text,
  level text,
  signals text[],
  motive text,
  comment text,
  app_version text,
  status text,
  reviewed_at timestamptz,
  admin_note text,
  with_account boolean,
  duplicates bigint,
  image_path text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_staff() then
    raise exception 'staff only' using errcode = '42501';
  end if;
  return query
    select r.id, r.created_at, r.kind, r.element, r.excerpt, r.level,
      r.signals, r.motive, r.comment, r.app_version, r.status, r.reviewed_at,
      r.admin_note, r.user_id is not null,
      (select count(*) from public.reports d
        where d.kind = r.kind and d.element = r.element),
      r.image_path
    from public.reports r
    where (status_filter is null or r.status = status_filter)
      and (kind_filter is null or r.kind = kind_filter)
      and (search is null or r.element ilike '%' || search || '%'
        or r.excerpt ilike '%' || search || '%'
        or r.comment ilike '%' || search || '%')
    order by r.created_at desc
    limit least(greatest(max_rows, 1), 200) offset greatest(skip, 0);
end;
$$;


revoke all on function public.admin_reports(text, text, text, integer, integer)
  from public, anon;
grant execute on function public.admin_reports(text, text, text, integer, integer)
  to authenticated;

-- Comptes : rôle (administrateur, modérateur) et signalements validés.
drop function public.admin_users(text, integer, integer);
create function public.admin_users(
  search text default null,
  max_rows integer default 50,
  skip integer default 0
)
returns table (
  id uuid,
  email text,
  name text,
  provider text,
  is_admin boolean,
  confirmed boolean,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  banned_until timestamptz,
  reports bigint,
  role text,
  validated bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return query
    select u.id, u.email::text,
      coalesce(u.raw_user_meta_data ->> 'name',
        u.raw_user_meta_data ->> 'full_name'),
      coalesce(u.raw_app_meta_data ->> 'provider', 'email'),
      coalesce(u.raw_app_meta_data ->> 'role', '') = 'admin',
      u.email_confirmed_at is not null,
      u.created_at, u.last_sign_in_at, u.banned_until,
      (select count(*) from public.reports r where r.user_id = u.id),
      nullif(u.raw_app_meta_data ->> 'role', ''),
      (select count(*) from public.reports r
        where r.user_id = u.id and r.status = 'validated')
    from auth.users u
    where search is null or u.email ilike '%' || search || '%'
      or coalesce(u.raw_user_meta_data ->> 'name', '') ilike '%' || search || '%'
    order by u.created_at desc
    limit least(greatest(max_rows, 1), 200) offset greatest(skip, 0);
end;
$$;

revoke all on function public.admin_users(text, integer, integer)
  from public, anon;
grant execute on function public.admin_users(text, integer, integer)
  to authenticated;
