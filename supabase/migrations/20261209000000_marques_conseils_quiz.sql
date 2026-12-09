-- Étape 4c (ADR 0039) : marques et applis officielles, fiches de conseils
-- et questions du quiz gérées depuis la console. Lecture publique de ce
-- qui est publié ; écriture par la fonction `admin` seulement (marques :
-- administrateurs ; conseils et quiz : équipe).

-- Marques et applis officielles ajoutées depuis la console. Elles
-- complètent la liste embarquée (même identifiant : domaines, applis et
-- empreintes ajoutés à la marque) ; une source datée est obligatoire.
create table public.official_brands (
  id text primary key check (id ~ '^[a-z][a-z0-9_-]{0,63}$'),
  name text not null check (char_length(name) between 2 and 80),
  category text not null check (category in ('bank', 'crypto', 'delivery',
    'ecommerce', 'email', 'media', 'messaging', 'money_transfer', 'payment',
    'public_institution', 'social', 'tech', 'telecom')),
  domains text[] not null default '{}' check (cardinality(domains) <= 20),
  keywords text[] not null default '{}' check (cardinality(keywords) <= 20),
  tokens text[] not null default '{}' check (cardinality(tokens) <= 20),
  android_apps text[] not null default '{}' check (cardinality(android_apps) <= 20),
  certificates jsonb not null default '{}'::jsonb,
  source text not null check (char_length(source) between 10 and 300),
  verified_on date not null default current_date,
  note text check (char_length(note) <= 200),
  published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);

alter table public.official_brands enable row level security;
create policy "marques publiées" on public.official_brands
  for select to anon, authenticated using (published);
create policy "équipe lit les marques" on public.official_brands
  for select to authenticated using (public.is_staff());
revoke all on public.official_brands from anon, authenticated;
grant select on public.official_brands to anon, authenticated;

-- Fiches de conseils ajoutées depuis la console.
create table public.tip_sheets (
  id text primary key check (id ~ '^[a-z][a-z0-9_-]{0,63}$'),
  title text not null check (char_length(title) between 3 and 80),
  trap text not null check (char_length(trap) between 10 and 300),
  signs text[] not null default '{}' check (cardinality(signs) between 1 and 6),
  actions text[] not null default '{}' check (cardinality(actions) between 1 and 6),
  level text not null default 'attention' check (level in ('danger', 'attention')),
  published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);

alter table public.tip_sheets enable row level security;
create policy "conseils publiés" on public.tip_sheets
  for select to anon, authenticated using (published);
create policy "équipe lit les conseils" on public.tip_sheets
  for select to authenticated using (public.is_staff());
revoke all on public.tip_sheets from anon, authenticated;
grant select on public.tip_sheets to anon, authenticated;

-- Questions du quiz ajoutées depuis la console.
create table public.quiz_questions (
  id text primary key check (id ~ '^[a-z][a-z0-9_-]{0,63}$'),
  text text not null check (char_length(text) between 10 and 300),
  scam boolean not null,
  explain text not null check (char_length(explain) between 10 and 400),
  published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null
);

alter table public.quiz_questions enable row level security;
create policy "questions publiées" on public.quiz_questions
  for select to anon, authenticated using (published);
create policy "équipe lit les questions" on public.quiz_questions
  for select to authenticated using (public.is_staff());
revoke all on public.quiz_questions from anon, authenticated;
grant select on public.quiz_questions to anon, authenticated;
