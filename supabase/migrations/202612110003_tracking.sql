create function public.log_project_revision(target_project uuid, revision_description text, units integer default 1) returns uuid language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare target_org uuid; target_scope uuid; allowed_count integer:=0; used_count integer:=0; included boolean; actor uuid:=auth.uid(); result_id uuid;
begin
 if actor is null then raise exception 'Authentication required'; end if;
 select organization_id into target_org from public.projects where id=target_project;
 if target_org is null or not public.has_org_role(target_org,array['owner','admin','member']::public.member_role[]) then raise exception 'Insufficient permission'; end if;
 if units not between 1 and 100 or length(trim(revision_description)) not between 1 and 1000 then raise exception 'Revision details invalid'; end if;
 perform pg_advisory_xact_lock(hashtext(target_project::text));
 select d.id into target_scope from public.scope_documents d where d.project_id=target_project;
 if target_scope is not null then select v.included_revisions into allowed_count from public.scope_versions v where v.scope_id=target_scope and exists(select 1 from public.scope_approvals a where a.scope_version_id=v.id and a.status='approved') order by v.version desc limit 1; end if;
 select coalesce(sum(quantity),0)::integer into used_count from public.revision_events where project_id=target_project and is_included;
 included := used_count + units <= coalesce(allowed_count,0);
 insert into public.revision_events(project_id,organization_id,description,is_included,quantity,recorded_by) values(target_project,target_org,trim(revision_description),included,units,actor) returning id into result_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata) values(target_org,actor,case when included then 'revision.included' else 'revision.excess','revision_event',result_id,jsonb_build_object('units',units,'included_revisions',allowed_count));
 return result_id;
end $$;
revoke all on function public.log_project_revision(uuid,text,integer) from public;
grant execute on function public.log_project_revision(uuid,text,integer) to authenticated;

create table public.license_keys (
 id uuid primary key default gen_random_uuid(), key_hash text not null unique, plan public.plan_code not null default 'lifetime', organization_id uuid references public.organizations(id) on delete cascade,
 max_projects integer check(max_projects is null or max_projects>=0), max_members integer check(max_members is null or max_members>=0), expires_at timestamptz,
 revoked_at timestamptz, created_at timestamptz not null default now(), metadata jsonb not null default '{}'
);
alter table public.license_keys enable row level security;
create policy "owners see org licenses" on public.license_keys for select to authenticated using(organization_id is not null and public.has_org_role(organization_id,array['owner']::public.member_role[]));
-- Issuance and validation are service-role only. Never accept a browser claim as proof of payment.
