-- Tarifas en euros del cartel recibido el 19/12/2026. No modifica ventas ni Cicliks.
begin;
set local lock_timeout='5s';
alter table ciclik_private.euro_catalog add column if not exists active boolean not null default true;
insert into ciclik_private.euro_catalog(id,name_ca,name_es,price_cents,max_cents,sort_order,active) values
 ('euro_20261219_accessories','Accessoris i complements','Accesorios y complementos',100,100,1,true),
 ('euro_20261219_tops','Samarretes, tops, shorts i minifaldilles','Camisetas, tops, shorts y minifaldas',300,300,2,true),
 ('euro_20261219_trousers','Pantalons, faldilles i americanes','Pantalones, faldas y americanas',500,500,3,true),
 ('euro_20261219_shirts','Camises, bruses, vestits, calçat i bosses petites','Camisas, blusas, vestidos, calzado y bolsos pequeños',800,800,4,true),
 ('euro_20261219_knitwear','Jerseis i dessuadores','Jerséis y sudaderas',1000,1000,5,true),
 ('euro_20261219_jackets','Jaquetes, bosses i calçat de pell','Chaquetas, bolsos y calzado de piel',1200,1200,6,true),
 ('euro_20261219_party','Vestits de festa i trajos','Vestidos de fiesta y trajes',1500,1500,7,true),
 ('euro_20261219_coats','Abrics, anoracs i jaquetes de pell','Abrigos, anoraks y chaquetas de piel',2000,2000,8,true)
on conflict(id) do nothing;
update ciclik_private.euro_catalog set active=false where id in ('small','accessories','tops','trousers','shirts','shoes','knitwear','jackets','ceremony','coats','leather','special_shoes') and active;
create or replace function public.ciclik_euro_catalog()
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ciclik_private.euro_staff_role();
 return (select coalesce(jsonb_agg(to_jsonb(c) order by sort_order),'[]'::jsonb) from ciclik_private.euro_catalog c where c.active);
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
  select * into v_cat from ciclik_private.euro_catalog where id=v_line->>'category_id' and active;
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

revoke all on function public.ciclik_euro_catalog(),public.ciclik_record_euro_sale(uuid,text,jsonb) from public,anon;
grant execute on function public.ciclik_euro_catalog(),public.ciclik_record_euro_sale(uuid,text,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
