-- SOLO sobre una base local desechable con tests/welcome-fixture.sql.
\set ON_ERROR_STOP on
-- Horario de invierno, verano, cambios DST y desbloqueo a medianoche.
do $$begin
  assert ciclik_private.welcome_unlock_at('2026-12-16 10:00+00')='2026-12-16 23:00+00'::timestamptz;
  assert ciclik_private.welcome_unlock_at('2026-07-10 10:00+00')='2026-07-10 22:00+00'::timestamptz;
  assert ciclik_private.welcome_unlock_at('2026-03-29 00:30+00')='2026-03-29 22:00+00'::timestamptz;
  assert ciclik_private.welcome_unlock_at('2026-10-25 00:30+00')='2026-10-25 23:00+00'::timestamptz;
  assert ciclik_private.welcome_unlock_at('2026-12-16 22:59:59+00')='2026-12-16 23:00+00'::timestamptz;
end$$;
-- El saldo previo no cambia ni queda bloqueado retroactivamente.
do $$begin
 assert (select sum(amount)=30 and bool_and(spendable_after='-infinity') from public.ciclik_transactions where user_id='00000000-0000-0000-0000-000000000001');
end$$;
-- Nueva bienvenida: no se puede falsear el desbloqueo enviando una fecha anterior.
insert into public.ciclik_transactions(user_id,amount,description,spendable_after)
values('00000000-0000-0000-0000-000000000002',30,'Benvinguda a Ciclik','-infinity');
do $$declare cutoff timestamptz;begin
 select spendable_after into cutoff from public.ciclik_transactions where user_id='00000000-0000-0000-0000-000000000002';
 assert cutoff=ciclik_private.welcome_unlock_at(statement_timestamp());
 begin
  insert into public.ciclik_transactions(user_id,amount,description) values('00000000-0000-0000-0000-000000000002',-1,'market_purchase');
  raise exception 'test_expected_rejection';
 exception when raise_exception then
  if sqlerrm<>'ciclik_welcome_pending' then raise; end if;
 end;
end$$;
-- Ingresos ordinarios disponibles el mismo día; se gastan sin tocar los 30.
insert into public.ciclik_transactions(user_id,amount,description) values('00000000-0000-0000-0000-000000000002',20,'clothing_contribution');
insert into public.ciclik_transactions(user_id,amount,description) values('00000000-0000-0000-0000-000000000002',-20,'market_purchase');
-- Todas las vías de débito reciben la misma protección, incluso transferencia.
do $$declare kind text;begin
 foreach kind in array array['market_purchase','transfer_out','workshop_charge'] loop
  begin
   insert into public.ciclik_transactions(user_id,amount,description) values('00000000-0000-0000-0000-000000000002',-1,kind);
   raise exception 'test_expected_rejection';
  exception when raise_exception then
   if sqlerrm<>'ciclik_welcome_pending' then raise;end if;
  end;
 end loop;
end$$;
-- No se puede editar, reasignar ni borrar una bienvenida para saltarse la regla.
do $$begin
 begin
  update public.ciclik_transactions set spendable_after='-infinity' where user_id='00000000-0000-0000-0000-000000000002';
  raise exception 'test_expected_rejection';
 exception when raise_exception then if sqlerrm<>'ciclik_ledger_append_only' then raise;end if;end;
 begin
  delete from public.ciclik_transactions where user_id='00000000-0000-0000-0000-000000000002';
  raise exception 'test_expected_rejection';
 exception when raise_exception then if sqlerrm<>'ciclik_ledger_append_only' then raise;end if;end;
end$$;
-- Consulta autenticada: solo devuelve el saldo propio, sin acceso a la clave privada.
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',false);
do $$declare r record;begin
 select * into r from public.ciclik_my_spendable_balance();
 assert r.total_balance=30 and r.available_balance=0 and r.locked_balance=30;
 begin
  insert into public.ciclik_transactions(user_id,amount) values('00000000-0000-0000-0000-000000000002',99);
  raise exception 'test_expected_rejection';
 exception when insufficient_privilege then null;end;
end$$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',false);
do $$declare r record;begin
 select * into r from public.ciclik_my_spendable_balance();
 assert r.total_balance=30 and r.available_balance=30 and r.locked_balance=0;
end$$;
reset role;
-- Simular que ya ha pasado medianoche SOLO en la fixture administrada localmente.
alter table public.ciclik_transactions disable trigger ciclik_guard_wallet_availability;
update public.ciclik_transactions set spendable_after=statement_timestamp()-interval '1 second' where user_id='00000000-0000-0000-0000-000000000002' and amount=30;
alter table public.ciclik_transactions enable trigger ciclik_guard_wallet_availability;
insert into public.ciclik_transactions(user_id,amount,description) values('00000000-0000-0000-0000-000000000002',-30,'transfer_out');
do $$begin
 assert (select sum(amount)=0 from public.ciclik_transactions where user_id='00000000-0000-0000-0000-000000000002');
 assert not has_function_privilege('anon','public.ciclik_my_spendable_balance()','execute');
 assert not has_function_privilege('authenticated','ciclik_private.guard_wallet_availability()','execute');
end$$;
-- Saldo para la prueba concurrente: solo una de dos salidas de 15 puede gastar 20.
insert into public.ciclik_transactions(user_id,amount,description) values('00000000-0000-0000-0000-000000000003',20,'ordinary_credit');
