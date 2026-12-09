-- Mes signalements (maquette validée le 09/12/2026) : l'auteur d'un
-- signalement peut le modifier (il repasse en examen), l'archiver ou le
-- supprimer, par la fonction « compte » seulement.
alter table public.reports
  add column archived_at timestamptz,
  add column edited_at timestamptz,
  add column edit_count integer not null default 0 check (edit_count between 0 and 20);

comment on column public.reports.archived_at is
  'Rangé dans « Archivés » par son auteur (Mes signalements).';
comment on column public.reports.edited_at is
  'Dernière modification par son auteur ; le signalement repasse en examen.';
