-- Signalement complet (15/12/2026) : l'analyse que la personne a vue part
-- avec le signalement (résultat, raisons, phrases suspectes, liens, avis de
-- l'IA, date et version). Vérifiée et masquée par la fonction « signaler » ;
-- lue par la personne (Mes signalements) et par l'équipe (console), jamais
-- publiée.
alter table public.reports add column if not exists analysis jsonb;

drop function public.admin_reports(text, text, text, integer, integer);

create function public.admin_reports(
  status_filter text default null,
  kind_filter text default null,
  search text default null,
  max_rows integer default 50,
  skip integer default 0
)
returns table(
  id uuid, created_at timestamptz, kind text, element text, excerpt text,
  level text, signals text[], motive text, comment text, app_version text,
  status text, reviewed_at timestamptz, admin_note text, with_account boolean,
  duplicates bigint, image_path text, reject_reason text, analysis jsonb
)
language plpgsql
stable security definer
set search_path to ''
as $function$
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
      r.image_path, r.reject_reason, r.analysis
    from public.reports r
    where (status_filter is null or r.status = status_filter)
      and (kind_filter is null or r.kind = kind_filter)
      and (search is null or r.element ilike '%' || search || '%'
        or r.excerpt ilike '%' || search || '%'
        or r.comment ilike '%' || search || '%')
    order by r.created_at desc
    limit least(greatest(max_rows, 1), 200) offset greatest(skip, 0);
end;
$function$;

revoke all on function public.admin_reports(text, text, text, integer, integer)
  from public, anon;
grant execute on function public.admin_reports(text, text, text, integer, integer)
  to authenticated;
