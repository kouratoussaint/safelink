-- Signalements et alertes de la communauté SafeLink (ADR 0031).
--
-- Un utilisateur signale un élément dangereux (lien, numéro, extrait
-- masqué) : il arrive « en attente » dans `reports`, par la fonction
-- `signaler` seulement. L'administrateur le valide ou le refuse ; une
-- alerte validée est publiée dans `alerts` et notifiée à tous (fonction
-- `publier`). Rien sur la personne : ni nom, ni numéro, ni adresse IP ;
-- seulement une empreinte de l'installation, salée, pour limiter les abus.

create extension if not exists pgcrypto;

-- Administrateur : rôle « admin » dans les métadonnées de l'application du
-- compte (posées par le propriétaire du projet, jamais par l'utilisateur).
create or replace function public.is_admin()
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce(
    (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin',
    false
  );
$$;

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  -- Ce qui est signalé.
  kind text not null check (kind in ('link', 'phone', 'message', 'document', 'app')),
  element text not null check (char_length(element) between 1 and 500),
  excerpt text check (char_length(excerpt) <= 600),
  -- Avis de SafeLink au moment du signalement.
  level text not null check (level in ('danger', 'attention', 'incertain')),
  signals text[] not null default '{}' check (cardinality(signals) <= 30),
  -- Motif choisi et commentaire facultatif.
  motive text not null check (motive in ('mobile_money', 'gain', 'fake_site', 'fake_app', 'impersonation', 'other')),
  comment text check (char_length(comment) <= 500),
  app_version text check (char_length(app_version) <= 40),
  -- Empreinte salée de l'installation (limite de signalements par jour).
  client_hash text not null check (char_length(client_hash) = 64),
  -- Examen par l'administrateur.
  status text not null default 'pending' check (status in ('pending', 'validated', 'rejected')),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users (id) on delete set null
);

create index reports_status_created on public.reports (status, created_at desc);
create index reports_client_day on public.reports (client_hash, created_at desc);
create index reports_element on public.reports (kind, element);

create table public.alerts (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  report_id uuid references public.reports (id) on delete set null,
  kind text not null check (kind in ('link', 'phone', 'message', 'document', 'app')),
  element text not null check (char_length(element) between 1 and 500),
  title text not null check (char_length(title) between 3 and 80),
  body text not null check (char_length(body) between 10 and 400),
  level text not null check (level in ('danger', 'attention')),
  published_at timestamptz not null default now(),
  notified_at timestamptz,
  retracted_at timestamptz,
  published_by uuid references auth.users (id) on delete set null
);

create index alerts_published on public.alerts (published_at desc) where retracted_at is null;

alter table public.reports enable row level security;
alter table public.alerts enable row level security;

-- Signalements : lus et examinés par l'administrateur seulement. L'envoi
-- passe par la fonction `signaler` (clé de service), jamais en direct.
create policy "admin lit les signalements" on public.reports
  for select to authenticated using (public.is_admin());
create policy "admin examine les signalements" on public.reports
  for update to authenticated using (public.is_admin()) with check (public.is_admin());

-- Alertes : publiques une fois publiées et non retirées ; gérées par
-- l'administrateur.
create policy "alertes publiques" on public.alerts
  for select to anon, authenticated using (retracted_at is null);
create policy "admin lit toutes les alertes" on public.alerts
  for select to authenticated using (public.is_admin());
create policy "admin modifie les alertes" on public.alerts
  for update to authenticated using (public.is_admin()) with check (public.is_admin());

-- Aucune écriture directe pour les anonymes : les droits par défaut sont
-- retirés, seule la lecture des alertes reste ouverte (sous la règle
-- ci-dessus).
revoke all on public.reports from anon;
revoke insert, update, delete on public.alerts from anon;
grant select on public.alerts to anon;
revoke all on public.reports from authenticated;
revoke all on public.alerts from authenticated;
grant select, update on public.reports to authenticated;
grant select, update on public.alerts to authenticated;

-- Nombre de signalements d'une installation sur les dernières 24 heures
-- (appelé par la fonction `signaler`).
create or replace function public.reports_last_day(hash text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer from public.reports
  where client_hash = hash and created_at > now() - interval '24 hours';
$$;
revoke all on function public.reports_last_day(text) from public, anon, authenticated;
grant execute on function public.reports_last_day(text) to service_role;
