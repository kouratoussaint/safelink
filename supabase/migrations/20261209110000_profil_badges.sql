-- Profil modifiable et nouveaux badges (maquettes validées le 09/12/2026).
-- Bio et ville : visibles de l'équipe seulement (pas de classement public),
-- écrites par la fonction « compte ».
alter table public.profiles
  add column bio text check (char_length(bio) <= 160),
  add column city text check (char_length(city) <= 60);

create or replace function public.my_rewards()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with mine as (
    select r.* from public.reports r where r.user_id = auth.uid()
  ),
  validated as (select * from mine where status = 'validated'),
  scouts as (
    select v.id from validated v
    where not exists (
      select 1 from public.reports o
      where o.kind = v.kind and o.element = v.element
        and o.created_at < v.created_at
    )
  ),
  confirmed as (
    select c.alert_id from public.alert_confirmations c
    join public.alerts a on a.id = c.alert_id
    where c.user_id = auth.uid() and a.retracted_at is null
  )
  select case when auth.uid() is null then null else jsonb_build_object(
    'validated', (select count(*) from validated),
    'scout', (select count(*) from scouts),
    'confirmations', (select count(*) from confirmed),
    'pending', (select count(*) from mine where status = 'pending'),
    'kinds', (select count(distinct kind) from validated),
    'photos', (select count(*) from validated where kind = 'photo'),
    -- Badges du 09/12/2026 : mois différents avec un signalement publié,
    -- et le plus de « Je l'ai reçu aussi » sur une alerte issue d'un
    -- signalement du compte.
    'months', (select count(distinct date_trunc('month', created_at)) from validated),
    'reach', (
      select coalesce(max(a.confirmations), 0) from public.alerts a
      join validated v on v.id = a.report_id
      where a.retracted_at is null
    ),
    'avatar_path', (select p.avatar_path from public.profiles p where p.user_id = auth.uid()),
    'avatar_updated_at', (select p.updated_at from public.profiles p where p.user_id = auth.uid()),
    'bio', (select p.bio from public.profiles p where p.user_id = auth.uid()),
    'city', (select p.city from public.profiles p where p.user_id = auth.uid())
  ) end;
$$;

create or replace function public.admin_rewards(target uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with mine as (
    select r.* from public.reports r where r.user_id = target
  ),
  validated as (select * from mine where status = 'validated'),
  scouts as (
    select v.id from validated v
    where not exists (
      select 1 from public.reports o
      where o.kind = v.kind and o.element = v.element
        and o.created_at < v.created_at
    )
  ),
  confirmed as (
    select c.alert_id from public.alert_confirmations c
    join public.alerts a on a.id = c.alert_id
    where c.user_id = target and a.retracted_at is null
  )
  select case when not public.is_staff() then null else jsonb_build_object(
    'validated', (select count(*) from validated),
    'scout', (select count(*) from scouts),
    'confirmations', (select count(*) from confirmed),
    'pending', (select count(*) from mine where status = 'pending'),
    'kinds', (select count(distinct kind) from validated),
    'photos', (select count(*) from validated where kind = 'photo'),
    -- Badges du 09/12/2026 : mois différents avec un signalement publié,
    -- et le plus de « Je l'ai reçu aussi » sur une alerte issue d'un
    -- signalement du compte.
    'months', (select count(distinct date_trunc('month', created_at)) from validated),
    'reach', (
      select coalesce(max(a.confirmations), 0) from public.alerts a
      join validated v on v.id = a.report_id
      where a.retracted_at is null
    ),
    'avatar_path', (select p.avatar_path from public.profiles p where p.user_id = target),
    'avatar_updated_at', (select p.updated_at from public.profiles p where p.user_id = target),
    'bio', (select p.bio from public.profiles p where p.user_id = target),
    'city', (select p.city from public.profiles p where p.user_id = target)
  ) end;
$$;

revoke all on function public.my_rewards() from public, anon;
grant execute on function public.my_rewards() to authenticated;
revoke all on function public.admin_rewards(uuid) from public, anon;
grant execute on function public.admin_rewards(uuid) to authenticated;
