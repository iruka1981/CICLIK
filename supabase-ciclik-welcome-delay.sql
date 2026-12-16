-- Regla autorizada: nuevas bienvenidas disponibles desde la siguiente medianoche de Madrid.
-- No cambia importes, usuarios ni movimientos anteriores: solo nuevas bienvenidas.
-- Contrato verificado en las funciones reales: amount=30, transaction_type='welcome'.
-- Todas las salidas (ropa, talleres y transferencias) deben insertar débitos en este libro.
-- Un saldo mantenido fuera de ciclik_transactions requiere adaptar esta propuesta.
begin;
set local lock_timeout = '5s';
create schema if not exists ciclik_private;

alter table public.ciclik_transactions
  add column if not exists spendable_after timestamptz not null default '-infinity';

-- Función pura: siguiente medianoche de Madrid, NO 24 horas desde el alta.
create or replace function ciclik_private.welcome_unlock_at(issued_at timestamptz)
returns timestamptz language sql immutable strict security invoker
set search_path = '' as $$
  select (((issued_at at time zone 'Europe/Madrid')::date + 1)::timestamp
          at time zone 'Europe/Madrid');
$$;
revoke all on function ciclik_private.welcome_unlock_at(timestamptz) from public, anon, authenticated;

create or replace function ciclik_private.guard_wallet_availability()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_available numeric;
  v_time timestamptz := statement_timestamp();
begin
  if new.amount is null or new.user_id is null then
    raise exception 'ciclik_invalid_transaction';
  end if;

  -- La fecha de desbloqueo se asigna en el servidor; no se acepta una fecha del cliente.
  if new.transaction_type = 'welcome' then
    if new.amount <> 30 then raise exception 'ciclik_invalid_welcome_bonus'; end if;
    new.spendable_after := ciclik_private.welcome_unlock_at(v_time);
  else
    new.spendable_after := '-infinity'::timestamptz;
  end if;

  if new.amount < 0 then
    -- Misma clave que las operaciones de talleres; también cubre las RPC antiguas
    -- que no serializaban ropa o que usaban otra clave para transferencias.
    perform pg_advisory_xact_lock(hashtextextended('ciclik_wallet:' || new.user_id::text,0));
    select coalesce(sum(t.amount),0) into v_available
    from public.ciclik_transactions t
    where t.user_id=new.user_id and t.spendable_after <= v_time;
    if v_available + new.amount < 0 then
      if exists (select 1 from public.ciclik_transactions t
                 where t.user_id=new.user_id and t.amount>0 and t.spendable_after>v_time) then
        raise exception 'ciclik_welcome_pending';
      end if;
      raise exception 'ciclik_insufficient_balance';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function ciclik_private.guard_wallet_availability() from public, anon, authenticated;

drop trigger if exists ciclik_guard_wallet_availability on public.ciclik_transactions;
create trigger ciclik_guard_wallet_availability
before insert on public.ciclik_transactions
for each row execute function ciclik_private.guard_wallet_availability();

-- Los clientes pueden consultar solo su propio resumen a través de RLS.
-- No se acepta un user_id suministrado por el cliente.
create or replace function public.ciclik_my_spendable_balance()
returns table(total_balance numeric, available_balance numeric, locked_balance numeric,
              next_available_at timestamptz)
language plpgsql stable security invoker set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'ciclik_not_authenticated'; end if;
  return query
  select coalesce(sum(t.amount),0)::numeric,
         greatest(0,coalesce(sum(t.amount) filter(where t.spendable_after<=statement_timestamp()),0))::numeric,
         coalesce(sum(t.amount) filter(where t.amount>0 and t.spendable_after>statement_timestamp()),0)::numeric,
         min(t.spendable_after) filter(where t.amount>0 and t.spendable_after>statement_timestamp())
  from public.ciclik_transactions t where t.user_id=auth.uid();
end;
$$;
revoke all on function public.ciclik_my_spendable_balance() from public, anon;
grant execute on function public.ciclik_my_spendable_balance() to authenticated;
-- Se conservan sin cambios los permisos y políticas existentes de las tablas.
notify pgrst, 'reload schema';
commit;
