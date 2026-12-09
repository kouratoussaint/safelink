-- DA « Lumière — Console », lot 4 (ADR 0040) : photos de profil et points
-- d'un compte dans la console. Les photos restent dans le dossier privé
-- `avatars`, lisibles par leur propriétaire et l'équipe (règle de la 4b) :
-- la console les lit avec la session de l'équipe, sans adresse publique.

-- Points, niveau et badges d'un compte donné, pour sa fiche (équipe).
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
    'avatar_path', (select p.avatar_path from public.profiles p where p.user_id = target),
    'avatar_updated_at', (select p.updated_at from public.profiles p where p.user_id = target)
  ) end;
$$;
revoke all on function public.admin_rewards(uuid) from public, anon;
grant execute on function public.admin_rewards(uuid) to authenticated;
