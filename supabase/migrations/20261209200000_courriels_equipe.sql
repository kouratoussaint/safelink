-- Courriels de l'équipe (choix du porteur, 09/12/2026) : un e-mail
-- instantané quand il se passe quelque chose côté serveur. Les évènements
-- sont rangés dans `mail_outbox` par des déclencheurs ; chaque ajout appelle
-- la fonction `courriels` (pg_net, sans attendre), qui envoie par Brevo.
-- Rien ici ne doit jamais faire échouer l'action d'origine : chaque
-- déclencheur avale ses erreurs.

create extension if not exists pg_net with schema extensions;

-- Réglage (une seule ligne), modifiable par l'administrateur depuis la
-- console : destinataires et évènements.
create table public.team_mail_settings (
  id integer primary key default 1 check (id = 1),
  recipients text not null default 'admin' check (recipients in ('admin', 'equipe')),
  events text[] not null default array[
    'signalement', 'signalement_renvoye', 'retour', 'compte_cree',
    'compte_supprime', 'alerte_tres_recue', 'action_moderateur'
  ],
  updated_at timestamptz not null default now(),
  updated_by uuid
);
insert into public.team_mail_settings (id) values (1);

-- File d'envoi.
create table public.mail_outbox (
  id bigserial primary key,
  created_at timestamptz not null default now(),
  kind text not null,
  payload jsonb not null default '{}'::jsonb,
  -- Membre de l'équipe à l'origine (il ne reçoit pas l'e-mail de sa propre
  -- action) ; pour un essai, le seul destinataire.
  actor uuid,
  sent_at timestamptz,
  attempts integer not null default 0,
  claimed_at timestamptz,
  error text
);
create index mail_outbox_unsent on public.mail_outbox (created_at) where sent_at is null;

alter table public.team_mail_settings enable row level security;
alter table public.mail_outbox enable row level security;
revoke all on public.team_mail_settings from anon, authenticated;
revoke all on public.mail_outbox from anon, authenticated;

-- Jeton partagé entre la base et la fonction `courriels`, gardé dans le
-- coffre de Supabase : il ne quitte jamais la base.
do $$
begin
  if not exists (select 1 from vault.secrets where name = 'courriels_jeton') then
    perform vault.create_secret(
      encode(extensions.gen_random_bytes(32), 'hex'),
      'courriels_jeton',
      'Appel de la fonction courriels par la base'
    );
  end if;
end $$;

create or replace function public.courriels_jeton_ok(p_jeton text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from vault.decrypted_secrets
    where name = 'courriels_jeton' and decrypted_secret = p_jeton
  );
$$;
revoke all on function public.courriels_jeton_ok(text) from public, anon, authenticated;
grant execute on function public.courriels_jeton_ok(text) to service_role;

-- Adresses à qui écrire : les administrateurs, ou toute l'équipe ; jamais
-- [p_exclure] (auteur de l'action). Pour un essai : la personne qui l'a
-- demandé.
create or replace function public.courriels_destinataires(p_exclure uuid default null, p_seul uuid default null)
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
        (u.raw_app_meta_data ->> 'role') = 'admin'
        or (s.recipients = 'equipe' and (u.raw_app_meta_data ->> 'role') = 'moderateur')
      ))
    );
$$;
revoke all on function public.courriels_destinataires(uuid, uuid) from public, anon, authenticated;
grant execute on function public.courriels_destinataires(uuid, uuid) to service_role;

-- La fonction `courriels` prend les e-mails à envoyer (au plus 20) : deux
-- appels en même temps ne prennent jamais le même.
create or replace function public.courriels_prendre()
returns setof public.mail_outbox
language sql
security definer
set search_path = ''
as $$
  update public.mail_outbox o
  set claimed_at = now(), attempts = o.attempts + 1
  where o.id in (
    select id from public.mail_outbox
    where sent_at is null and attempts < 3
      and (claimed_at is null or claimed_at < now() - interval '2 minutes')
    order by id
    limit 20
    for update skip locked
  )
  returning o.*;
$$;
revoke all on function public.courriels_prendre() from public, anon, authenticated;
grant execute on function public.courriels_prendre() to service_role;

-- Console (administrateur) : lire le réglage.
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
      'recipients', s.recipients,
      'events', to_jsonb(s.events),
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
revoke all on function public.admin_mail_settings() from public, anon;
grant execute on function public.admin_mail_settings() to authenticated;

-- Ajoute un évènement s'il est choisi dans le réglage (l'essai passe
-- toujours).
create or replace function public.courriel_ajouter(p_kind text, p_payload jsonb, p_actor uuid default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_kind <> 'essai' and not exists (
    select 1 from public.team_mail_settings where id = 1 and p_kind = any (events)
  ) then
    return;
  end if;
  insert into public.mail_outbox (kind, payload, actor) values (p_kind, p_payload, p_actor);
exception when others then
  null;
end;
$$;
revoke all on function public.courriel_ajouter(text, jsonb, uuid) from public, anon, authenticated;
grant execute on function public.courriel_ajouter(text, jsonb, uuid) to service_role;

-- Chaque ajout réveille la fonction `courriels` (qui envoie aussi ce qui
-- serait resté en attente).
create or replace function public.courriels_reveiller()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  jeton text;
begin
  select decrypted_secret into jeton from vault.decrypted_secrets where name = 'courriels_jeton';
  perform net.http_post(
    url := 'https://mvqmznxqgzvolyacjbfs.supabase.co/functions/v1/courriels',
    headers := jsonb_build_object('content-type', 'application/json', 'x-safelink-jeton', jeton),
    body := '{}'::jsonb,
    timeout_milliseconds := 10000
  );
  return null;
exception when others then
  return null;
end;
$$;
create trigger courriels_reveiller after insert on public.mail_outbox
  for each statement execute function public.courriels_reveiller();

-- Adresse masquée (« k•••@ymail.com »).
create or replace function public.courriel_masque(p_email text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_email is null or position('@' in p_email) = 0 then null
    else left(p_email, 1) || '•••@' || split_part(p_email, '@', 2)
  end;
$$;

-- Signalements : nouveau, ou modifié et renvoyé par son auteur.
create or replace function public.courriels_signalement()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  pending integer;
begin
  select count(*) into pending from public.reports where status = 'pending';
  if tg_op = 'INSERT' then
    perform public.courriel_ajouter('signalement', jsonb_build_object(
      'kind', new.kind, 'level', new.level, 'element', new.element,
      'excerpt', new.excerpt, 'motive', new.motive,
      'has_image', new.image_path is not null, 'pending', pending
    ));
  elsif coalesce(new.edit_count, 0) > coalesce(old.edit_count, 0) then
    perform public.courriel_ajouter('signalement_renvoye', jsonb_build_object(
      'kind', new.kind, 'element', new.element, 'excerpt', new.excerpt,
      'edit_count', new.edit_count, 'pending', pending
    ));
  end if;
  return null;
exception when others then
  return null;
end;
$$;
create trigger courriels_signalement after insert or update of edit_count on public.reports
  for each row execute function public.courriels_signalement();

-- « Ce résultat est faux ? »
create or replace function public.courriels_retour()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.courriel_ajouter('retour', jsonb_build_object(
    'kind', new.kind, 'level', new.level, 'direction', new.direction,
    'sites', to_jsonb(new.sites), 'comment', new.comment, 'app_version', new.app_version
  ));
  return null;
exception when others then
  return null;
end;
$$;
create trigger courriels_retour after insert on public.feedback
  for each row execute function public.courriels_retour();

-- Comptes : créé (adresse confirmée, ou Google), supprimé.
create or replace function public.courriels_compte()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  total integer;
begin
  select count(*) into total from auth.users;
  if tg_op = 'DELETE' then
    perform public.courriel_ajouter('compte_supprime', jsonb_build_object(
      'email', public.courriel_masque(old.email),
      'created', to_char(old.created_at at time zone 'UTC', 'DD/MM/YYYY'),
      'total', total
    ));
    return null;
  end if;
  if new.email_confirmed_at is not null
     and (tg_op = 'INSERT' or old.email_confirmed_at is null) then
    perform public.courriel_ajouter('compte_cree', jsonb_build_object(
      'name', coalesce(nullif(new.raw_user_meta_data ->> 'name', ''), new.raw_user_meta_data ->> 'full_name'),
      'email', public.courriel_masque(new.email),
      'provider', coalesce(new.raw_app_meta_data ->> 'provider', 'email'),
      'total', total
    ));
  end if;
  return null;
exception when others then
  return null;
end;
$$;
create trigger courriels_compte_cree after insert or update of email_confirmed_at on auth.users
  for each row execute function public.courriels_compte();
create trigger courriels_compte_supprime after delete on auth.users
  for each row execute function public.courriels_compte();

-- Alerte très reçue : paliers de « Je l'ai reçu aussi » (comme
-- CONFIRMATION_STEPS dans _shared/courriels.js), puis chaque millier.
create or replace function public.courriels_alerte()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_before integer := coalesce(old.confirmations, 0);
  v_after integer := coalesce(new.confirmations, 0);
begin
  if exists (
       select 1 from unnest(array[10, 25, 50, 100, 250, 500, 1000]) s
       where v_before < s and v_after >= s
     )
     or (v_after >= 1000 and v_after / 1000 > v_before / 1000) then
    perform public.courriel_ajouter('alerte_tres_recue', jsonb_build_object(
      'title', new.title, 'level', new.level, 'pinned', coalesce(new.pinned, false),
      'confirmations', v_after
    ));
  end if;
  return null;
exception when others then
  return null;
end;
$$;
create trigger courriels_alerte after update of confirmations on public.alerts
  for each row execute function public.courriels_alerte();

-- Actions des modérateurs (journal de l'équipe).
create or replace function public.courriels_moderation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  member auth.users%rowtype;
  target text;
begin
  select * into member from auth.users where id = new.admin_id;
  if (member.raw_app_meta_data ->> 'role') is distinct from 'moderateur' then
    return null;
  end if;
  if new.target_type = 'alert' then
    select title into target from public.alerts where id::text = split_part(new.target_id, ',', 1);
  elsif new.target_type = 'report' then
    select coalesce(element, excerpt) into target from public.reports where id::text = split_part(new.target_id, ',', 1);
  end if;
  perform public.courriel_ajouter('action_moderateur', jsonb_build_object(
    'action', new.action,
    'name', coalesce(nullif(member.raw_user_meta_data ->> 'name', ''), member.raw_user_meta_data ->> 'full_name'),
    'email', new.admin_email,
    'target', coalesce(target, new.detail ->> 'title', new.detail ->> 'id')
  ), new.admin_id);
  return null;
exception when others then
  return null;
end;
$$;
create trigger courriels_moderation after insert on public.admin_log
  for each row execute function public.courriels_moderation();

revoke all on function public.courriels_signalement() from public, anon, authenticated;
revoke all on function public.courriels_retour() from public, anon, authenticated;
revoke all on function public.courriels_compte() from public, anon, authenticated;
revoke all on function public.courriels_alerte() from public, anon, authenticated;
revoke all on function public.courriels_moderation() from public, anon, authenticated;
revoke all on function public.courriels_reveiller() from public, anon, authenticated;
