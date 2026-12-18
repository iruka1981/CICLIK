\set ON_ERROR_STOP on
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',false);
do $$declare result jsonb;begin
 assert jsonb_array_length(public.ciclik_euro_catalog())=8;
 assert (select array_agg((value->>'price_cents')::integer order by (value->>'sort_order')::integer) from jsonb_array_elements(public.ciclik_euro_catalog()))=array[100,300,500,800,1000,1200,1500,2000];
 -- A retry of an old, committed sale still returns the exact receipt after the price switch.
 result:=public.ciclik_record_euro_sale('10000000-0000-0000-0000-000000000001','bizum','[{"category_id":"tops","quantity":2,"unit_cents":500},{"category_id":"jackets","quantity":1,"unit_cents":1800}]');
 assert result->>'already_processed'='true' and (result->>'total_cents')::integer=2800;
 begin perform public.ciclik_record_euro_sale(gen_random_uuid(),'bizum','[{"category_id":"tops","quantity":1,"unit_cents":500}]');raise exception 'stale category accepted';exception when others then if sqlerrm<>'ciclik_invalid_category' then raise;end if;end;
 begin perform public.ciclik_record_euro_sale(gen_random_uuid(),'bizum','[{"category_id":"euro_20261219_tops","quantity":1,"unit_cents":500}]');raise exception 'wrong price accepted';exception when others then if sqlerrm<>'ciclik_invalid_price' then raise;end if;end;
 result:=public.ciclik_record_euro_sale('30000000-0000-0000-0000-000000000001','bizum','[{"category_id":"euro_20261219_tops","quantity":2,"unit_cents":300},{"category_id":"euro_20261219_jackets","quantity":1,"unit_cents":1200}]');
 assert (result->>'total_cents')::integer=1800;
 result:=public.ciclik_record_euro_sale('30000000-0000-0000-0000-000000000001','bizum','[{"category_id":"euro_20261219_tops","quantity":2,"unit_cents":300},{"category_id":"euro_20261219_jackets","quantity":1,"unit_cents":1200}]');
 assert result->>'already_processed'='true';
end$$;
reset role;
do $$begin
 assert (select count(*)=3 from ciclik_private.euro_sales);
 assert (select items->0->>'name_ca'='Samarretes, tops i shorts' and total_cents=2800 and items->0->>'unit_cents'='500' from ciclik_private.euro_sales where request_id='10000000-0000-0000-0000-000000000001');
 assert (select count(*)=0 from public.ciclik_transactions);
 assert not has_function_privilege('anon','public.ciclik_record_euro_sale(uuid,text,jsonb)','execute');
end$$;
select 'Euro catalog: 8 exact prices, new totals, old receipt retry, stale rejection, history preserved and no Ciclik ledger writes: PASS';
