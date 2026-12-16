CREATE OR REPLACE FUNCTION public.give_ciclik_welcome_bonus()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin

  insert into public.ciclik_transactions
    (user_id, amount, transaction_type, description, created_by)
  select
    new.user_id,
    30,
    'welcome',
    'Benvinguda a Ciclik',
    null
  where not exists (
    select 1
    from public.ciclik_transactions
    where user_id = new.user_id
      and transaction_type = 'welcome'
  );

  return new;

end;
$function$
;
CREATE OR REPLACE FUNCTION public.ciclik_initialize_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin

  -- Crear ficha Ciclik con rol member y QR único
  insert into public.ciclik_users (user_id, role)
  values (new.id, 'member')
  on conflict (user_id) do nothing;

  -- Crear monedero
  insert into public.ciclik_wallets (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  -- Bienvenida: +30 Cicliks UNA SOLA VEZ
  if not exists (
    select 1
    from public.ciclik_transactions
    where user_id = new.id
      and transaction_type = 'welcome'
  ) then
    insert into public.ciclik_transactions (
      user_id,
      amount,
      transaction_type,
      description,
      created_by
    )
    values (
      new.id,
      30,
      'welcome',
      'Benvinguda a Ciclik',
      null
    );
  end if;

  return new;
end;
$function$
;
