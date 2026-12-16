create table auth.users(id uuid primary key);
create table public.ciclik_users(user_id uuid primary key,role text);
create table public.ciclik_wallets(user_id uuid primary key);
