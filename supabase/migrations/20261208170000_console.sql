-- Console d'administration de SafeLink (ADR 0033) : statistiques des
-- signalements et des comptes (rien sur l'usage de l'appli), notes
-- internes, alertes modifiables, journal des actions des administrateurs.

alter table public.reports
  add column admin_note text check (char_length(admin_note) <= 500);

alter table public.alerts
  add column updated_at timestamptz,
  add column updated_by uuid references auth.users (id) on delete set null,
  add column manual boolean not null default false;

-- Journal : qui a fait quoi, quand. Écrit par les fonctions (clé de
-- service), lu par les administrateurs.
create table public.admin_log (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  admin_id uuid references auth.users (id) on delete set null,
  admin_email text,
  action text not null check (char_length(action) <= 40),
  target_type text check (target_type in ('report', 'alert', 'user')),
  target_id text,
  detail jsonb not null default '{}'
);

create index admin_log_at on public.admin_log (at desc);

alter table public.admin_log enable row level security;
create policy "admin lit le journal" on public.admin_log
  for select to authenticated using (public.is_admin());
revoke all on public.admin_log from anon, authenticated;
grant select on public.admin_log to authenticated;

-- Tableau de bord : un seul appel, sur les [days] derniers jours.
create or replace function public.admin_stats(days integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  since timestamptz;
  result jsonb;
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  days := least(greatest(coalesce(days, 30), 1), 365);
  since := date_trunc('day', now()) - make_interval(days => days - 1);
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
    'accounts', (
      select jsonb_build_object(
        'total', count(*),
        'admins', count(*) filter (where raw_app_meta_data ->> 'role' = 'admin'),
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

-- Signalements pour la console, avec le nombre de fois où le même élément
-- a été signalé.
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
  duplicates bigint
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
    select r.id, r.created_at, r.kind, r.element, r.excerpt, r.level,
      r.signals, r.motive, r.comment, r.app_version, r.status, r.reviewed_at,
      r.admin_note, r.user_id is not null,
      (select count(*) from public.reports d
        where d.kind = r.kind and d.element = r.element)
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

-- Comptes pour la console.
create or replace function public.admin_users(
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
  reports bigint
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
      (select count(*) from public.reports r where r.user_id = u.id)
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
