-- Catálogo aprobado por la administradora: solo nuevas operaciones.
-- Conservamos las filas antiguas y los detalles históricos con su valor original.
begin;
set local lock_timeout='5s';
insert into public.ciclik_item_values(code,name_ca,name_es,ciclik_value,display_order,active) values
 ('clothing_20261219_accessories','Accessoris i complements','Accesorios y complementos',1,1,true),
 ('clothing_20261219_tops','Samarretes, tops, shorts i minifaldilles','Camisetas, tops, shorts y minifaldas',3,2,true),
 ('clothing_20261219_trousers','Pantalons, faldilles i americanes','Pantalones, faldas y americanas',5,3,true),
 ('clothing_20261219_shirts','Camises, bruses, vestits, calçat i bosses petites','Camisas, blusas, vestidos, calzado y bolsos pequeños',8,4,true),
 ('clothing_20261219_knitwear','Jerseis i dessuadores','Jerséis y sudaderas',10,5,true),
 ('clothing_20261219_jackets','Jaquetes, bosses i calçat de pell','Chaquetas, bolsos y calzado de piel',15,6,true),
 ('clothing_20261219_party','Vestits de festa i trajos','Vestidos de fiesta y trajes',20,7,true),
 ('clothing_20261219_coats','Abrics, anoracs i jaquetes de pell','Abrigos, anoraks y chaquetas de piel',25,8,true)
on conflict(code) do nothing;
update public.ciclik_item_values set active=false where code in
 ('complements','tops_shorts','pants_skirts','shirts_dresses_shoes','sweaters_hoodies','jackets','wedding_dresses','coats_anoraks') and active;
commit;
