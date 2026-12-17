-- Caja en euros: tablas nuevas e independientes. No escribe saldos ni movimientos Ciclik.
begin;
set local lock_timeout='5s';
create schema if not exists ciclik_private;
create table if not exists ciclik_private.euro_catalog (
 id text primary key, name_ca text not null, name_es text not null,
 price_cents integer not null check(price_cents>0), max_cents integer not null,
 sort_order integer not null, check(max_cents>=price_cents)
);
insert into ciclik_private.euro_catalog values
 ('small','Petits accessoris','Pequeños accesorios',100,100,1),
 ('accessories','Complements bàsics','Complementos básicos',300,300,2),
 ('tops','Samarretes, tops i shorts','Camisetas, tops y shorts',500,500,3),
 ('trousers','Pantalons i faldilles','Pantalones y faldas',1000,1000,4),
 ('shirts','Camises i vestits de diari','Camisas y vestidos de diario',1000,1000,5),
 ('shoes','Calçat bàsic','Calzado básico',1000,1000,6),
 ('knitwear','Jerseis i dessuadores','Jerséis y sudaderas',1200,1200,7),
 ('jackets','Jaquetes','Chaquetas',1800,1800,8),
 ('ceremony','Vestits de cerimònia','Vestidos de ceremonia',2500,2500,9),
 ('coats','Abrics i anoracs','Abrigos y anoraks',3000,3000,10),
 ('leather','Bosses de pell de qualitat','Bolsos de piel de calidad',1500,2500,11),
 ('special_shoes','Calçat de qualitat i botes','Calzado de calidad y botas',1500,2500,12)
on conflict(id) do nothing;
create table if not exists ciclik_private.euro_sales (
 id uuid primary key default gen_random_uuid(), created_by uuid not null,
 request_id uuid not null, created_at timestamptz not null default now(),
 sale_day date not null, payment_method text not null check(payment_method in ('bizum','cash')),
 total_cents integer not null check(total_cents>0), item_count integer not null check(item_count>0),
 items jsonb not null, request_items jsonb not null,
 voided_at timestamptz, voided_by uuid, void_reason text,
 unique(created_by,request_id)
);
create index if not exists euro_sales_day_idx on ciclik_private.euro_sales(sale_day,created_at desc);
alter table ciclik_private.euro_catalog enable row level security;
alter table ciclik_private.euro_sales enable row level security;
revoke all on ciclik_private.euro_catalog,ciclik_private.euro_sales from public,anon,authenticated;

-- Private operations enforce auth.uid and the trusted database role on EVERY call.
create or replace function ciclik_private.euro_staff_role()
returns text language plpgsql stable security definer set search_path='' as $$
declare v_role text;
begin
 select role into v_role from public.ciclik_users where user_id=auth.uid();
 if auth.uid() is null or v_role is null or v_role not in ('admin','operator') then
  raise exception 'ciclik_staff_required' using errcode='42501';
 end if;
 return v_role;
end$$;
revoke all on function ciclik_private.euro_staff_role() from public,anon,authenticated;

create or replace function public.ciclik_euro_catalog()
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ciclik_private.euro_staff_role();
 return (select coalesce(jsonb_agg(to_jsonb(c) order by sort_order),'[]'::jsonb) from ciclik_private.euro_catalog c);
end$$;

create or replace function public.ciclik_record_euro_sale(p_request_id uuid,p_payment_method text,p_items jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 v_uid uuid:=auth.uid(); v_existing ciclik_private.euro_sales%rowtype;
 v_line jsonb; v_cat ciclik_private.euro_catalog%rowtype;
 v_qty integer; v_price integer; v_total integer:=0; v_count integer:=0;
 v_snapshot jsonb:='[]'; v_id uuid; v_created timestamptz:=statement_timestamp();
begin
 perform ciclik_private.euro_staff_role();
 if p_request_id is null or p_payment_method is null or p_payment_method not in ('bizum','cash') then raise exception 'ciclik_invalid_sale';end if;
 if p_items is null or jsonb_typeof(p_items)<>'array' then raise exception 'ciclik_invalid_items';end if;
 if jsonb_array_length(p_items) not between 1 and 50 then raise exception 'ciclik_invalid_items';end if;
 -- A UUID is generated independently per cart/device. Retries reuse it, never a shared counter.
 perform pg_advisory_xact_lock(hashtextextended('ciclik_euro:'||v_uid::text||':'||p_request_id::text,0));
 select * into v_existing from ciclik_private.euro_sales where created_by=v_uid and request_id=p_request_id;
 if found then
  if v_existing.payment_method is distinct from p_payment_method or v_existing.request_items is distinct from p_items then raise exception 'ciclik_request_mismatch';end if;
  return jsonb_build_object('id',v_existing.id,'total_cents',v_existing.total_cents,'already_processed',true);
 end if;
 for v_line in select value from jsonb_array_elements(p_items) loop
  if coalesce(v_line->>'quantity','') !~ '^[0-9]{1,2}$' then raise exception 'ciclik_invalid_quantity';end if;
  v_qty:=(v_line->>'quantity')::integer;
  if v_qty not between 1 and 99 then raise exception 'ciclik_invalid_quantity';end if;
  select * into v_cat from ciclik_private.euro_catalog where id=v_line->>'category_id';
  if not found then raise exception 'ciclik_invalid_category';end if;
  if v_cat.price_cents=v_cat.max_cents then
   v_price:=v_cat.price_cents;
   if v_line ? 'unit_cents' and (v_line->>'unit_cents') is distinct from v_price::text then raise exception 'ciclik_invalid_price';end if;
  else
   if coalesce(v_line->>'unit_cents','') !~ '^[0-9]{1,4}$' then raise exception 'ciclik_invalid_price';end if;
   v_price:=(v_line->>'unit_cents')::integer;
   if v_price not between v_cat.price_cents and v_cat.max_cents then raise exception 'ciclik_invalid_price';end if;
  end if;
  v_total:=v_total+v_qty*v_price;v_count:=v_count+v_qty;
  v_snapshot:=v_snapshot||jsonb_build_array(jsonb_build_object('category_id',v_cat.id,'name_ca',v_cat.name_ca,'name_es',v_cat.name_es,'quantity',v_qty,'unit_cents',v_price));
 end loop;
 insert into ciclik_private.euro_sales(created_by,request_id,sale_day,payment_method,total_cents,item_count,items,request_items,created_at)
 values(v_uid,p_request_id,(v_created at time zone 'Europe/Madrid')::date,p_payment_method,v_total,v_count,v_snapshot,p_items,v_created)
 returning id into v_id;
 return jsonb_build_object('id',v_id,'total_cents',v_total,'already_processed',false);
end$$;

create or replace function public.ciclik_euro_day(p_day date)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ciclik_private.euro_staff_role();
 if p_day is null then raise exception 'ciclik_invalid_day';end if;
 return jsonb_build_object('day',p_day,'summary',(
  select jsonb_build_object('total_cents',coalesce(sum(total_cents) filter(where voided_at is null),0),
   'bizum_cents',coalesce(sum(total_cents) filter(where voided_at is null and payment_method='bizum'),0),
   'cash_cents',coalesce(sum(total_cents) filter(where voided_at is null and payment_method='cash'),0),
   'sales',count(*) filter(where voided_at is null),'items',coalesce(sum(item_count) filter(where voided_at is null),0),
   'voided',count(*) filter(where voided_at is not null)) from ciclik_private.euro_sales where sale_day=p_day),
  'sales',(select coalesce(jsonb_agg(to_jsonb(s) order by s.created_at desc,s.id desc),'[]'::jsonb)
    from (select id,created_at,payment_method,total_cents,item_count,items,voided_at,void_reason from ciclik_private.euro_sales where sale_day=p_day order by created_at desc,id desc limit 200)s));
end$$;

create or replace function public.ciclik_void_euro_sale(p_sale_id uuid,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare v_role text; v_sale ciclik_private.euro_sales%rowtype;
begin
 v_role:=ciclik_private.euro_staff_role();
 if p_reason is null or length(btrim(p_reason)) not between 3 and 200 then raise exception 'ciclik_void_reason_required';end if;
 select * into v_sale from ciclik_private.euro_sales where id=p_sale_id for update;
 if not found then raise exception 'ciclik_sale_not_found';end if;
 if v_role<>'admin' and (v_sale.created_by<>auth.uid() or v_sale.sale_day<>(statement_timestamp() at time zone 'Europe/Madrid')::date) then raise exception 'ciclik_admin_required' using errcode='42501';end if;
 if v_sale.voided_at is null then
  update ciclik_private.euro_sales set voided_at=statement_timestamp(),voided_by=auth.uid(),void_reason=btrim(p_reason) where id=p_sale_id;
 end if;
 return jsonb_build_object('id',p_sale_id,'voided',true);
end$$;
revoke all on function public.ciclik_euro_catalog() from public,anon;
revoke all on function public.ciclik_record_euro_sale(uuid,text,jsonb) from public,anon;
revoke all on function public.ciclik_euro_day(date) from public,anon;
revoke all on function public.ciclik_void_euro_sale(uuid,text) from public,anon;
grant execute on function public.ciclik_euro_catalog(),public.ciclik_record_euro_sale(uuid,text,jsonb),public.ciclik_euro_day(date),public.ciclik_void_euro_sale(uuid,text) to authenticated;
-- Cuentas internas de ayudante: administración por Edge Function, no por el navegador.
create table if not exists public.ciclik_helper_accounts (
 username text primary key check(username ~ '^[a-z][a-z0-9._-]{2,31}$'),
 user_id uuid not null unique references auth.users(id) on delete cascade,
 created_by uuid not null, created_at timestamptz not null default now()
);
alter table public.ciclik_helper_accounts enable row level security;
revoke all on public.ciclik_helper_accounts from anon,authenticated;
grant select on public.ciclik_helper_accounts to authenticated;
grant all on public.ciclik_helper_accounts to service_role;
drop policy if exists helper_accounts_admin_read on public.ciclik_helper_accounts;
create policy helper_accounts_admin_read on public.ciclik_helper_accounts for select to authenticated
using(exists(select 1 from public.ciclik_users s where s.user_id=(select auth.uid()) and s.role='admin'));
notify pgrst,'reload schema';
commit;
