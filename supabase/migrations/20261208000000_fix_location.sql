-- 愿园 · 第四次数据库更新：国家改为由手机时区推出后，顺便纠正已经记下的旧位置
-- 每次打开 App 都会调用 ensure_profile()；位置变了，就同步更新：
--   1) 自己正在生长的愿望上显示的城市和国家
--   2) 自己以前浇水时记下的国家（这样别人看到的“来自哪里”也对了）
-- 可以重复运行。

create or replace function public.ensure_profile(p_city text, p_country text) returns void
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  c text := left(nullif(trim(p_city), ''), 60);
  k text := upper(left(nullif(trim(p_country), ''), 2));
begin
  insert into profiles(id, city, country_code)
  values (uid, c, k)
  on conflict (id) do update
    set city = excluded.city, country_code = excluded.country_code;

  update wishes set city = c, country_code = k
  where owner_id = uid and status = 'growing'
    and (city is distinct from c or country_code is distinct from k);

  update waterings set waterer_country = k
  where waterer_id = uid and waterer_country is distinct from k;
end $$;

grant execute on function public.ensure_profile(text, text) to authenticated;
notify pgrst, 'reload schema';
