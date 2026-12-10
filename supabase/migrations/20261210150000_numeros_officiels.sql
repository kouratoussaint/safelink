-- Numéros officiels des services clients (fiche « Déjà piégé ? Que faire »,
-- choix du porteur du 10/12/2026) : gérés depuis la console par les
-- administrateurs. L'appli garde la dernière liste reçue et, sans elle,
-- celle qu'elle embarque (les mêmes 5 numéros, relevés le 05/12/2026).

create table public.official_numbers (
  id text primary key check (id ~ '^[a-z][a-z0-9_-]{0,63}$'),
  name text not null check (char_length(name) between 2 and 80),
  purpose text not null check (char_length(purpose) between 3 and 120),
  display text not null check (char_length(display) between 2 and 30),
  -- Chiffres seulement, « + » permis au début.
  dial text not null check (dial ~ '^\+?[0-9]{3,15}$'),
  -- Page officielle de la marque où le numéro est écrit.
  source text not null check (source ~ '^https://' and char_length(source) <= 300),
  sort integer not null default 0,
  published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid
);

alter table public.official_numbers enable row level security;
create policy "numéros publiés" on public.official_numbers
  for select to anon using (published);
create policy "numéros lus" on public.official_numbers
  for select to authenticated using (published or (select public.is_staff()));
revoke all on public.official_numbers from anon, authenticated;
grant select on public.official_numbers to anon, authenticated;

insert into public.official_numbers (id, name, purpose, display, dial, source, sort) values
  ('orange-money', 'Orange Money', 'Bloquer le compte, changer le code secret', '127', '127',
   'https://www.orange.bf/fr/codes-utiles-new.html', 10),
  ('orange', 'Orange', 'Bloquer la ligne (puce volée ou perdue)', '121', '121',
   'https://www.orange.bf/fr/codes-utiles-new.html', 20),
  ('moov', 'Moov Africa (Moov Money)', 'Assistance : bloquer la ligne ou le compte', '25 33 40 01', '+22625334001',
   'https://www.moov-africa.bf', 30),
  ('wave', 'Wave', 'Service client, appel gratuit', '80 00 12 57', '80001257',
   'https://apps.apple.com/app/id1523884528', 40),
  ('coris', 'Coris Bank (Coris Money)', 'Standard de la banque', '25 49 10 00', '+22625491000',
   'https://coris.bank/en/contact-us/', 50);

-- Console (administrateurs) : enregistrer un numéro (nouveau ou modifié),
-- inscrit au journal avec l'ancien et le nouveau numéro.
create or replace function public.admin_number_save(
  p_id text, p_name text, p_purpose text, p_display text, p_dial text,
  p_source text, p_published boolean default true
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  before public.official_numbers%rowtype;
  next_sort integer;
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  select * into before from public.official_numbers where id = p_id;
  select coalesce(max(sort), 0) + 10 into next_sort from public.official_numbers;
  insert into public.official_numbers (id, name, purpose, display, dial, source, published, sort, updated_by)
  values (p_id, trim(p_name), trim(p_purpose), trim(p_display), p_dial, trim(p_source), coalesce(p_published, true),
          next_sort, auth.uid())
  on conflict (id) do update set
    name = excluded.name, purpose = excluded.purpose, display = excluded.display,
    dial = excluded.dial, source = excluded.source, published = excluded.published,
    updated_at = now(), updated_by = auth.uid();
  insert into public.admin_log (admin_id, admin_email, action, target_type, target_id, detail)
  select auth.uid(), u.email, 'numero_enregistrer', null, p_id,
    jsonb_build_object('title', trim(p_name), 'avant', before.dial, 'apres', p_dial, 'publie', coalesce(p_published, true))
  from auth.users u where u.id = auth.uid();
  return jsonb_build_object('id', p_id);
end;
$$;

-- Console : retirer un numéro.
create or replace function public.admin_number_remove(p_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  before public.official_numbers%rowtype;
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  delete from public.official_numbers where id = p_id returning * into before;
  insert into public.admin_log (admin_id, admin_email, action, target_type, target_id, detail)
  select auth.uid(), u.email, 'numero_retirer', null, p_id,
    jsonb_build_object('title', before.name, 'avant', before.dial)
  from auth.users u where u.id = auth.uid();
end;
$$;

-- Console : nouvel ordre (identifiants dans l'ordre voulu).
create or replace function public.admin_numbers_order(p_ids text[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  update public.official_numbers n
    set sort = o.i * 10, updated_at = now(), updated_by = auth.uid()
    from unnest(p_ids) with ordinality o(id, i)
    where n.id = o.id;
  insert into public.admin_log (admin_id, admin_email, action, target_type, target_id, detail)
  select auth.uid(), u.email, 'numeros_ordre', null, null, jsonb_build_object('ordre', to_jsonb(p_ids))
  from auth.users u where u.id = auth.uid();
end;
$$;

revoke all on function public.admin_number_save(text, text, text, text, text, text, boolean) from public, anon;
revoke all on function public.admin_number_remove(text) from public, anon;
revoke all on function public.admin_numbers_order(text[]) from public, anon;
grant execute on function public.admin_number_save(text, text, text, text, text, text, boolean) to authenticated;
grant execute on function public.admin_number_remove(text) to authenticated;
grant execute on function public.admin_numbers_order(text[]) to authenticated;
