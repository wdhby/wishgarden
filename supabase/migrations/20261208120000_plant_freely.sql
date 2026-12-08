-- 愿园 · 第五次数据库更新：种愿望不再要求先给别人浇水
-- 每个人随时都可以种下自己的愿望（同时仍然只能有一个正在生长的愿望）。可以重复运行。

create or replace function public.onboarding_status() returns json
language plpgsql stable security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  n_stranger int;
  has_growing boolean;
begin
  select count(*) into n_stranger from waterings where waterer_id = uid and not is_self;
  select exists(select 1 from wishes where owner_id = uid and status = 'growing') into has_growing;
  return json_build_object(
    'stranger_waterings', n_stranger,
    'has_growing_wish',   has_growing,
    'others_available',   exists(select 1 from public.next_wish_to_water()),
    'can_plant',          not has_growing
  );
end $$;

create or replace function public.plant_wish(p_category text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  me profiles;
  new_id uuid;
begin
  select * into me from profiles where id = uid;
  if not found then raise exception 'no_profile'; end if;
  if exists(select 1 from wishes where owner_id = uid and status = 'growing') then
    raise exception 'already_has_wish';
  end if;
  insert into wishes(owner_id, category, city, country_code)
  values (uid, nullif(p_category, '')::public.wish_category, me.city, me.country_code)
  returning id into new_id;
  return new_id;
end $$;

grant execute on function public.onboarding_status(), public.plant_wish(text) to authenticated;
notify pgrst, 'reload schema';
