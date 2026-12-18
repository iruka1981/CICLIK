\set ON_ERROR_STOP on
create table public.ciclik_item_values(id bigint generated always as identity primary key,code text unique not null,name_ca text,name_es text,ciclik_value integer,display_order integer,active boolean);
insert into public.ciclik_item_values(code,name_ca,name_es,ciclik_value,display_order,active) values ('complements','Complements','Complementos',1,1,true),('tops_shorts','Samarretes','Camisetas',2,2,true),('pants_skirts','Pantalons','Pantalones',3,3,true),('shirts_dresses_shoes','Camises','Camisas',4,4,true),('sweaters_hoodies','Jerseis','Jerséis',5,5,true),('jackets','Jaquetes','Chaquetas',6,6,true),('wedding_dresses','Vestits de boda','Vestidos de boda',7,7,true),('coats_anoraks','Abrics','Abrigos',8,8,true);
create table public.ciclik_operation_items(id bigint generated always as identity primary key,item_value_id bigint references public.ciclik_item_values(id),quantity integer,unit_value integer,subtotal integer);
insert into public.ciclik_operation_items(item_value_id,quantity,unit_value,subtotal) select id,2,ciclik_value,2*ciclik_value from public.ciclik_item_values where code='tops_shorts';
\ir ../supabase-ciclik-clothing-catalog-20261219.sql
-- Idempotent application must not duplicate categories or touch past items.
\ir ../supabase-ciclik-clothing-catalog-20261219.sql
do $$begin
 if (select array_agg(ciclik_value order by display_order) from public.ciclik_item_values where active)<>array[1,3,5,8,10,15,20,25] then raise exception 'Incorrect active catalog';end if;
 if (select count(*) from public.ciclik_item_values)<>16 then raise exception 'Rows lost or duplicated';end if;
 if (select sum(ciclik_value) from public.ciclik_item_values where active)<>87 then raise exception 'Incorrect total';end if;
 if not exists(select 1 from public.ciclik_operation_items i join public.ciclik_item_values v on v.id=i.item_value_id where v.code='tops_shorts' and v.name_ca='Samarretes' and i.quantity=2 and i.unit_value=2 and i.subtotal=4 and v.ciclik_value=2 and not v.active) then raise exception 'History changed';end if;
 if (select sum(v.ciclik_value*x.quantity) from (values('clothing_20261219_tops',2),('clothing_20261219_coats',1))x(code,quantity) join public.ciclik_item_values v using(code) where active)<>31 then raise exception 'New operation total';end if;
end$$;
select 'Clothing catalog: 8 exact categories, totals, idempotency, historical values/names preserved: PASS';
