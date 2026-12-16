-- SOLO fixture local: usa copias de las funciones reales de alta.
create trigger on_ciclik_user_created after insert on auth.users for each row execute function public.ciclik_initialize_new_user();
create trigger ciclik_welcome_bonus_trigger after insert on public.ciclik_users for each row execute function public.give_ciclik_welcome_bonus();
insert into auth.users(id) values('00000000-0000-0000-0000-000000000004');
do $$begin
 assert (select count(*)=1 and sum(amount)=30 and bool_and(spendable_after>statement_timestamp()) from public.ciclik_transactions where user_id='00000000-0000-0000-0000-000000000004');
 assert (select count(*)=1 from public.ciclik_wallets where user_id='00000000-0000-0000-0000-000000000004');
end$$;
-- El tipo, no el texto traducible, determina la restricción.
insert into public.ciclik_transactions(user_id,amount,description,transaction_type) values('00000000-0000-0000-0000-000000000005',30,'Bienvenida traducida','welcome');
do $$begin
 assert (select spendable_after>statement_timestamp() from public.ciclik_transactions where user_id='00000000-0000-0000-0000-000000000005');
end$$;
