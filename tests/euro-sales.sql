\set ON_ERROR_STOP on
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',false);
do $$begin
 begin perform public.ciclik_euro_catalog();raise exception 'test_expected_rejection';exception when insufficient_privilege then null;end;
 begin perform public.ciclik_record_euro_sale(gen_random_uuid(),'bizum','[{"category_id":"tops","quantity":1}]');raise exception 'test_expected_rejection';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',false);
do $$declare result jsonb;begin
 assert jsonb_array_length(public.ciclik_euro_catalog())=12;
 result:=public.ciclik_record_euro_sale('10000000-0000-0000-0000-000000000001','bizum','[{"category_id":"tops","quantity":2,"unit_cents":500},{"category_id":"jackets","quantity":1,"unit_cents":1800}]');
 assert (result->>'total_cents')::integer=2800;
 result:=public.ciclik_record_euro_sale('10000000-0000-0000-0000-000000000001','bizum','[{"category_id":"tops","quantity":2,"unit_cents":500},{"category_id":"jackets","quantity":1,"unit_cents":1800}]');
 assert result->>'already_processed'='true';
 begin perform public.ciclik_record_euro_sale('10000000-0000-0000-0000-000000000001','cash','[{"category_id":"tops","quantity":2}]');raise exception 'test_expected_rejection';exception when raise_exception then if sqlerrm<>'ciclik_request_mismatch' then raise;end if;end;
 begin perform public.ciclik_record_euro_sale(gen_random_uuid(),'cash','[{"category_id":"tops","quantity":1,"unit_cents":1}]');raise exception 'test_expected_rejection';exception when raise_exception then if sqlerrm<>'ciclik_invalid_price' then raise;end if;end;
 begin perform public.ciclik_record_euro_sale(gen_random_uuid(),'cash','[{"category_id":"leather","quantity":1,"unit_cents":2600}]');raise exception 'test_expected_rejection';exception when raise_exception then if sqlerrm<>'ciclik_invalid_price' then raise;end if;end;
 begin perform public.ciclik_record_euro_sale(gen_random_uuid(),'cash','[{"category_id":"tops","quantity":0}]');raise exception 'test_expected_rejection';exception when raise_exception then if sqlerrm<>'ciclik_invalid_quantity' then raise;end if;end;
 begin perform public.ciclik_record_euro_sale(gen_random_uuid(),'cash','[]');raise exception 'test_expected_rejection';exception when raise_exception then if sqlerrm<>'ciclik_invalid_items' then raise;end if;end;
 result:=public.ciclik_record_euro_sale('10000000-0000-0000-0000-000000000002','cash','[{"category_id":"leather","quantity":1,"unit_cents":1750}]');
 assert (result->>'total_cents')::integer=1750;
end$$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',false);
do $$declare day date:=(statement_timestamp() at time zone 'Europe/Madrid')::date;summary jsonb;id uuid;begin
 summary:=public.ciclik_euro_day(day);
 assert (summary->'summary'->>'sales')::integer=2;
 assert (summary->'summary'->>'total_cents')::integer=4550;
 id:=(summary->'sales'->0->>'id')::uuid;
 begin perform public.ciclik_void_euro_sale(id,'Error');raise exception 'test_expected_rejection';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',false);
do $$declare day date:=(statement_timestamp() at time zone 'Europe/Madrid')::date;s jsonb;id uuid;begin
 s:=public.ciclik_euro_day(day);select (value->>'id')::uuid into id from jsonb_array_elements(s->'sales') where value->>'payment_method'='cash';
 perform public.ciclik_void_euro_sale(id,'Prueba anulada');
 perform public.ciclik_void_euro_sale(id,'Repetición segura');
 s:=public.ciclik_euro_day(day);
 assert (s->'summary'->>'sales')::integer=1;
 assert (s->'summary'->>'voided')::integer=1;
 assert (s->'summary'->>'bizum_cents')::integer=2800;
 assert (s->'summary'->>'cash_cents')::integer=0;
end$$;
reset role;
do $$begin
 assert (select count(*)=0 from public.ciclik_transactions);
 assert not has_function_privilege('anon','public.ciclik_record_euro_sale(uuid,text,jsonb)','execute');
 assert not has_table_privilege('authenticated','ciclik_private.euro_sales','select');
end$$;
