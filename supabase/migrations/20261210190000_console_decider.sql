-- Console, lot A « Mieux décider » (maquettes « Console — 10/12 » validées
-- par le porteur le 10/12/2026).
--  * Motif d'un refus, choisi en un geste ; la personne qui a signalé le
--    voit dans « Mes signalements », avec des mots bienveillants.
--  * Contexte d'un signalement pour le panneau « Enquête » : décisions
--    passées sur le même élément et fiabilité des personnes qui l'ont
--    signalé (seulement des nombres, aucune identité).

alter table public.reports
  add column if not exists reject_reason text
    check (reject_reason in
      ('not_scam', 'duplicate', 'not_enough', 'personal_info', 'other'));

comment on column public.reports.reject_reason is
  'Motif du refus choisi dans la console ; montré à la personne qui a signalé.';

-- La liste de la console renvoie aussi le motif du refus.
drop function public.admin_reports(text, text, text, integer, integer);

create function public.admin_reports(
  status_filter text default null,
  kind_filter text default null,
  search text default null,
  max_rows integer default 50,
  skip integer default 0
)
returns table (
  id uuid, created_at timestamptz, kind text, element text, excerpt text,
  level text, signals text[], motive text, comment text, app_version text,
  status text, reviewed_at timestamptz, admin_note text, with_account boolean,
  duplicates bigint, image_path text, reject_reason text
)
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
    select r.id, r.created_at, r.kind, r.element, r.excerpt, r.level,
      r.signals, r.motive, r.comment, r.app_version, r.status, r.reviewed_at,
      r.admin_note, r.user_id is not null,
      (select count(*) from public.reports d
        where d.kind = r.kind and d.element = r.element),
      r.image_path, r.reject_reason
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

-- Contexte d'un élément signalé, pour l'équipe.
create or replace function public.admin_report_context(
  p_kind text,
  p_element text
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  result jsonb;
begin
  if not public.is_staff() then
    raise exception 'staff only' using errcode = '42501';
  end if;
  with same as (
    select r.status, r.reviewed_at, r.user_id
    from public.reports r
    where r.kind = p_kind and r.element = p_element
  ),
  people as (
    select distinct s.user_id from same s where s.user_id is not null
  )
  select jsonb_build_object(
    'validated', (select count(*) from same where status = 'validated'),
    'rejected', (select count(*) from same where status = 'rejected'),
    'last_decision', (select max(reviewed_at) from same where status <> 'pending'),
    'anonymous', (select count(*) from same where user_id is null),
    'people', (select count(*) from people),
    'people_reports', (select count(*) from public.reports r
      where r.user_id in (select p.user_id from people p)),
    'people_validated', (select count(*) from public.reports r
      where r.user_id in (select p.user_id from people p)
        and r.status = 'validated')
  ) into result;
  return result;
end;
$$;

revoke all on function public.admin_report_context(text, text) from public, anon;
grant execute on function public.admin_report_context(text, text) to authenticated;
