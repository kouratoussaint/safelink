-- Alertes présentées telles qu'elles ont été analysées (étape 1 du
-- 08/12/2026) : extrait du message, indices de SafeLink, nombre de
-- personnes qui l'ont signalée ou reçue (« Je l'ai reçu aussi »).

alter table public.alerts
  add column excerpt text check (char_length(excerpt) <= 600),
  add column signals text[] not null default '{}' check (cardinality(signals) <= 30),
  add column reports_count integer not null default 1 check (reports_count >= 0),
  add column confirmations integer not null default 0 check (confirmations >= 0);

-- « Je l'ai reçu aussi » : une fois par installation (empreinte salée,
-- comme pour les signalements) et par alerte.
create table public.alert_confirmations (
  alert_id uuid not null references public.alerts (id) on delete cascade,
  client_hash text not null check (char_length(client_hash) = 64),
  user_id uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (alert_id, client_hash)
);

alter table public.alert_confirmations enable row level security;
revoke all on public.alert_confirmations from anon, authenticated;

-- Ajoute une confirmation ; rend le nouveau total (inchangé si cette
-- installation avait déjà confirmé).
create or replace function public.alert_confirm(
  p_alert uuid,
  p_hash text,
  p_user uuid default null
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  added integer;
  total integer;
begin
  insert into public.alert_confirmations (alert_id, client_hash, user_id)
  select p_alert, p_hash, p_user
  where exists (
    select 1 from public.alerts a where a.id = p_alert and a.retracted_at is null
  )
  on conflict do nothing;
  get diagnostics added = row_count;
  if added > 0 then
    update public.alerts set confirmations = confirmations + 1
    where id = p_alert returning confirmations into total;
  else
    select confirmations into total from public.alerts where id = p_alert;
  end if;
  return coalesce(total, -1);
end;
$$;

revoke all on function public.alert_confirm(uuid, text, uuid)
  from public, anon, authenticated;
grant execute on function public.alert_confirm(uuid, text, uuid) to service_role;
