-- Étape 4b (ADR 0038) : retours « Ce résultat est faux ? » reçus dans la
-- console, modération des photos de profil.

-- Retours : comme l'ancien e-mail, rien qu'un type, un verdict, des noms
-- de sites, des codes d'indices et un commentaire facultatif masqué.
create table public.feedback (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  kind text not null check (kind in ('lien', 'message', 'apk')),
  level text not null check (char_length(level) between 2 and 20),
  direction text not null
    check (direction in ('faux_positif', 'faux_negatif', 'autre')),
  sites text[] not null default '{}' check (cardinality(sites) <= 10),
  codes text[] not null default '{}' check (cardinality(codes) <= 40),
  rules text[] not null default '{}' check (cardinality(rules) <= 5),
  comment text check (char_length(comment) <= 500),
  app_version text check (char_length(app_version) <= 40),
  client_hash text not null,
  user_id uuid references auth.users (id) on delete set null,
  status text not null default 'nouveau' check (status in ('nouveau', 'traite')),
  admin_note text check (char_length(admin_note) <= 500),
  handled_at timestamptz,
  handled_by uuid references auth.users (id) on delete set null
);
create index feedback_status_created on public.feedback (status, created_at desc);
create index feedback_client_created on public.feedback (client_hash, created_at desc);

alter table public.feedback enable row level security;
revoke all on public.feedback from anon, authenticated;
grant select on public.feedback to authenticated;
create policy "retours lus par l'équipe"
  on public.feedback for select to authenticated
  using (public.is_staff());

create or replace function public.feedback_last_day(hash text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer from public.feedback
  where client_hash = hash and created_at > now() - interval '24 hours';
$$;
revoke all on function public.feedback_last_day(text) from public, anon, authenticated;
grant execute on function public.feedback_last_day(text) to service_role;

-- Journal : nouvelles cibles.
alter table public.admin_log drop constraint if exists admin_log_target_type_check;
alter table public.admin_log add constraint admin_log_target_type_check
  check (target_type in ('report', 'alert', 'user', 'feedback'));

-- Photos de profil : lisibles aussi par les modérateurs.
drop policy "photo de profil lue par son propriétaire" on storage.objects;
create policy "photo de profil lue par son propriétaire"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'avatars'
    and (split_part(name, '.', 1) = auth.uid()::text or public.is_staff())
  );

-- Photos de profil à modérer, les plus récentes d'abord.
create or replace function public.admin_avatars(max_rows integer default 60)
returns table (user_id uuid, avatar_path text, updated_at timestamptz, email text, name text)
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
    select p.user_id, p.avatar_path, p.updated_at, u.email::text,
      coalesce(u.raw_user_meta_data ->> 'name', u.raw_user_meta_data ->> 'full_name')
    from public.profiles p
    join auth.users u on u.id = p.user_id
    where p.avatar_path is not null
    order by p.updated_at desc
    limit least(greatest(max_rows, 1), 200);
end;
$$;
revoke all on function public.admin_avatars(integer) from public, anon;
grant execute on function public.admin_avatars(integer) to authenticated;
