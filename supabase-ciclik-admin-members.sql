-- Administración de fichas y recompensa fija por colaboración. Sin modificar saldos anteriores.
begin;
set local lock_timeout='5s';
create schema if not exists ciclik_private;
create table if not exists ciclik_private.member_access_audit (
 id uuid primary key default gen_random_uuid(), actor_id uuid not null,
 subject_id uuid not null, action text not null check(action='profile_read'),
 created_at timestamptz not null default now()
);
create index if not exists member_access_audit_time_idx on ciclik_private.member_access_audit(created_at);
create table if not exists ciclik_private.collaboration_rewards (
 id uuid primary key default gen_random_uuid(), user_id uuid not null,
 collaboration_day date not null, created_by uuid not null, request_id uuid not null,
 description text not null check(length(description) between 3 and 160),
 transaction_id bigint not null unique references public.ciclik_transactions(id),
 created_at timestamptz not null default now(),
 unique(user_id,collaboration_day),unique(created_by,request_id)
);
alter table ciclik_private.member_access_audit enable row level security;
alter table ciclik_private.collaboration_rewards enable row level security;
revoke all on ciclik_private.member_access_audit,ciclik_private.collaboration_rewards from public,anon,authenticated;

create or replace function public.ciclik_admin_members(p_search text default null,p_limit integer default 25,p_offset integer default 0)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v_search text:=lower(btrim(coalesce(p_search,'')));
begin
 if auth.uid() is null or not public.ciclik_is_admin() then raise exception 'ciclik_not_admin' using errcode='42501';end if;
 if length(v_search)>200 then raise exception 'ciclik_invalid_search';end if;
 return (select coalesce(jsonb_agg(to_jsonb(s) order by s.created_at desc,s.user_id),'[]'::jsonb) from (
  select u.id user_id,coalesce(nullif(btrim(u.raw_user_meta_data->>'nombre'),''),nullif(btrim(u.raw_user_meta_data->>'full_name'),''),nullif(btrim(u.raw_user_meta_data->>'name'),'')) display_name,
   case when h.user_id is not null then null else u.email::text end email,
   cu.role,coalesce(b.balance,0)::numeric balance,u.created_at,h.user_id is not null is_helper,
   (u.banned_until is not null and u.banned_until>now()) is_blocked
  from auth.users u join public.ciclik_users cu on cu.user_id=u.id
  left join public.ciclik_balances b on b.user_id=u.id
  left join public.ciclik_helper_accounts h on h.user_id=u.id
  where v_search='' or strpos(lower(coalesce(u.email,'')),v_search)>0
   or strpos(lower(coalesce(u.raw_user_meta_data->>'nombre',u.raw_user_meta_data->>'full_name',u.raw_user_meta_data->>'name','')),v_search)>0
  order by u.created_at desc,u.id limit least(greatest(coalesce(p_limit,25),1),50) offset greatest(coalesce(p_offset,0),0)
 )s);
end$$;

create or replace function public.ciclik_admin_member_detail(p_user_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_result jsonb;
begin
 if auth.uid() is null or not public.ciclik_is_admin() then raise exception 'ciclik_not_admin' using errcode='42501';end if;
 select jsonb_build_object('user_id',u.id,'display_name',coalesce(u.raw_user_meta_data->>'nombre',u.raw_user_meta_data->>'full_name',u.raw_user_meta_data->>'name'),
  'email',case when h.user_id is not null then null else u.email end,'role',cu.role,'created_at',u.created_at,
  'balance',coalesce(b.balance,0),'is_helper',h.user_id is not null,'is_blocked',u.banned_until is not null and u.banned_until>now(),
  'profile',case when mp.user_id is null then null else jsonb_build_object('contribution_types',mp.contribution_types,'contribution_notes',mp.contribution_notes,'interest_types',mp.interest_types,'interest_notes',mp.interest_notes) end,
  'movements',(select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc,x.id desc),'[]'::jsonb) from (select t.id,t.amount,t.transaction_type,t.description,t.created_at from public.ciclik_transactions t where t.user_id=u.id order by t.created_at desc,t.id desc limit 50)x),
  'rewards',(select coalesce(jsonb_agg(jsonb_build_object('collaboration_day',r.collaboration_day,'description',r.description) order by r.collaboration_day desc),'[]'::jsonb) from ciclik_private.collaboration_rewards r where r.user_id=u.id))
 into v_result from auth.users u join public.ciclik_users cu on cu.user_id=u.id
 left join public.ciclik_balances b on b.user_id=u.id
 left join public.member_profiles mp on mp.user_id=u.id
 left join public.ciclik_helper_accounts h on h.user_id=u.id where u.id=p_user_id;
 if v_result is null then raise exception 'ciclik_member_not_found';end if;
 -- Solo referencias y fecha: no duplicamos nombres, correos, preferencias o contraseñas.
 delete from ciclik_private.member_access_audit where created_at<statement_timestamp()-interval '90 days';
 insert into ciclik_private.member_access_audit(actor_id,subject_id,action) values(auth.uid(),p_user_id,'profile_read');
 return v_result;
end$$;

create or replace function public.ciclik_admin_reward_collaboration(p_user_id uuid,p_day date,p_description text,p_request_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_actor uuid:=auth.uid();v_previous ciclik_private.collaboration_rewards%rowtype;v_id uuid;v_transaction bigint;v_reason text:=btrim(p_description);
begin
 if v_actor is null or not public.ciclik_is_admin() then raise exception 'ciclik_not_admin' using errcode='42501';end if;
 if p_user_id is null or p_day is null or p_request_id is null or v_reason is null or length(v_reason) not between 3 and 160 then raise exception 'ciclik_invalid_collaboration';end if;
 if p_day>(statement_timestamp() at time zone 'Europe/Madrid')::date then raise exception 'ciclik_future_collaboration';end if;
 perform pg_advisory_xact_lock(hashtextextended('ciclik_reward_request:'||v_actor::text||':'||p_request_id::text,0));
 select * into v_previous from ciclik_private.collaboration_rewards where created_by=v_actor and request_id=p_request_id;
 if found then
  if v_previous.user_id is distinct from p_user_id or v_previous.collaboration_day is distinct from p_day or v_previous.description is distinct from v_reason then raise exception 'ciclik_request_mismatch';end if;
  return jsonb_build_object('id',v_previous.id,'amount',90,'already_awarded',true);
 end if;
 -- Una recompensa por persona y jornada; protege también frente a dos administradores simultáneos.
 perform pg_advisory_xact_lock(hashtextextended('ciclik_reward_day:'||p_user_id::text||':'||p_day::text,0));
 select * into v_previous from ciclik_private.collaboration_rewards where user_id=p_user_id and collaboration_day=p_day;
 if found then return jsonb_build_object('id',v_previous.id,'amount',90,'already_awarded',true);end if;
 if not exists(select 1 from public.ciclik_users cu join auth.users u on u.id=cu.user_id join public.ciclik_wallets w on w.user_id=cu.user_id where cu.user_id=p_user_id and (u.banned_until is null or u.banned_until<=now())) then raise exception 'ciclik_member_not_found';end if;
 if exists(select 1 from public.ciclik_helper_accounts where user_id=p_user_id) then raise exception 'ciclik_personal_account_required';end if;
 perform pg_advisory_xact_lock(hashtextextended('ciclik_wallet:'||p_user_id::text,0));
 insert into public.ciclik_transactions(user_id,amount,transaction_type,description,created_by)
 values(p_user_id,90,'adjustment','Col·laboració CICLIK · '||p_day::text||' · '||v_reason,v_actor) returning id into v_transaction;
 insert into ciclik_private.collaboration_rewards(user_id,collaboration_day,created_by,request_id,description,transaction_id)
 values(p_user_id,p_day,v_actor,p_request_id,v_reason,v_transaction) returning id into v_id;
 return jsonb_build_object('id',v_id,'amount',90,'already_awarded',false);
end$$;
revoke all on function public.ciclik_admin_members(text,integer,integer) from public,anon;
revoke all on function public.ciclik_admin_member_detail(uuid) from public,anon;
revoke all on function public.ciclik_admin_reward_collaboration(uuid,date,text,uuid) from public,anon;
grant execute on function public.ciclik_admin_members(text,integer,integer),public.ciclik_admin_member_detail(uuid),public.ciclik_admin_reward_collaboration(uuid,date,text,uuid) to authenticated;

-- Directorio mínimo para seleccionar quién atiende: nunca devuelve correos, saldos o perfiles.
create table if not exists ciclik_private.helper_attendance (
 id uuid primary key default gen_random_uuid(),helper_user_id uuid not null,person_user_id uuid not null,
 created_at timestamptz not null default now()
);
create index if not exists helper_attendance_time_idx on ciclik_private.helper_attendance(created_at);
alter table ciclik_private.helper_attendance enable row level security;
revoke all on ciclik_private.helper_attendance from public,anon,authenticated;
create or replace function public.ciclik_staff_people(p_search text default null,p_user_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare v_search text:=lower(btrim(coalesce(p_search,'')));
begin
 perform ciclik_private.euro_staff_role();
 if p_user_id is null and length(v_search)<2 then return '[]'::jsonb;end if;
 if length(v_search)>100 then raise exception 'ciclik_invalid_search';end if;
 return (select coalesce(jsonb_agg(to_jsonb(s) order by s.display_name,s.user_id),'[]'::jsonb) from (
  select u.id user_id,coalesce(nullif(btrim(u.raw_user_meta_data->>'nombre'),''),nullif(btrim(u.raw_user_meta_data->>'full_name'),''),nullif(btrim(u.raw_user_meta_data->>'name'),''),'Membre') display_name
  from auth.users u join public.ciclik_users cu on cu.user_id=u.id
  where not exists(select 1 from public.ciclik_helper_accounts h where h.user_id=u.id)
    and (u.banned_until is null or u.banned_until<=now())
    and ((p_user_id is not null and u.id=p_user_id) or (p_user_id is null and strpos(lower(coalesce(u.raw_user_meta_data->>'nombre',u.raw_user_meta_data->>'full_name',u.raw_user_meta_data->>'name','')),v_search)>0))
  order by display_name,u.id limit 20
 )s);
end$$;
create or replace function public.ciclik_helper_select_person(p_user_id uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_person jsonb;v_id uuid;
begin
 perform ciclik_private.euro_staff_role();
 v_person:=public.ciclik_staff_people(null,p_user_id)->0;
 if v_person is null then raise exception 'ciclik_member_not_found';end if;
 delete from ciclik_private.helper_attendance where created_at<statement_timestamp()-interval '90 days';
 insert into ciclik_private.helper_attendance(helper_user_id,person_user_id) values(auth.uid(),p_user_id) returning id into v_id;
 return v_person||jsonb_build_object('selection_id',v_id);
end$$;
revoke all on function public.ciclik_staff_people(text,uuid),public.ciclik_helper_select_person(uuid) from public,anon;
grant execute on function public.ciclik_staff_people(text,uuid),public.ciclik_helper_select_person(uuid) to authenticated;
notify pgrst,'reload schema';
commit;
