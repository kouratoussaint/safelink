-- Audit Supabase du 09/12/2026 (conseiller sécurité et performances).
-- Rien ne change pour l'appli : mêmes droits de lecture, requêtes plus
-- rapides.

-- 1. Une seule règle de lecture par rôle (au lieu de deux qui s'ajoutent
--    pour les comptes connectés), et `is_staff()` évalué une fois par
--    requête plutôt qu'à chaque ligne.
drop policy "alertes publiques" on public.alerts;
drop policy "admin lit toutes les alertes" on public.alerts;
create policy "alertes publiques" on public.alerts
  for select to anon
  using (retracted_at is null and (expires_at is null or expires_at > now()));
create policy "alertes lues" on public.alerts
  for select to authenticated
  using (
    (retracted_at is null and (expires_at is null or expires_at > now()))
    or (select public.is_staff())
  );

drop policy "annonces en cours" on public.announcements;
drop policy "équipe lit les annonces" on public.announcements;
create policy "annonces en cours" on public.announcements
  for select to anon
  using (published and starts_at <= now() and (ends_at is null or ends_at > now()));
create policy "annonces lues" on public.announcements
  for select to authenticated
  using (
    (published and starts_at <= now() and (ends_at is null or ends_at > now()))
    or (select public.is_staff())
  );

drop policy "admin lit les signalements" on public.reports;
drop policy "chacun lit ses signalements" on public.reports;
create policy "signalements lus" on public.reports
  for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_staff()));

drop policy "marques publiées" on public.official_brands;
drop policy "équipe lit les marques" on public.official_brands;
create policy "marques publiées" on public.official_brands
  for select to anon using (published);
create policy "marques lues" on public.official_brands
  for select to authenticated using (published or (select public.is_staff()));

drop policy "questions publiées" on public.quiz_questions;
drop policy "équipe lit les questions" on public.quiz_questions;
create policy "questions publiées" on public.quiz_questions
  for select to anon using (published);
create policy "questions lues" on public.quiz_questions
  for select to authenticated using (published or (select public.is_staff()));

drop policy "arnaques publiées" on public.scam_alerts;
drop policy "équipe lit les arnaques" on public.scam_alerts;
create policy "arnaques publiées" on public.scam_alerts
  for select to anon using (published);
create policy "arnaques lues" on public.scam_alerts
  for select to authenticated using (published or (select public.is_staff()));

drop policy "conseils publiés" on public.tip_sheets;
drop policy "équipe lit les conseils" on public.tip_sheets;
create policy "conseils publiés" on public.tip_sheets
  for select to anon using (published);
create policy "conseils lus" on public.tip_sheets
  for select to authenticated using (published or (select public.is_staff()));

-- 2. Index des clés étrangères (suppression d'un compte, journal).
create index if not exists admin_log_admin_id on public.admin_log (admin_id);
create index if not exists alert_confirmations_user_id on public.alert_confirmations (user_id);
create index if not exists alerts_published_by on public.alerts (published_by);
create index if not exists alerts_report_id on public.alerts (report_id);
create index if not exists alerts_updated_by on public.alerts (updated_by);
create index if not exists announcements_updated_by on public.announcements (updated_by);
create index if not exists app_settings_updated_by on public.app_settings (updated_by);
create index if not exists feedback_handled_by on public.feedback (handled_by);
create index if not exists feedback_user_id on public.feedback (user_id);
create index if not exists official_brands_updated_by on public.official_brands (updated_by);
create index if not exists quiz_questions_updated_by on public.quiz_questions (updated_by);
create index if not exists reports_reviewed_by on public.reports (reviewed_by);
create index if not exists scam_alerts_updated_by on public.scam_alerts (updated_by);
create index if not exists tip_sheets_updated_by on public.tip_sheets (updated_by);

-- 3. Tables sans règle de lecture : voulu. Elles ne se lisent que par les
--    fonctions du serveur (clé de service) ou les fonctions SQL qui
--    vérifient le compte.
comment on table public.alert_confirmations is
  'Lue seulement par les fonctions (confirmer, my_rewards, admin_*) ; aucune lecture directe.';
comment on table public.profiles is
  'Lue seulement par les fonctions (compte, my_rewards, admin_*) ; aucune lecture directe.';
