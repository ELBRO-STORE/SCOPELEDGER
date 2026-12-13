-- Make approval transitions atomic and compute decision evidence in the database.
create function public.decide_change_order(target_order uuid, approve boolean) returns uuid
language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare current_order public.change_orders%rowtype; actor uuid := auth.uid(); result_hash text;
begin
 if actor is null then raise exception 'Authentication required'; end if;
 select * into current_order from public.change_orders where id=target_order for update;
 if current_order.id is null then raise exception 'Change order not found'; end if;
 if not public.has_org_role(current_order.organization_id,array['owner','admin']::public.member_role[]) then raise exception 'Insufficient permission'; end if;
 if current_order.status <> 'pending' then raise exception 'Decision already recorded'; end if;
 result_hash := encode(digest(jsonb_build_object('order_id',current_order.id,'request_id',current_order.request_id,'price',current_order.price,'estimated_hours',current_order.estimated_hours,'deadline_impact_days',current_order.deadline_impact_days,'details',current_order.details,'decision',approve,'actor',actor,'decided_at',clock_timestamp())::text, 'sha256'),'hex');
 perform set_config('scopeledger.change_order_decision',current_order.id::text,true);
 update public.change_orders set status=case when approve then 'approved'::public.decision_status else 'rejected'::public.decision_status end, decision_by=actor, decided_at=now(), decision_hash=result_hash where id=target_order;
 update public.change_requests set status=case when approve then 'approved'::public.request_status else 'rejected'::public.request_status end, reviewed_by=actor, reviewed_at=now(), updated_at=now() where id=current_order.request_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata) values(current_order.organization_id,actor,case when approve then 'change_order.approved' else 'change_order.rejected' end,'change_order',target_order,jsonb_build_object('decision_hash',result_hash,'price',current_order.price));
 return target_order;
end $$;
revoke all on function public.decide_change_order(uuid,boolean) from public;
grant execute on function public.decide_change_order(uuid,boolean) to authenticated;

create function public.create_scope_version(target_project uuid, scope_title text, scope_summary text, scope_deliverables jsonb, scope_exclusions jsonb, scope_milestones jsonb, revisions integer, terms text) returns uuid
language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare target_org uuid; document_id uuid; next_version integer; actor uuid:=auth.uid(); version_id uuid;
begin
 if actor is null then raise exception 'Authentication required'; end if;
 select organization_id into target_org from public.projects where id=target_project for update;
 if target_org is null or not public.has_org_role(target_org,array['owner','admin','member']::public.member_role[]) then raise exception 'Insufficient permission'; end if;
 if length(trim(scope_title)) not between 1 and 160 or length(scope_summary)>5000 or revisions not between 0 and 100 or jsonb_typeof(scope_deliverables)<>'array' or jsonb_typeof(scope_exclusions)<>'array' or jsonb_typeof(scope_milestones)<>'array' then raise exception 'Scope fields are invalid'; end if;
 select id,current_version into document_id,next_version from public.scope_documents where project_id=target_project for update;
 if document_id is null then insert into public.scope_documents(project_id,organization_id,current_version,created_by) values(target_project,target_org,0,actor) returning id,current_version into document_id,next_version; end if;
 next_version:=next_version+1;
 insert into public.scope_versions(scope_id,version,title,summary,deliverables,exclusions,milestones,included_revisions,payment_terms,created_by) values(document_id,next_version,trim(scope_title),scope_summary,scope_deliverables,scope_exclusions,scope_milestones,revisions,terms,actor) returning id into version_id;
 update public.scope_documents set current_version=next_version where id=document_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata) values(target_org,actor,'scope.version_created','scope_version',version_id,jsonb_build_object('version',next_version));
 return version_id;
end $$;
revoke all on function public.create_scope_version(uuid,text,text,jsonb,jsonb,jsonb,integer,text) from public;
grant execute on function public.create_scope_version(uuid,text,text,jsonb,jsonb,jsonb,integer,text) to authenticated;

-- Token based client portal: expose only the current scope for a live invitation.
create function public.get_portal_scope(token_digest text) returns jsonb
language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare result jsonb;
begin
 select jsonb_build_object('project_id',p.id,'organization_id',p.organization_id,'project_name',p.name,'client_name',c.name,'project_budget',p.budget,'currency',p.currency,'invited_email',t.invited_email,'expires_at',t.expires_at,
   'scope',jsonb_build_object('version',v.version,'id',v.id,'title',v.title,'summary',v.summary,'deliverables',v.deliverables,'exclusions',v.exclusions,'milestones',v.milestones,'included_revisions',v.included_revisions,'payment_terms',v.payment_terms),
   'approval', (select jsonb_build_object('signer_name',a.signer_name,'decided_at',a.decided_at) from public.scope_approvals a where a.scope_version_id=v.id and a.status='approved' limit 1),
   'change_orders',(select coalesce(jsonb_agg(jsonb_build_object('id',o.id,'title',r.title,'price',o.price,'estimated_hours',o.estimated_hours,'deadline_impact_days',o.deadline_impact_days,'details',o.details,'status',o.status,'decided_at',o.decided_at) order by o.created_at desc),'[]'::jsonb) from public.change_orders o join public.change_requests r on r.id=o.request_id where r.project_id=p.id))
 into result from public.portal_tokens t join public.projects p on p.id=t.project_id join public.clients c on c.id=p.client_id
 join public.scope_documents d on d.project_id=p.id join public.scope_versions v on v.scope_id=d.id and v.version=d.current_version
 where t.token_hash=token_digest and t.revoked_at is null and t.expires_at>now();
 return result;
end $$;
create function public.approve_portal_scope(token_digest text, signer text, signer_mail text) returns uuid
language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare v public.scope_versions%rowtype; approval_id uuid; evidence text; invited text;
begin
 if length(trim(signer)) not between 1 and 120 or length(trim(signer_mail)) not between 3 and 254 or lower(signer_mail) !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then raise exception 'Valid signer name and email required'; end if;
 select t.invited_email into invited from public.portal_tokens t join public.scope_documents d on d.project_id=t.project_id where t.token_hash=token_digest and t.revoked_at is null and t.expires_at>now() for update of t;
 if not found then raise exception 'Invitation is invalid or expired'; end if;
 select sv.* into v from public.portal_tokens t join public.scope_documents d on d.project_id=t.project_id join public.scope_versions sv on sv.scope_id=d.id and sv.version=d.current_version where t.token_hash=token_digest and t.revoked_at is null and t.expires_at>now() for update of sv;
 if v.id is null then raise exception 'Invitation is invalid or expired'; end if;
 if invited is not null and lower(invited)<>lower(signer_mail) then raise exception 'Signer email does not match invitation'; end if;
 if exists(select 1 from public.scope_approvals where scope_version_id=v.id and status='approved') then raise exception 'Scope already approved'; end if;
 evidence:=encode(digest(concat_ws('|',v.id::text,v.version::text,v.title,v.summary,v.deliverables::text,v.exclusions::text,trim(signer),lower(signer_mail),clock_timestamp()::text),'sha256'),'hex');
 insert into public.scope_approvals(scope_version_id,status,signer_name,signer_email,decision_hash) values(v.id,'approved',trim(signer),lower(signer_mail),evidence) returning id into approval_id;
 insert into public.audit_logs(organization_id,action,entity_type,entity_id,metadata) select p.organization_id,'scope.approved','scope_version',v.id,jsonb_build_object('decision_hash',evidence,'signer',trim(signer),'via','client_portal') from public.projects p join public.scope_documents d on d.project_id=p.id where d.id=v.scope_id;
 return approval_id;
end $$;
revoke all on function public.get_portal_scope(text) from public;
grant execute on function public.get_portal_scope(text) to anon,authenticated;
revoke all on function public.approve_portal_scope(text,text,text) from public;
grant execute on function public.approve_portal_scope(text,text,text) to anon,authenticated;

create function public.decide_portal_change_order(token_digest text, target_order uuid, signer text, signer_mail text, approve boolean) returns uuid
language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare target public.change_orders%rowtype; invite_email text; result_hash text; result_id uuid;
begin
 if length(trim(signer)) not between 1 and 120 then raise exception 'Valid signer required'; end if;
 if length(signer_mail) not between 3 and 254 or lower(signer_mail) !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then raise exception 'Valid signer email required'; end if;
 select t.invited_email into invite_email from public.portal_tokens t join public.projects p on p.id=t.project_id join public.change_requests r on r.project_id=p.id join public.change_orders o on o.request_id=r.id where t.token_hash=token_digest and t.revoked_at is null and t.expires_at>now() and o.id=target_order for update of t,o;
 if not found then raise exception 'Invitation or change order is invalid'; end if;
 select o.* into target from public.portal_tokens t join public.projects p on p.id=t.project_id join public.change_requests r on r.project_id=p.id join public.change_orders o on o.request_id=r.id where t.token_hash=token_digest and t.revoked_at is null and t.expires_at>now() and o.id=target_order;
 if target.id is null then raise exception 'Invitation or change order is invalid'; end if;
 if invite_email is not null and lower(invite_email)<>lower(signer_mail) then raise exception 'Signer email does not match invitation'; end if;
 if target.status<>'pending' then raise exception 'Change order already has a decision'; end if;
 result_hash:=encode(digest(jsonb_build_object('order_id',target.id,'request_id',target.request_id,'price',target.price,'estimated_hours',target.estimated_hours,'deadline_impact_days',target.deadline_impact_days,'details',target.details,'decision',approve,'signer',trim(signer),'signer_email',lower(signer_mail),'decided_at',clock_timestamp())::text,'sha256'),'hex');
 perform set_config('scopeledger.change_order_decision',target.id::text,true);
 update public.change_orders set status=case when approve then 'approved'::public.decision_status else 'rejected'::public.decision_status end,decided_at=now(),decision_hash=result_hash where id=target.id;
 update public.change_requests set status=case when approve then 'approved'::public.request_status else 'rejected'::public.request_status end,reviewed_at=now(),updated_at=now() where id=target.request_id;
 insert into public.audit_logs(organization_id,action,entity_type,entity_id,metadata) values(target.organization_id,case when approve then 'change_order.approved' else 'change_order.rejected' end,'change_order',target.id,jsonb_build_object('decision_hash',result_hash,'signer',trim(signer),'via','client_portal'));
 return target.id;
end $$;
revoke all on function public.decide_portal_change_order(text,uuid,text,text,boolean) from public;
grant execute on function public.decide_portal_change_order(text,uuid,text,text,boolean) to anon,authenticated;

create function public.submit_portal_change_request(token_digest text, request_title text, request_description text, submitter_email text) returns uuid
language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare target_project uuid; target_org uuid; invite_email text; request_id uuid;
begin
 select p.id,p.organization_id,t.invited_email into target_project,target_org,invite_email from public.portal_tokens t join public.projects p on p.id=t.project_id where t.token_hash=token_digest and t.revoked_at is null and t.expires_at>now();
 if target_project is null then raise exception 'Invitation is invalid or expired'; end if;
 if invite_email is not null and lower(invite_email)<>lower(submitter_email) then raise exception 'Submitter email does not match invitation'; end if;
 if length(trim(request_title)) not between 1 and 160 or length(trim(request_description)) not between 1 and 5000 or submitter_email is null or length(submitter_email) not between 3 and 254 or lower(submitter_email) !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' then raise exception 'Request details are invalid'; end if;
 insert into public.change_requests(organization_id,project_id,title,description,submitted_email) values(target_org,target_project,trim(request_title),trim(request_description),lower(submitter_email)) returning id into request_id;
 insert into public.audit_logs(organization_id,action,entity_type,entity_id,metadata) values(target_org,'change_request.submitted','change_request',request_id,jsonb_build_object('via','client_portal'));
 return request_id;
end $$;
revoke all on function public.submit_portal_change_request(text,text,text,text) from public;
grant execute on function public.submit_portal_change_request(text,text,text,text) to anon,authenticated;

create function public.revoke_portal_invitation(invitation_id uuid) returns void language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare target_org uuid;
begin
 select p.organization_id into target_org from public.portal_tokens t join public.projects p on p.id=t.project_id where t.id=invitation_id;
 if target_org is null or not public.has_org_role(target_org,array['owner','admin']::public.member_role[]) then raise exception 'Insufficient permission'; end if;
 update public.portal_tokens set revoked_at=coalesce(revoked_at,now()) where id=invitation_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id) values(target_org,auth.uid(),'portal.invite_revoked','portal_token',invitation_id);
end $$;
revoke all on function public.revoke_portal_invitation(uuid) from public;
grant execute on function public.revoke_portal_invitation(uuid) to authenticated;
