-- Profil, photo et points (étape 2 du plan validé le 08/12/2026, choix C
-- du porteur) : +10 par signalement validé, +5 au premier signaleur de
-- l'élément (« éclaireur »), +2 par « Je l'ai reçu aussi » sur une alerte
-- publiée ; aucune pénalité. Les points sont recalculés à chaque lecture
-- à partir des signalements et des confirmations : rien à tenir à jour.

create table public.profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  avatar_path text check (avatar_path ~ '^[0-9a-f-]{36}\.(png|jpg)$'),
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
revoke all on public.profiles from anon, authenticated;

-- Photos de profil : dossier privé, lisible par son propriétaire et par
-- les administrateurs (modération à l'étape 4).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 1000000, array['image/png', 'image/jpeg'])
on conflict (id) do nothing;

create policy "photo de profil lue par son propriétaire"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'avatars'
    and (split_part(name, '.', 1) = auth.uid()::text or public.is_admin())
  );

-- Compteurs du compte connecté ; les points et les badges sont calculés
-- par l'appli à partir d'eux.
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
    'avatar_path', (select p.avatar_path from public.profiles p where p.user_id = auth.uid()),
    'avatar_updated_at', (select p.updated_at from public.profiles p where p.user_id = auth.uid())
  ) end;
$$;

revoke all on function public.my_rewards() from public, anon;
grant execute on function public.my_rewards() to authenticated;
