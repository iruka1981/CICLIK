alter table auth.users add column email text,add column raw_user_meta_data jsonb default '{}',add column banned_until timestamptz,add column created_at timestamptz default now();
insert into auth.users(id,email,raw_user_meta_data) select user_id,case when role='operator' then 'helper@helpers.ciclik.invalid' else user_id::text||'@example.invalid' end,jsonb_build_object('nombre',case when role='member' then 'Maria Prueba' else role end) from public.ciclik_users;
alter table public.ciclik_transactions add primary key(id),add column transaction_type text,add column description text,add column created_by uuid,add column created_at timestamptz default now();
create view public.ciclik_balances as select user_id,sum(amount) balance from public.ciclik_transactions group by user_id;
create table public.ciclik_wallets(user_id uuid primary key);
insert into public.ciclik_wallets select user_id from public.ciclik_users;
create table public.member_profiles(user_id uuid primary key,contribution_types text[],contribution_notes text,interest_types text[],interest_notes text);
insert into public.member_profiles values('00000000-0000-0000-0000-000000000003',array['roba'],'nota privada',array['tallers'],'preferencia privada');
create function public.ciclik_is_admin() returns boolean language sql stable security definer set search_path='' as $$select exists(select 1 from public.ciclik_users where user_id=auth.uid() and role='admin')$$;
