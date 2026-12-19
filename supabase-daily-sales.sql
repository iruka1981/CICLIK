-- Daily cash review. Entries imported from notes remain drafts until reviewed.
begin;
set local lock_timeout='5s';
create table if not exists ciclik_private.daily_cash_entries(
 id uuid primary key default gen_random_uuid(),
 source_key text unique,
 entry_day date not null,
 description text not null check(length(btrim(description)) between 1 and 300),
 amount_cents integer not null check(amount_cents between 1 and 10000000),
 payment_method text not null check(payment_method in ('cash','bizum','unknown')),
 entry_kind text not null default 'sale' check(entry_kind in ('sale','donation')),
 status text not null default 'draft' check(status in ('draft','confirmed','ignored')),
 updated_by uuid,
 updated_at timestamptz not null default now()
);
create index if not exists daily_cash_day_idx on ciclik_private.daily_cash_entries(entry_day);
alter table ciclik_private.daily_cash_entries enable row level security;
revoke all on ciclik_private.daily_cash_entries from public,anon,authenticated;

create or replace function public.ciclik_daily_sales(p_day date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare v_role text; v_base jsonb; v_manual_cash bigint; v_manual_bizum bigint; v_donations bigint; v_manual_sales bigint;
begin
 v_role:=ciclik_private.euro_staff_role();
 if v_role<>'admin' then raise exception 'ciclik_admin_required' using errcode='42501';end if;
 if p_day is null then raise exception 'ciclik_invalid_day';end if;
 v_base:=public.ciclik_euro_day(p_day);
 select coalesce(sum(amount_cents) filter(where payment_method='cash'),0),
 coalesce(sum(amount_cents) filter(where payment_method='bizum'),0),
 coalesce(sum(amount_cents) filter(where entry_kind='donation'),0),
 coalesce(sum(amount_cents) filter(where entry_kind='sale'),0)
 into v_manual_cash,v_manual_bizum,v_donations,v_manual_sales
 from ciclik_private.daily_cash_entries where entry_day=p_day and status='confirmed';
 return jsonb_build_object('day',p_day,'sales',v_base->'sales','summary',
 jsonb_build_object('cash_cents',(v_base->'summary'->>'cash_cents')::bigint+v_manual_cash,
 'bizum_cents',(v_base->'summary'->>'bizum_cents')::bigint+v_manual_bizum,
 'total_cents',(v_base->'summary'->>'total_cents')::bigint+v_manual_cash+v_manual_bizum,
 'sales_cents',(v_base->'summary'->>'total_cents')::bigint+v_manual_sales,
 'donations_cents',v_donations),
 'entries',(select coalesce(jsonb_agg(to_jsonb(e) order by updated_at,id),'[]') from ciclik_private.daily_cash_entries e where entry_day=p_day));
end$$;

create or replace function public.ciclik_save_daily_entry(
 p_id uuid,p_day date,p_description text,p_amount_cents integer,p_payment_method text,p_entry_kind text,p_status text
) returns uuid language plpgsql security definer set search_path='' as $$
declare v_role text; v_entry ciclik_private.daily_cash_entries%rowtype;
begin
 v_role:=ciclik_private.euro_staff_role();
 if v_role<>'admin' then raise exception 'ciclik_admin_required' using errcode='42501';end if;
 if p_id is null or p_day is null or p_description is null or length(btrim(p_description)) not between 1 and 300
 or p_amount_cents is null or p_amount_cents not between 1 and 10000000
 or p_payment_method is null or p_payment_method not in ('cash','bizum','unknown')
 or p_entry_kind is null or p_entry_kind not in ('sale','donation')
 or p_status is null or p_status not in ('draft','confirmed','ignored')
 or (p_status='confirmed' and p_payment_method='unknown') then raise exception 'ciclik_invalid_entry';end if;
 perform pg_advisory_xact_lock(hashtextextended('ciclik_daily_entry:'||p_id::text,0));
 select * into v_entry from ciclik_private.daily_cash_entries where id=p_id for update;
 if found and v_entry.status<>'draft' then
  if v_entry.entry_day=p_day and v_entry.description=btrim(p_description) and v_entry.amount_cents=p_amount_cents
    and v_entry.payment_method=p_payment_method and v_entry.entry_kind=p_entry_kind and v_entry.status=p_status then return p_id;end if;
  raise exception 'ciclik_entry_already_reviewed';
 end if;
 if found and v_entry.entry_day<>p_day then raise exception 'ciclik_invalid_day';end if;
 insert into ciclik_private.daily_cash_entries(id,entry_day,description,amount_cents,payment_method,entry_kind,status,updated_by)
 values(p_id,p_day,btrim(p_description),p_amount_cents,p_payment_method,p_entry_kind,p_status,auth.uid())
 on conflict(id) do update set description=excluded.description,amount_cents=excluded.amount_cents,
 payment_method=excluded.payment_method,entry_kind=excluded.entry_kind,status=excluded.status,updated_by=auth.uid(),updated_at=now();
 return p_id;
end$$;
revoke all on function public.ciclik_daily_sales(date) from public,anon;
revoke all on function public.ciclik_save_daily_entry(uuid,date,text,integer,text,text,text) from public,anon;
grant execute on function public.ciclik_daily_sales(date),public.ciclik_save_daily_entry(uuid,date,text,integer,text,text,text) to authenticated;
notify pgrst,'reload schema';
commit;
