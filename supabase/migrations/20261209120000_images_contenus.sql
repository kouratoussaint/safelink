-- Lot 5b des « Retours du 09/12 » (maquette validée le 09/12/2026) : une
-- image facultative pour chaque contenu écrit dans la console, avec sa
-- description lue à voix haute. Images déposées par la fonction « admin »
-- (nom tiré au sort) dans le dossier public `contenus` ; celles des
-- alertes écrites à la main vont dans `alertes`, comme les captures.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('contenus', 'contenus', true, 1500000, array['image/png', 'image/jpeg'])
on conflict (id) do nothing;

alter table public.scam_alerts
  add column image_path text
    check (image_path ~ '^[0-9a-f-]{36}\.(png|jpg)$'),
  add column image_alt text check (char_length(image_alt) <= 120);
alter table public.announcements
  add column image_path text
    check (image_path ~ '^[0-9a-f-]{36}\.(png|jpg)$'),
  add column image_alt text check (char_length(image_alt) <= 120);
alter table public.official_brands
  add column image_path text
    check (image_path ~ '^[0-9a-f-]{36}\.(png|jpg)$'),
  add column image_alt text check (char_length(image_alt) <= 120);
alter table public.tip_sheets
  add column image_path text
    check (image_path ~ '^[0-9a-f-]{36}\.(png|jpg)$'),
  add column image_alt text check (char_length(image_alt) <= 120);
alter table public.quiz_questions
  add column image_path text
    check (image_path ~ '^[0-9a-f-]{36}\.(png|jpg)$'),
  add column image_alt text check (char_length(image_alt) <= 120);
alter table public.alerts
  add column image_alt text check (char_length(image_alt) <= 120);
