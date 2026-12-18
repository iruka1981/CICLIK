\set ON_ERROR_STOP on
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',false);
do $$begin begin perform public.ciclik_staff_member_options();raise exception 'member got directory';exception when insufficient_privilege then null;end;end$$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',false);
select public.test_assert(jsonb_array_length(public.ciclik_staff_member_options())=3,'all personal users incl admin');
select public.test_assert(not (public.ciclik_staff_member_options()->0 ?| array['email','role','balance','profile','password']),'names only');
select public.test_assert(jsonb_array_length(public.ciclik_staff_member_options(0,1))=1,'pagination limit');
select public.test_assert(public.ciclik_staff_member_options(0,1)->0->>'user_id'<>public.ciclik_staff_member_options(1,1)->0->>'user_id','stable pages');
select public.test_assert(public.ciclik_staff_member_options(500,100)='[]','end of list');
reset role;
select public.test_assert(not has_function_privilege('anon','public.ciclik_staff_member_options(integer,integer)','EXECUTE'),'anon denied');
select 'Member options: staff-only, minimal names, all personal members and pagination: PASS';
