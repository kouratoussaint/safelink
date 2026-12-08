-- Modules de gestion, étape 4a (plan validé le 08/12/2026, choix E1 du
-- porteur) : arnaques du moment publiées depuis la console, annonces,
-- réglages à distance, alertes épinglées ou avec une date de fin.
-- Lecture publique de ce qui est publié ; écriture par la fonction `admin`
-- seulement (clé de service), jamais en direct.

alter table public.alerts
  add column pinned boolean not null default false,
  add column expires_at timestamptz;

-- Une alerte dont la date de fin est passée n'est plus publique.
alter policy "alertes publiques" on public.alerts
  using (retracted_at is null and (expires_at is null or expires_at > now()));

create table public.scam_alerts (
  id text primary key check (id ~ '^[a-z][a-z0-9_-]{0,63}$'),
  title text not null check (char_length(title) between 3 and 80),
  summary text not null check (char_length(summary) between 10 and 400),
  signs text[] not null default '{}' check (cardinality(signs) <= 5),
  since date not null default current_date,
  source text check (char_length(source) <= 80),
  published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);

alter table public.scam_alerts enable row level security;
create policy "arnaques publiées" on public.scam_alerts
  for select to anon, authenticated using (published);
create policy "équipe lit les arnaques" on public.scam_alerts
  for select to authenticated using (public.is_staff());
revoke all on public.scam_alerts from anon, authenticated;
grant select on public.scam_alerts to anon, authenticated;

create table public.announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 3 and 80),
  body text not null check (char_length(body) between 10 and 400),
  level text not null default 'info' check (level in ('info', 'important')),
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);

alter table public.announcements enable row level security;
create policy "annonces en cours" on public.announcements
  for select to anon, authenticated
  using (published and starts_at <= now() and (ends_at is null or ends_at > now()));
create policy "équipe lit les annonces" on public.announcements
  for select to authenticated using (public.is_staff());
revoke all on public.announcements from anon, authenticated;
grant select on public.announcements to anon, authenticated;

create table public.app_settings (
  key text primary key check (key in ('maintenance', 'min_version', 'features')),
  value jsonb not null,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);

alter table public.app_settings enable row level security;
create policy "réglages lus par tous" on public.app_settings
  for select to anon, authenticated using (true);
revoke all on public.app_settings from anon, authenticated;
grant select on public.app_settings to anon, authenticated;

insert into public.app_settings (key, value) values
  ('maintenance', '{"active": false, "message": ""}'),
  ('min_version', '{"build": 0, "message": ""}'),
  ('features', '{"signalements": true, "audit_ia": true, "photos": true}')
on conflict (key) do nothing;
