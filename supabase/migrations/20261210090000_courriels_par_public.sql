-- Courriels de l'équipe, retour du porteur (10/12/2026) : un réglage pour
-- l'administrateur et un autre pour les modérateurs (chacun ses
-- évènements), au lieu d'un seul choix « moi seulement / toute l'équipe ».
-- La colonne `recipients` n'est plus lue (gardée pour l'ancienne action
-- `courriels_regler`).

alter table public.team_mail_settings
  add column moderator_events text[] not null default '{}';
update public.team_mail_settings
  set moderator_events = case when recipients = 'equipe' then events else '{}' end;

-- Un évènement est rangé s'il est choisi pour l'un ou l'autre.
create or replace function public.courriel_ajouter(p_kind text, p_payload jsonb, p_actor uuid default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_kind <> 'essai' and not exists (
    select 1 from public.team_mail_settings
    where id = 1 and (p_kind = any (events) or p_kind = any (moderator_events))
  ) then
    return;
  end if;
  insert into public.mail_outbox (kind, payload, actor) values (p_kind, p_payload, p_actor);
exception when others then
  null;
end;
$$;

-- Destinataires d'un évènement [p_kind] : les administrateurs s'il est dans
-- leurs évènements, les modérateurs s'il est dans les leurs ; jamais
-- [p_exclure] ; pour un essai, seulement [p_seul].
drop function public.courriels_destinataires(uuid, uuid);
create function public.courriels_destinataires(
  p_exclure uuid default null,
  p_seul uuid default null,
  p_kind text default null
)
returns table (email text)
language sql
stable
security definer
set search_path = ''
as $$
  select u.email::text
  from auth.users u, public.team_mail_settings s
  where s.id = 1
    and u.email is not null
    and u.email_confirmed_at is not null
    and (u.banned_until is null or u.banned_until < now())
    and (p_exclure is null or u.id <> p_exclure)
    and (
      (p_seul is not null and u.id = p_seul)
      or (p_seul is null and (
        ((u.raw_app_meta_data ->> 'role') = 'admin'
          and (p_kind is null or p_kind = any (s.events)))
        or ((u.raw_app_meta_data ->> 'role') = 'moderateur'
          and p_kind is not null and p_kind = any (s.moderator_events))
      ))
    );
$$;
revoke all on function public.courriels_destinataires(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.courriels_destinataires(uuid, uuid, text) to service_role;

-- Console : lecture du réglage.
create or replace function public.admin_mail_settings()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return (
    select jsonb_build_object(
      'events', to_jsonb(s.events),
      'moderator_events', to_jsonb(s.moderator_events),
      'updated_at', s.updated_at,
      'moderators', (
        select count(*) from auth.users u
        where (u.raw_app_meta_data ->> 'role') = 'moderateur'
      ),
      'last_sent', (select max(sent_at) from public.mail_outbox),
      -- Seulement une erreur arrivée après le dernier envoi réussi.
      'last_error', (
        select o.error from public.mail_outbox o
        where o.error is not null and o.sent_at is null
          and o.created_at > coalesce((select max(sent_at) from public.mail_outbox), '-infinity')
        order by o.id desc limit 1
      )
    )
    from public.team_mail_settings s where s.id = 1
  );
end;
$$;

-- Console : enregistrement direct (sans passer par la fonction `admin`),
-- inscrit au journal de l'équipe.
create or replace function public.admin_mail_save(p_events text[], p_moderator_events text[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  known constant text[] := array[
    'signalement', 'signalement_renvoye', 'retour', 'compte_cree',
    'compte_supprime', 'alerte_tres_recue', 'action_moderateur'
  ];
  admin_events text[];
  mod_events text[];
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if not (coalesce(p_events, '{}') <@ known and coalesce(p_moderator_events, '{}') <@ known) then
    raise exception 'unknown event' using errcode = '22023';
  end if;
  select array_agg(e order by i) into admin_events
    from unnest(known) with ordinality k(e, i) where e = any (coalesce(p_events, '{}'));
  select array_agg(e order by i) into mod_events
    from unnest(known) with ordinality k(e, i) where e = any (coalesce(p_moderator_events, '{}'));
  update public.team_mail_settings
    set events = coalesce(admin_events, '{}'),
        moderator_events = coalesce(mod_events, '{}'),
        updated_at = now(),
        updated_by = auth.uid()
    where id = 1;
  insert into public.admin_log (admin_id, admin_email, action, target_type, target_id, detail)
  select auth.uid(), u.email, 'courriels_regler', null, null,
    jsonb_build_object('events', coalesce(admin_events, '{}'), 'moderator_events', coalesce(mod_events, '{}'))
  from auth.users u where u.id = auth.uid();
  return jsonb_build_object(
    'events', to_jsonb(coalesce(admin_events, '{}')),
    'moderator_events', to_jsonb(coalesce(mod_events, '{}'))
  );
end;
$$;
revoke all on function public.admin_mail_save(text[], text[]) from public, anon;
grant execute on function public.admin_mail_save(text[], text[]) to authenticated;
