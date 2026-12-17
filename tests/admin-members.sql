\set ON_ERROR_STOP on
insert into public.ciclik_helper_accounts(user_id,username,created_by) values('00000000-0000-0000-0000-000000000002','helper','00000000-0000-0000-0000-000000000001');
create function public.test_assert(ok boolean,msg text) returns void language plpgsql as $$begin if ok is distinct from true then raise exception 'FAILED: %',msg;end if;end$$;
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',false);
do $$begin
 begin perform public.ciclik_admin_members();raise exception 'member got directory';exception when insufficient_privilege then null;end;
 begin perform public.ciclik_admin_member_detail('00000000-0000-0000-0000-000000000003');raise exception 'member got detail';exception when insufficient_privilege then null;end;
 begin perform public.ciclik_staff_people('Maria');raise exception 'member got staff directory';exception when insufficient_privilege then null;end;
 begin perform public.ciclik_admin_reward_collaboration('00000000-0000-0000-0000-000000000003',current_date,'test',gen_random_uuid());raise exception 'member awarded';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',false);
select public.test_assert(public.ciclik_staff_people()='[]','no unfiltered staff directory');
select public.test_assert(public.ciclik_staff_people('Maria')->0->>'display_name'='Maria Prueba','helper finds name');
select public.test_assert(not (public.ciclik_staff_people('Maria')->0 ?| array['email','balance','profile','role']),'helper minimal fields');
select public.test_assert(public.ciclik_helper_select_person('00000000-0000-0000-0000-000000000003')->>'selection_id' is not null,'selection recorded');
do $$begin
 begin perform public.ciclik_admin_members();raise exception 'helper got admin directory';exception when insufficient_privilege then null;end;
 begin perform public.ciclik_admin_member_detail('00000000-0000-0000-0000-000000000003');raise exception 'helper got private profile';exception when insufficient_privilege then null;end;
 begin perform public.ciclik_admin_reward_collaboration('00000000-0000-0000-0000-000000000003',current_date,'test',gen_random_uuid());raise exception 'helper awarded';exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',false);
select public.test_assert(jsonb_array_length(public.ciclik_admin_members())=4,'admin lists everyone');
select public.test_assert(jsonb_array_length(public.ciclik_admin_members('%'))=0,'literal wildcard');
select public.test_assert(public.ciclik_admin_member_detail('00000000-0000-0000-0000-000000000003')->'profile'->>'contribution_notes'='nota privada','admin authorized profile');
select public.test_assert((public.ciclik_admin_member_detail('00000000-0000-0000-0000-000000000002')->>'email') is null,'internal helper address hidden');
do $$begin
 begin perform public.ciclik_admin_reward_collaboration('00000000-0000-0000-0000-000000000003',current_date+2,'test',gen_random_uuid());raise exception 'future date allowed';exception when others then if sqlerrm<>'ciclik_future_collaboration' then raise;end if;end;
 begin perform public.ciclik_admin_reward_collaboration('00000000-0000-0000-0000-000000000002',current_date,'test',gen_random_uuid());raise exception 'reward to shared helper allowed';exception when others then if sqlerrm<>'ciclik_personal_account_required' then raise;end if;end;
end$$;
select public.test_assert(public.ciclik_admin_reward_collaboration('00000000-0000-0000-0000-000000000003',current_date,'test','10000000-0000-0000-0000-000000000001')->>'already_awarded'='false','first award');
select public.test_assert(public.ciclik_admin_reward_collaboration('00000000-0000-0000-0000-000000000003',current_date,'test','10000000-0000-0000-0000-000000000001')->>'already_awarded'='true','same nonce retry');
select public.test_assert(public.ciclik_admin_reward_collaboration('00000000-0000-0000-0000-000000000003',current_date,'otro','10000000-0000-0000-0000-000000000002')->>'already_awarded'='true','different nonce same day');
reset role;
select public.test_assert((select count(*)=1 and sum(amount)=90 from public.ciclik_transactions),'exactly 90 once');
select public.test_assert((select count(*)=2 from ciclik_private.member_access_audit),'profile read audit');
select public.test_assert((select count(*)=1 from ciclik_private.helper_attendance),'helper selection audit');
select public.test_assert(not has_table_privilege('authenticated','ciclik_private.member_access_audit','SELECT'),'private audit');
select public.test_assert(not has_table_privilege('authenticated','ciclik_private.collaboration_rewards','INSERT'),'private rewards');
select public.test_assert(not has_function_privilege('anon','public.ciclik_admin_members(text,integer,integer)','EXECUTE'),'anon denied');
select 'Admin members: permissions, privacy, audit, reward and retry tests PASS';
