-- Directorio mínimo actualizado para desplegables de administración y ayudante.
begin;
set local lock_timeout='5s';
create or replace function public.ciclik_staff_member_options(p_offset integer default 0,p_limit integer default 100)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform ciclik_private.euro_staff_role();
 return (select coalesce(jsonb_agg(to_jsonb(s) order by lower(s.display_name),s.user_id),'[]'::jsonb) from (
  select u.id user_id,coalesce(nullif(btrim(u.raw_user_meta_data->>'nombre'),''),nullif(btrim(u.raw_user_meta_data->>'full_name'),''),nullif(btrim(u.raw_user_meta_data->>'name'),''),'Membre sense nom') display_name
  from auth.users u join public.ciclik_users cu on cu.user_id=u.id
  where not exists(select 1 from public.ciclik_helper_accounts h where h.user_id=u.id)
    and (u.banned_until is null or u.banned_until<=now())
  order by lower(coalesce(nullif(btrim(u.raw_user_meta_data->>'nombre'),''),nullif(btrim(u.raw_user_meta_data->>'full_name'),''),nullif(btrim(u.raw_user_meta_data->>'name'),''),'Membre sense nom')),u.id
  limit least(greatest(coalesce(p_limit,100),1),100) offset greatest(coalesce(p_offset,0),0)
 )s);
end$$;
revoke all on function public.ciclik_staff_member_options(integer,integer) from public,anon;
grant execute on function public.ciclik_staff_member_options(integer,integer) to authenticated;
notify pgrst,'reload schema';
commit;
