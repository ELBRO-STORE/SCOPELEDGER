-- ScopeLedger tenant schema. Apply with `supabase db push` or in the Supabase SQL editor.
create extension if not exists pgcrypto;
create type public.member_role as enum ('owner','admin','member','client');
create type public.project_status as enum ('draft','active','on_hold','completed','archived');
create type public.pricing_type as enum ('fixed','hourly');
create type public.request_status as enum ('submitted','in_review','quoted','approved','rejected','withdrawn');
create type public.decision_status as enum ('pending','approved','rejected','revoked');
create type public.plan_code as enum ('starter','pro','agency','lifetime');

create table public.organizations (
 id uuid primary key default gen_random_uuid(), name text not null check(length(name) between 1 and 120), slug text not null unique check(slug ~ '^[a-z0-9-]{2,80}$'),
 plan public.plan_code not null default 'starter', created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.profiles (id uuid primary key references auth.users(id) on delete cascade, full_name text not null default '', avatar_path text, created_at timestamptz not null default now());
create table public.memberships (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade, role public.member_role not null default 'member', created_at timestamptz not null default now(),
 unique(organization_id,user_id)
);
create index memberships_user_idx on public.memberships(user_id,organization_id);
create table public.clients (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 name text not null check(length(name) between 1 and 120), email text, company text, phone text, archived_at timestamptz,
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index clients_org_name_idx on public.clients(organization_id,name) where archived_at is null;
create table public.projects (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 client_id uuid not null references public.clients(id), name text not null check(length(name) between 1 and 160), status public.project_status not null default 'draft',
 budget numeric(14,2) not null default 0 check(budget >= 0), pricing_type public.pricing_type not null default 'fixed', hourly_rate numeric(14,2) check(hourly_rate is null or hourly_rate >= 0),
 currency char(3) not null default 'USD', deadline date, created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 check((pricing_type = 'fixed') or hourly_rate is not null)
);
create index projects_org_status_idx on public.projects(organization_id,status);
create table public.scope_documents (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade, current_version integer not null default 0,
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), unique(project_id)
);
create table public.scope_versions (
 id uuid primary key default gen_random_uuid(), scope_id uuid not null references public.scope_documents(id) on delete cascade,
 version integer not null check(version > 0), title text not null, summary text not null default '', deliverables jsonb not null default '[]', exclusions jsonb not null default '[]',
 milestones jsonb not null default '[]', included_revisions integer not null default 0 check(included_revisions >= 0), payment_terms text not null default '',
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), unique(scope_id,version), unique(id,scope_id)
);
create table public.scope_approvals (
 id uuid primary key default gen_random_uuid(), scope_version_id uuid not null references public.scope_versions(id),
 status public.decision_status not null check(status in ('approved','revoked')), decided_by uuid references auth.users(id),
 signer_name text not null, signer_email text not null, decision_hash text not null unique, decided_at timestamptz not null default now(), revoked_at timestamptz,
 check((status='approved' and revoked_at is null) or status='revoked')
);
create table public.portal_tokens (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 token_hash text not null unique, invited_email text, expires_at timestamptz not null, revoked_at timestamptz,
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table public.change_requests (
 id uuid primary key default gen_random_uuid(), organization_id uuid not null references public.organizations(id) on delete cascade,
 project_id uuid not null references public.projects(id) on delete cascade, title text not null check(length(title) between 1 and 160), description text not null,
 status public.request_status not null default 'submitted', submitted_by uuid references auth.users(id), submitted_email text,
 reviewed_by uuid references auth.users(id), reviewed_at timestamptz, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index change_requests_org_status_idx on public.change_requests(organization_id,status);
create table public.change_orders (
 id uuid primary key default gen_random_uuid(), request_id uuid not null references public.change_requests(id), organization_id uuid not null references public.organizations(id) on delete cascade,
 price numeric(14,2) not null check(price >= 0), estimated_hours numeric(10,2) not null default 0 check(estimated_hours >= 0),
 deadline_impact_days integer not null default 0 check(deadline_impact_days >= 0), details text not null default '', status public.decision_status not null default 'pending',
 created_by uuid not null references auth.users(id), created_at timestamptz not null default now(), decision_by uuid references auth.users(id), decided_at timestamptz, decision_hash text,
 check((status='pending' and decided_at is null and decision_hash is null) or (status<>'pending' and decided_at is not null and decision_hash is not null))
);
create table public.revision_events (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade, description text not null, is_included boolean not null,
 quantity integer not null default 1 check(quantity between 1 and 100), recorded_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table public.goodwill_entries (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade, description text not null, hours numeric(10,2) not null check(hours > 0),
 estimated_value numeric(14,2) not null check(estimated_value >= 0), hourly_rate_snapshot numeric(14,2) not null check(hourly_rate_snapshot >= 0),
 recorded_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table public.project_tasks (
 id uuid primary key default gen_random_uuid(), project_id uuid not null references public.projects(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade, title text not null, status text not null default 'todo' check(status in ('todo','in_progress','done')),
 due_date date, created_by uuid not null references auth.users(id), created_at timestamptz not null default now()
);
create table public.audit_logs (
 id bigint generated always as identity primary key, organization_id uuid not null references public.organizations(id) on delete cascade,
 actor_id uuid references auth.users(id), action text not null, entity_type text not null, entity_id uuid,
 metadata jsonb not null default '{}', ip_hash text, created_at timestamptz not null default now()
);
create index audit_logs_org_date_idx on public.audit_logs(organization_id,created_at desc);

-- Membership checks are security-definer to avoid recursive RLS evaluation.
create function public.is_org_member(target uuid) returns boolean language sql stable security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
 select exists(select 1 from public.memberships m where m.organization_id=target and m.user_id=auth.uid()) $$;
create function public.has_org_role(target uuid, allowed public.member_role[]) returns boolean language sql stable security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
 select exists(select 1 from public.memberships m where m.organization_id=target and m.user_id=auth.uid() and m.role=any(allowed)) $$;
revoke all on function public.is_org_member(uuid) from public; grant execute on function public.is_org_member(uuid) to authenticated;
revoke all on function public.has_org_role(uuid,public.member_role[]) from public; grant execute on function public.has_org_role(uuid,public.member_role[]) to authenticated;

-- Create personal profile + default organization at verified account signup.
create function public.handle_new_user() returns trigger language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare org_id uuid; org_name text; base_slug text;
begin
 insert into public.profiles(id,full_name) values(new.id,coalesce(new.raw_user_meta_data->>'full_name','')) on conflict(id) do nothing;
 org_name := coalesce(nullif(trim(new.raw_user_meta_data->>'organization_name'),''), 'My workspace');
 base_slug := left(regexp_replace(lower(org_name), '[^a-z0-9]+', '-', 'g'), 70);
 insert into public.organizations(name,slug) values(org_name, trim(both '-' from base_slug)||'-'||substr(replace(new.id::text,'-',''),1,8)) returning id into org_id;
 insert into public.memberships(organization_id,user_id,role) values(org_id,new.id,'owner');
 return new;
end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

-- Approved snapshots and decision records cannot be edited or deleted.
create function public.prevent_approved_scope_mutation() returns trigger language plpgsql as $$
begin
 if exists(select 1 from public.scope_approvals a where a.scope_version_id=old.id and a.status='approved') then raise exception 'Approved scope versions are immutable'; end if;
 return case when tg_op='DELETE' then old else new end;
end $$;
create trigger immutable_approved_scope before update or delete on public.scope_versions for each row execute procedure public.prevent_approved_scope_mutation();
create function public.prevent_decision_mutation() returns trigger language plpgsql as $$ begin raise exception 'Approval decision records are immutable'; end $$;
create trigger immutable_scope_decision before update or delete on public.scope_approvals for each row execute procedure public.prevent_decision_mutation();
create trigger immutable_change_order_decision before update or delete on public.change_orders for each row when (old.status in ('approved','rejected','revoked')) execute procedure public.prevent_decision_mutation();

-- Enforce tenant equality at the database boundary.
create function public.check_project_client_tenant() returns trigger language plpgsql as $$
begin if not exists(select 1 from public.clients c where c.id=new.client_id and c.organization_id=new.organization_id) then raise exception 'Client and project must share an organization'; end if; return new; end $$;
create trigger project_client_tenant before insert or update of client_id,organization_id on public.projects for each row execute procedure public.check_project_client_tenant();

alter table public.organizations enable row level security;
alter table public.profiles enable row level security;
alter table public.memberships enable row level security;
alter table public.clients enable row level security;
alter table public.projects enable row level security;
alter table public.scope_documents enable row level security;
alter table public.scope_versions enable row level security;
alter table public.scope_approvals enable row level security;
alter table public.portal_tokens enable row level security;
alter table public.change_requests enable row level security;
alter table public.change_orders enable row level security;
alter table public.revision_events enable row level security;
alter table public.goodwill_entries enable row level security;
alter table public.project_tasks enable row level security;
alter table public.audit_logs enable row level security;

create policy "org members read organization" on public.organizations for select to authenticated using(public.is_org_member(id));
create policy "org admins update organization" on public.organizations for update to authenticated using(public.has_org_role(id,array['owner','admin']::public.member_role[])) with check(public.has_org_role(id,array['owner','admin']::public.member_role[]));
create policy "users read own profile" on public.profiles for select to authenticated using(id=auth.uid());
create policy "users update own profile" on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
create policy "members read membership" on public.memberships for select to authenticated using(public.is_org_member(organization_id));
create policy "admins manage memberships" on public.memberships for all to authenticated using(public.has_org_role(organization_id,array['owner','admin']::public.member_role[])) with check(public.has_org_role(organization_id,array['owner','admin']::public.member_role[]));
create policy "org members read clients" on public.clients for select to authenticated using(public.is_org_member(organization_id));
create policy "org staff create clients" on public.clients for insert to authenticated with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]) and created_by=auth.uid());
create policy "org staff update clients" on public.clients for update to authenticated using(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[])) with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]));
create policy "admins delete clients" on public.clients for delete to authenticated using(public.has_org_role(organization_id,array['owner','admin']::public.member_role[]));
create policy "org members read projects" on public.projects for select to authenticated using(public.is_org_member(organization_id));
create policy "org staff create projects" on public.projects for insert to authenticated with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]) and created_by=auth.uid());
create policy "org staff update projects" on public.projects for update to authenticated using(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[])) with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]));
create policy "admins delete projects" on public.projects for delete to authenticated using(public.has_org_role(organization_id,array['owner','admin']::public.member_role[]));

create policy "scope docs tenant read" on public.scope_documents for select to authenticated using(public.is_org_member(organization_id));
create policy "staff insert scope docs" on public.scope_documents for insert to authenticated with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]));
create policy "staff update scope docs" on public.scope_documents for update to authenticated using(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[])) with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]));
create policy "scope versions tenant read" on public.scope_versions for select to authenticated using(exists(select 1 from public.scope_documents d where d.id=scope_id and public.is_org_member(d.organization_id)));
create policy "staff insert scope versions" on public.scope_versions for insert to authenticated with check(exists(select 1 from public.scope_documents d where d.id=scope_id and public.has_org_role(d.organization_id,array['owner','admin','member']::public.member_role[])));
create policy "staff update scope versions" on public.scope_versions for update to authenticated using(exists(select 1 from public.scope_documents d where d.id=scope_id and public.has_org_role(d.organization_id,array['owner','admin','member']::public.member_role[]))) with check(exists(select 1 from public.scope_documents d where d.id=scope_id and public.has_org_role(d.organization_id,array['owner','admin','member']::public.member_role[])));
create policy "scope approvals tenant read" on public.scope_approvals for select to authenticated using(exists(select 1 from public.scope_versions v join public.scope_documents d on d.id=v.scope_id where v.id=scope_version_id and public.is_org_member(d.organization_id)));
create policy "staff read portal tokens" on public.portal_tokens for select to authenticated using(public.has_org_role((select p.organization_id from public.projects p where p.id=project_id),array['owner','admin','member']::public.member_role[]));
create policy "staff create portal tokens" on public.portal_tokens for insert to authenticated with check(public.has_org_role((select p.organization_id from public.projects p where p.id=project_id),array['owner','admin','member']::public.member_role[]));
create policy "requests tenant read" on public.change_requests for select to authenticated using(public.is_org_member(organization_id));
create policy "requests staff update" on public.change_requests for update to authenticated using(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[])) with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]));
create policy "staff create requests" on public.change_requests for insert to authenticated with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]));
create policy "orders tenant read" on public.change_orders for select to authenticated using(public.is_org_member(organization_id));
create policy "staff create orders" on public.change_orders for insert to authenticated with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]) and created_by=auth.uid());
create policy "staff decide orders" on public.change_orders for update to authenticated using(public.has_org_role(organization_id,array['owner','admin']::public.member_role[])) with check(public.has_org_role(organization_id,array['owner','admin']::public.member_role[]));
create policy "revision tenant read" on public.revision_events for select to authenticated using(public.is_org_member(organization_id));
create policy "revision staff write" on public.revision_events for insert to authenticated with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]) and recorded_by=auth.uid());
create policy "goodwill tenant read" on public.goodwill_entries for select to authenticated using(public.is_org_member(organization_id));
create policy "goodwill staff write" on public.goodwill_entries for insert to authenticated with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]) and recorded_by=auth.uid());
create policy "tasks tenant access" on public.project_tasks for all to authenticated using(public.is_org_member(organization_id)) with check(public.has_org_role(organization_id,array['owner','admin','member']::public.member_role[]));
create policy "audit tenant read" on public.audit_logs for select to authenticated using(public.has_org_role(organization_id,array['owner','admin']::public.member_role[]));
create policy "audit append" on public.audit_logs for insert to authenticated with check(public.is_org_member(organization_id) and actor_id=auth.uid());

-- Private bucket; keep uploads out of public storage. API validation should additionally inspect MIME and size.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('change-attachments','change-attachments',false,10485760,array['application/pdf','image/jpeg','image/png','image/webp']) on conflict(id) do nothing;
create policy "tenant users read scoped attachments" on storage.objects for select to authenticated using(bucket_id='change-attachments' and public.is_org_member(((storage.foldername(name))[1])::uuid));
create policy "tenant users upload scoped attachments" on storage.objects for insert to authenticated with check(bucket_id='change-attachments' and public.has_org_role(((storage.foldername(name))[1])::uuid,array['owner','admin','member']::public.member_role[]));
