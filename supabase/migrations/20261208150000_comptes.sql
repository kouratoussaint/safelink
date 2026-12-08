-- Comptes SafeLink facultatifs (ADR 0032) : un signalement envoyé avec un
-- compte garde le lien vers ce compte, pour que la personne voie sa suite
-- (« Mes signalements »). Supprimer le compte efface ce lien, pas le
-- signalement.

alter table public.reports
  add column user_id uuid references auth.users (id) on delete set null;

create index reports_user on public.reports (user_id, created_at desc)
  where user_id is not null;

-- Chacun lit ses propres signalements (en plus de l'administrateur).
create policy "chacun lit ses signalements" on public.reports
  for select to authenticated using (user_id = (select auth.uid()));
