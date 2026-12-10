-- Console, lots B « Piloter » et C « Équipe et sécurité » (maquettes
-- « Console — 10/12 » validées par le porteur le 10/12/2026).
--  * Vie d'une alerte : « Je l'ai reçu aussi » des 7 derniers jours et
--    historique des actions de l'équipe.
--  * Notifications de l'équipe sur le téléphone, choisies par chaque
--    membre (à côté des e-mails).
--  * Arnaques du moment programmées (`publish_at`) ; les annonces ont déjà
--    leur date de début (`starts_at`).

-- Vie d'une alerte (équipe).
create or replace function public.admin_alert_life(p_alert uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  result jsonb;
begin
  if not public.is_staff() then
    raise exception 'staff only' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'per_day', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'day', d.day,
        'count', (select count(*) from public.alert_confirmations c
          where c.alert_id = p_alert and c.created_at::date = d.day)
      ) order by d.day), '[]'::jsonb)
      from (
        select generate_series(current_date - 6, current_date, interval '1 day')::date as day
      ) d
    ),
    'total', (select count(*) from public.alert_confirmations c
      where c.alert_id = p_alert),
    'last', (select max(c.created_at) from public.alert_confirmations c
      where c.alert_id = p_alert),
    'history', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'at', l.at, 'action', l.action, 'admin_email', l.admin_email,
        'detail', l.detail
      ) order by l.at desc), '[]'::jsonb)
      from (
        select * from public.admin_log l
        where l.target_id = p_alert::text
          or l.detail ->> 'alert' = p_alert::text
          or l.detail ->> 'id' = p_alert::text
        order by l.at desc
        limit 20
      ) l
    )
  ) into result;
  return result;
end;
$$;

revoke all on function public.admin_alert_life(uuid) from public, anon;
grant execute on function public.admin_alert_life(uuid) to authenticated;

-- Notifications de l'équipe sur le téléphone : un réglage par membre.
create table if not exists public.team_push_settings (
  user_id uuid primary key references auth.users (id) on delete cascade,
  events text[] not null,
  updated_at timestamptz not null default now()
);

alter table public.team_push_settings enable row level security;
revoke all on public.team_push_settings from anon, authenticated;

comment on table public.team_push_settings is
  'Évènements notifiés sur le téléphone de chaque membre de l''équipe (console › Notifications).';

-- Évènements par défaut : ce qui demande une action de l'équipe.
create or replace function public.team_push_default()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['signalement', 'signalement_renvoye', 'retour']::text[];
$$;

-- Réglage du membre connecté.
create or replace function public.my_team_push()
returns text[]
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_staff() then
    raise exception 'staff only' using errcode = '42501';
  end if;
  return coalesce(
    (select s.events from public.team_push_settings s where s.user_id = auth.uid()),
    public.team_push_default()
  );
end;
$$;

revoke all on function public.my_team_push() from public, anon;
grant execute on function public.my_team_push() to authenticated;

create or replace function public.my_team_push_save(p_events text[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_staff() then
    raise exception 'staff only' using errcode = '42501';
  end if;
  if p_events is null or not p_events <@ array[
    'signalement', 'signalement_renvoye', 'retour', 'compte_cree',
    'compte_supprime', 'alerte_tres_recue', 'action_moderateur'
  ]::text[] then
    raise exception 'events' using errcode = '22023';
  end if;
  insert into public.team_push_settings (user_id, events, updated_at)
  values (auth.uid(), p_events, now())
  on conflict (user_id) do update
    set events = excluded.events, updated_at = excluded.updated_at;
end;
$$;

revoke all on function public.my_team_push_save(text[]) from public, anon;
grant execute on function public.my_team_push_save(text[]) to authenticated;

-- Membres de l'équipe à prévenir pour [p_kind] (fonction « courriels »).
-- « Compte supprimé », « nouveau compte » et les actions des modérateurs
-- ne concernent que les administrateurs ; la personne qui a fait l'action
-- n'est pas prévenue.
create or replace function public.equipe_push_destinataires(
  p_kind text,
  p_exclure uuid default null
)
returns table (user_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select u.id
  from auth.users u
  left join public.team_push_settings s on s.user_id = u.id
  where coalesce(u.raw_app_meta_data ->> 'role', '') in ('admin', 'moderateur')
    and (u.banned_until is null or u.banned_until < now())
    and (p_exclure is null or u.id <> p_exclure)
    and p_kind = any (coalesce(s.events, public.team_push_default()))
    and (
      u.raw_app_meta_data ->> 'role' = 'admin'
      or p_kind in ('signalement', 'signalement_renvoye', 'retour', 'alerte_tres_recue')
    );
$$;

revoke all on function public.equipe_push_destinataires(text, uuid)
  from public, anon, authenticated;
grant execute on function public.equipe_push_destinataires(text, uuid)
  to service_role;

-- Arnaques du moment programmées : visibles à partir de `publish_at`.
alter table public.scam_alerts
  add column if not exists publish_at timestamptz;

comment on column public.scam_alerts.publish_at is
  'Publication programmée : invisible pour les utilisateurs avant cette date.';

drop policy if exists "arnaques publiées" on public.scam_alerts;
create policy "arnaques publiées" on public.scam_alerts
  for select to anon
  using (published and (publish_at is null or publish_at <= now()));

drop policy if exists "arnaques lues" on public.scam_alerts;
create policy "arnaques lues" on public.scam_alerts
  for select to authenticated
  using (
    (published and (publish_at is null or publish_at <= now()))
    or (select public.is_staff())
  );
