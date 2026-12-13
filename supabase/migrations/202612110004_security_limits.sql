-- Plans are entitlement metadata: workspace users may rename a workspace but never promote a plan.
revoke update on public.organizations from authenticated;
grant update(name) on public.organizations to authenticated;

create function public.protect_membership_role_changes() returns trigger language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
begin
 if tg_op='INSERT' and auth.uid() is not null and new.role in ('owner','admin') and not public.has_org_role(new.organization_id,array['owner']::public.member_role[]) then raise exception 'Only an owner may assign admin roles'; end if;
 if tg_op='DELETE' then
   if auth.uid() is not null and not public.has_org_role(old.organization_id,array['owner']::public.member_role[]) then raise exception 'Only an owner may remove members'; end if;
   if old.role='owner' and (select count(*) from public.memberships where organization_id=old.organization_id and role='owner')<=1 then raise exception 'Organization must retain an owner'; end if;
   return old;
 end if;
 if tg_op='UPDATE' and auth.uid() is not null and old.role is distinct from new.role and not public.has_org_role(old.organization_id,array['owner']::public.member_role[]) then raise exception 'Only an owner may change membership roles'; end if;
 if tg_op='UPDATE' and old.role='owner' and new.role<>'owner' and (select count(*) from public.memberships where organization_id=old.organization_id and role='owner')<=1 then raise exception 'Organization must retain an owner'; end if;
 return new;
end $$;
create trigger protect_membership_roles before insert or update or delete on public.memberships for each row execute procedure public.protect_membership_role_changes();

create function public.enforce_plan_project_limit() returns trigger language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare target_plan public.plan_code; cap integer; used integer;
begin
 if (tg_op='INSERT' and new.status in ('draft','active','on_hold')) or (tg_op='UPDATE' and new.status in ('draft','active','on_hold') and (old.status not in ('draft','active','on_hold') or old.organization_id is distinct from new.organization_id)) then
  select plan into target_plan from public.organizations where id=new.organization_id for update;
  cap:=case target_plan when 'starter' then 3 when 'pro' then 50 when 'agency' then 500 when 'lifetime' then 500 end;
  select count(*) into used from public.projects where organization_id=new.organization_id and status in ('draft','active','on_hold') and (tg_op='INSERT' or id<>new.id);
  if used>=cap then raise exception 'Project limit reached for current plan'; end if;
 end if;
 return new;
end $$;
create trigger enforce_plan_project_limit before insert or update of status,organization_id on public.projects for each row execute procedure public.enforce_plan_project_limit();

-- Do not let a pending change order be silently repriced or approved by a direct table update.
create function public.protect_change_order_terms() returns trigger language plpgsql as $$
begin
 if tg_op='DELETE' then raise exception 'Change orders cannot be deleted'; end if;
 if old.request_id is distinct from new.request_id or old.organization_id is distinct from new.organization_id or old.price is distinct from new.price or old.estimated_hours is distinct from new.estimated_hours or old.deadline_impact_days is distinct from new.deadline_impact_days or old.details is distinct from new.details then raise exception 'Change order terms are immutable'; end if;
 if old.status='pending' and new.status<>'pending' then
  if current_setting('scopeledger.change_order_decision',true) is distinct from old.id::text then raise exception 'Use the decision workflow to record approval'; end if;
 elsif old.status<>'pending' then raise exception 'Change order decision is immutable'; end if;
 if old.status='pending' and (old.decision_by is distinct from new.decision_by or old.decided_at is distinct from new.decided_at or old.decision_hash is distinct from new.decision_hash) and current_setting('scopeledger.change_order_decision',true) is distinct from old.id::text then raise exception 'Decision record is immutable'; end if;
 return new;
end $$;
create trigger protect_change_order_terms before update or delete on public.change_orders for each row execute procedure public.protect_change_order_terms();

-- Client membership is not an organization-wide role. Client access is project scoped through portal tokens.
create or replace function public.is_org_member(target uuid) returns boolean language sql stable security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
 select exists(select 1 from public.memberships m where m.organization_id=target and m.user_id=auth.uid() and m.role in ('owner','admin','member')) $$;

-- Prevent records from binding a project/request in one tenant to another tenant's data.
create function public.assert_project_org(target_project uuid,target_org uuid) returns void language plpgsql stable security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
begin if not exists(select 1 from public.projects p where p.id=target_project and p.organization_id=target_org) then raise exception 'Project and organization must match'; end if; end $$;
create function public.check_change_request_tenant() returns trigger language plpgsql as $$ begin perform public.assert_project_org(new.project_id,new.organization_id); return new; end $$;
create trigger change_request_tenant before insert or update of project_id,organization_id on public.change_requests for each row execute procedure public.check_change_request_tenant();
create function public.check_change_order_tenant() returns trigger language plpgsql as $$
begin if not exists(select 1 from public.change_requests r where r.id=new.request_id and r.organization_id=new.organization_id) then raise exception 'Change request and order must share an organization'; end if; return new; end $$;
create trigger change_order_tenant before insert or update of request_id,organization_id on public.change_orders for each row execute procedure public.check_change_order_tenant();
create function public.check_org_project_record_tenant() returns trigger language plpgsql as $$ begin perform public.assert_project_org(new.project_id,new.organization_id); return new; end $$;
create trigger revision_project_tenant before insert or update of project_id,organization_id on public.revision_events for each row execute procedure public.check_org_project_record_tenant();
create trigger goodwill_project_tenant before insert or update of project_id,organization_id on public.goodwill_entries for each row execute procedure public.check_org_project_record_tenant();
create trigger task_project_tenant before insert or update of project_id,organization_id on public.project_tasks for each row execute procedure public.check_org_project_record_tenant();

create table public.request_attachments (
 id uuid primary key default gen_random_uuid(), request_id uuid not null references public.change_requests(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade, storage_path text not null unique,
 file_name text not null check(length(file_name) between 1 and 200), media_type text not null check(media_type in ('application/pdf','image/jpeg','image/png','image/webp')),
 size_bytes integer not null check(size_bytes between 1 and 10485760), uploaded_by uuid references auth.users(id), created_at timestamptz not null default now()
);
alter table public.request_attachments enable row level security;
create policy "tenant staff read request attachments" on public.request_attachments for select to authenticated using(public.is_org_member(organization_id));
create policy "tenant staff upload request attachments" on public.request_attachments for insert to authenticated with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]) and uploaded_by=auth.uid());
create policy "tenant admins remove request attachments" on public.request_attachments for delete to authenticated using(public.has_org_role(organization_id,array['owner','admin']::public.member_role[]));
create function public.check_request_attachment_tenant() returns trigger language plpgsql as $$ begin if not exists(select 1 from public.change_requests r where r.id=new.request_id and r.organization_id=new.organization_id) then raise exception 'Attachment and request must share an organization'; end if; return new; end $$;
create trigger request_attachment_tenant before insert or update of request_id,organization_id on public.request_attachments for each row execute procedure public.check_request_attachment_tenant();
create policy "tenant admins remove scoped attachments" on storage.objects for delete to authenticated using(bucket_id='change-attachments' and public.has_org_role(((storage.foldername(name))[1])::uuid,array['owner','admin']::public.member_role[]));

revoke all on function public.assert_project_org(uuid,uuid) from public;
grant execute on function public.assert_project_org(uuid,uuid) to authenticated;

create unique index one_scope_approval_per_version on public.scope_approvals(scope_version_id) where status='approved';
alter table public.scope_versions add constraint scope_versions_json_size check (
 jsonb_typeof(deliverables)='array' and jsonb_array_length(deliverables)<=100 and pg_column_size(deliverables)<=100000 and
 jsonb_typeof(exclusions)='array' and jsonb_array_length(exclusions)<=100 and pg_column_size(exclusions)<=100000 and
 jsonb_typeof(milestones)='array' and jsonb_array_length(milestones)<=100 and pg_column_size(milestones)<=100000 and
 length(title) between 1 and 160 and length(summary)<=5000 and length(payment_terms)<=2000
);
alter table public.portal_tokens add constraint portal_token_hash_length check(length(token_hash)=64);
alter table public.change_requests add constraint change_request_text_length check(length(title) between 1 and 160 and length(description) between 1 and 5000);

create function public.check_scope_document_tenant() returns trigger language plpgsql as $$
begin
 perform public.assert_project_org(new.project_id,new.organization_id);
 if new.current_version>0 and not exists(select 1 from public.scope_versions v where v.scope_id=new.id and v.version=new.current_version) then raise exception 'Current scope version must exist'; end if;
 return new;
end $$;
create trigger scope_document_tenant before insert or update of project_id,organization_id,current_version on public.scope_documents for each row execute procedure public.check_scope_document_tenant();

-- Privileged license issuance remains server-only. RLS intentionally exposes no key hashes.
create policy "license keys admin deny writes" on public.license_keys for all to authenticated using(false) with check(false);

create function public.activate_lifetime_license(license_hash text,target_organization uuid) returns boolean
language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare candidate public.license_keys%rowtype;
begin
 if coalesce(auth.role(),'')<>'service_role' then raise exception 'Service role required'; end if;
 select * into candidate from public.license_keys where key_hash=license_hash and plan='lifetime' and revoked_at is null and (expires_at is null or expires_at>now()) and (organization_id is null or organization_id=target_organization) for update;
 if candidate.id is null then return false; end if;
 update public.license_keys set organization_id=target_organization where id=candidate.id;
 update public.organizations set plan='lifetime',updated_at=now() where id=target_organization;
 return found;
end $$;
revoke all on function public.activate_lifetime_license(text,uuid) from public,anon,authenticated;
grant execute on function public.activate_lifetime_license(text,uuid) to service_role;
