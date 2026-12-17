create role anon;create role authenticated;create role service_role;
create schema auth;
create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
create table auth.users(id uuid primary key);
create table public.ciclik_users(user_id uuid primary key,role text not null);
insert into public.ciclik_users values
 ('00000000-0000-0000-0000-000000000001','admin'),
 ('00000000-0000-0000-0000-000000000002','operator'),
 ('00000000-0000-0000-0000-000000000003','member'),
 ('00000000-0000-0000-0000-000000000004','operator');
grant usage on schema auth to authenticated;
grant select on public.ciclik_users to authenticated;
-- Un libro de Cicliks vacío permite demostrar que la caja no lo toca.
create table public.ciclik_transactions(id bigint generated always as identity,user_id uuid,amount integer);
