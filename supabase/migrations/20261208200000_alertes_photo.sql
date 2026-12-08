-- Alertes « photo » (étape 1b, choix A2 du porteur du 08/12/2026) : la
-- capture d'écran part avec le signalement, chiffres floutés sur le
-- téléphone ; l'administrateur la voit avant de publier, et peut publier
-- l'alerte sans elle.

alter table public.reports drop constraint reports_kind_check;
alter table public.reports add constraint reports_kind_check
  check (kind in ('link', 'phone', 'message', 'document', 'app', 'photo'));
alter table public.alerts drop constraint alerts_kind_check;
alter table public.alerts add constraint alerts_kind_check
  check (kind in ('link', 'phone', 'message', 'document', 'app', 'photo'));

alter table public.reports
  add column image_path text check (image_path ~ '^[0-9a-f-]{36}\.(png|jpg)$');
alter table public.alerts
  add column image_path text check (image_path ~ '^[0-9a-f-]{36}\.(png|jpg)$');

-- Dossiers : `signalements` privé (administrateurs seulement), `alertes`
-- public (captures publiées avec une alerte).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('signalements', 'signalements', false, 2500000, array['image/png', 'image/jpeg']),
  ('alertes', 'alertes', true, 2500000, array['image/png', 'image/jpeg'])
on conflict (id) do nothing;

create policy "captures lues par les administrateurs"
  on storage.objects for select to authenticated
  using (bucket_id = 'signalements' and public.is_admin());

-- La console reçoit le chemin de la capture.
drop function public.admin_reports(text, text, text, integer, integer);
create function public.admin_reports(
  status_filter text default null,
  kind_filter text default null,
  search text default null,
  max_rows integer default 50,
  skip integer default 0
)
returns table (
  id uuid,
  created_at timestamptz,
  kind text,
  element text,
  excerpt text,
  level text,
  signals text[],
  motive text,
  comment text,
  app_version text,
  status text,
  reviewed_at timestamptz,
  admin_note text,
  with_account boolean,
  duplicates bigint,
  image_path text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  return query
    select r.id, r.created_at, r.kind, r.element, r.excerpt, r.level,
      r.signals, r.motive, r.comment, r.app_version, r.status, r.reviewed_at,
      r.admin_note, r.user_id is not null,
      (select count(*) from public.reports d
        where d.kind = r.kind and d.element = r.element),
      r.image_path
    from public.reports r
    where (status_filter is null or r.status = status_filter)
      and (kind_filter is null or r.kind = kind_filter)
      and (search is null or r.element ilike '%' || search || '%'
        or r.excerpt ilike '%' || search || '%'
        or r.comment ilike '%' || search || '%')
    order by r.created_at desc
    limit least(greatest(max_rows, 1), 200) offset greatest(skip, 0);
end;
$$;

revoke all on function public.admin_reports(text, text, text, integer, integer)
  from public, anon;
grant execute on function public.admin_reports(text, text, text, integer, integer)
  to authenticated;
