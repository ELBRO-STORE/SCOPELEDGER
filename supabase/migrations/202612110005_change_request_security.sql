-- Restrict direct staff updates to workflow metadata. Request content and tenant
-- identity remain immutable after client submission.
revoke update on public.change_requests from authenticated;
grant update(status, reviewed_by, reviewed_at, updated_at) on public.change_requests to authenticated;

create or replace function public.guard_change_request_updates() returns trigger
language plpgsql set search_path=pg_catalog,public,extensions,pg_temp as $$
declare decision_order_id text := current_setting('scopeledger.change_order_decision',true);
begin
 if auth.uid() is null then return new; end if;

 if old.organization_id is distinct from new.organization_id
    or old.project_id is distinct from new.project_id
    or old.title is distinct from new.title
    or old.description is distinct from new.description
    or old.submitted_by is distinct from new.submitted_by
    or old.submitted_email is distinct from new.submitted_email
    or old.created_at is distinct from new.created_at then
   raise exception 'Submitted change request details are immutable';
 end if;

 if old.status is not distinct from new.status
    and (old.reviewed_by is distinct from new.reviewed_by or old.reviewed_at is distinct from new.reviewed_at) then
   raise exception 'Review metadata can only change with a status transition';
 end if;

 if old.status is distinct from new.status then
   if decision_order_id is not null and exists (
     select 1 from public.change_orders o
      where o.id::text=decision_order_id and o.request_id=old.id
        and o.status::text=new.status and o.decision_hash is not null
   ) then
     return new;
   end if;

   if new.reviewed_by is distinct from auth.uid() then
     raise exception 'Request review must be attributed to the current user';
   end if;
   if old.status='submitted' and new.status in ('in_review','rejected','withdrawn') then
     return new;
   end if;
   if old.status in ('submitted','in_review') and new.status='quoted'
      and exists(select 1 from public.change_orders o where o.request_id=old.id and o.status='pending') then
     return new;
   end if;
   raise exception 'Invalid change request status transition';
 end if;
 return new;
end $$;
revoke all on function public.guard_change_request_updates() from public, authenticated;
create trigger guard_change_request_updates before update on public.change_requests
 for each row execute procedure public.guard_change_request_updates();

-- Replace both decision routines so the evidence digest binds every displayed
-- change-order term, including the free-text scope and boundaries in details.
create or replace function public.decide_change_order(target_order uuid, approve boolean) returns uuid
language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare current_order public.change_orders%rowtype; actor uuid := auth.uid(); result_hash text;
begin
 if actor is null then raise exception 'Authentication required'; end if;
 select * into current_order from public.change_orders where id=target_order for update;
 if current_order.id is null then raise exception 'Change order not found'; end if;
 if not public.has_org_role(current_order.organization_id,array['owner','admin']::public.member_role[]) then raise exception 'Insufficient permission'; end if;
 if current_order.status <> 'pending' then raise exception 'Decision already recorded'; end if;
 result_hash := encode(digest(jsonb_build_object('order_id',current_order.id,'request_id',current_order.request_id,'price',current_order.price,'estimated_hours',current_order.estimated_hours,'deadline_impact_days',current_order.deadline_impact_days,'details',current_order.details,'decision',approve,'actor',actor,'decided_at',clock_timestamp())::text,'sha256'),'hex');
 perform set_config('scopeledger.change_order_decision',current_order.id::text,true);
 update public.change_orders set status=case when approve then 'approved'::public.decision_status else 'rejected'::public.decision_status end, decision_by=actor, decided_at=now(), decision_hash=result_hash where id=target_order;
 update public.change_requests set status=case when approve then 'approved'::public.request_status else 'rejected'::public.request_status end, reviewed_by=actor, reviewed_at=now(), updated_at=now() where id=current_order.request_id;
 insert into public.audit_logs(organization_id,actor_id,action,entity_type,entity_id,metadata) values(current_order.organization_id,actor,case when approve then 'change_order.approved' else 'change_order.rejected' end,'change_order',target_order,jsonb_build_object('decision_hash',result_hash,'price',current_order.price));
 return target_order;
end $$;
revoke all on function public.decide_change_order(uuid,boolean) from public;
grant execute on function public.decide_change_order(uuid,boolean) to authenticated;

create or replace function public.decide_portal_change_order(token_digest text, target_order uuid, signer text, signer_mail text, approve boolean) returns uuid
language plpgsql security definer set search_path=pg_catalog,public,extensions,pg_temp as $$
declare target public.change_orders%rowtype; invite_email text; result_hash text;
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
