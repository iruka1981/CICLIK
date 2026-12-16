do $$begin if not exists(select 1 from pg_roles where rolname='anon') then create role anon;end if; if not exists(select 1 from pg_roles where rolname='authenticated') then create role authenticated;end if;end$$;
create schema auth;
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
create table public.ciclik_transactions(id bigint generated always as identity primary key,user_id uuid not null,amount integer not null,description text,transaction_type text not null default 'adjustment',created_by uuid,created_at timestamptz default now());
alter table public.ciclik_transactions enable row level security;
grant usage on schema auth to authenticated;
grant select on public.ciclik_transactions to authenticated;
create policy own_transactions on public.ciclik_transactions for select to authenticated using(user_id=auth.uid());
-- Una bienvenida anterior a la instalación conserva su saldo y su disponibilidad.
insert into public.ciclik_transactions(user_id,amount,description,transaction_type) values('00000000-0000-0000-0000-000000000001',30,'Benvinguda a Ciclik','welcome');
