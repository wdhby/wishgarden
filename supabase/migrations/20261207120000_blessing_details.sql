-- 愿园 · 第三次数据库更新：祝福逐条显示“来自哪个国家”，今天没有新来访时显示累计的国家和最近的祝福
-- 只改了 my_wish_summary()，可以重复运行。

create or replace function public.my_wish_summary() returns json
language plpgsql stable security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  w wishes;
  total int; total_countries int;
  v24 int; c24 int;
  g24 boolean; self_today boolean;
  clist json; clist_all json; blist json; bitems json; bitems_recent json;
begin
  select * into w from wishes where owner_id = uid and status = 'growing'
  order by created_at desc limit 1;
  if not found then return json_build_object('has_wish', false); end if;

  select count(distinct waterer_id), count(distinct waterer_country)
    into total, total_countries
    from waterings where wish_id = w.id and not is_self;
  select count(distinct waterer_id), count(distinct waterer_country)
    into v24, c24
    from waterings where wish_id = w.id and not is_self and created_at > now() - interval '24 hours';
  select exists(select 1 from waterings where wish_id = w.id and not is_self and is_gardener
                and created_at > now() - interval '24 hours') into g24;
  select exists(select 1 from waterings where wish_id = w.id and is_self
                and watered_on = public._today()) into self_today;

  -- 来访国家：今天的、累计的
  select coalesce(json_agg(c order by c), '[]'::json) into clist
  from (select distinct waterer_country as c from waterings
        where wish_id = w.id and not is_self and created_at > now() - interval '24 hours'
          and coalesce(waterer_country, '') <> '') t;
  select coalesce(json_agg(c order by c), '[]'::json) into clist_all
  from (select distinct waterer_country as c from waterings
        where wish_id = w.id and not is_self and coalesce(waterer_country, '') <> '') t;

  -- 今天收到的祝福：按句子计数（保留，兼容旧版 App）
  select coalesce(json_agg(json_build_object('code', blessing_code, 'n', n) order by n desc), '[]'::json) into blist
  from (select blessing_code, count(*) as n from waterings
        where wish_id = w.id and not is_self and blessing_code is not null
          and created_at > now() - interval '24 hours'
        group by blessing_code) t;

  -- 逐条祝福：只带国家、是否园丁、时间，不带任何能认出人的信息
  select coalesce(json_agg(t), '[]'::json) into bitems
  from (select waterer_country as country, blessing_code as code, is_gardener as gardener, created_at as at
        from waterings
        where wish_id = w.id and not is_self and blessing_code is not null
          and created_at > now() - interval '24 hours'
        order by created_at desc limit 20) t;
  select coalesce(json_agg(t), '[]'::json) into bitems_recent
  from (select waterer_country as country, blessing_code as code, is_gardener as gardener, created_at as at
        from waterings
        where wish_id = w.id and not is_self and blessing_code is not null
        order by created_at desc limit 10) t;

  return json_build_object(
    'has_wish',              true,
    'wish_id',               w.id,
    'category',              w.category,
    'stage',                 public.stage_for(total, w.status),
    'day_number',            (public._today() - (w.created_at at time zone 'utc')::date) + 1,
    'visitors_24h',          v24,
    'countries_24h',         c24,
    'countries_24h_list',    clist,
    'countries_total_list',  clist_all,
    'blessings_24h',         blist,
    'blessing_items_24h',    bitems,
    'blessing_items_recent', bitems_recent,
    'visitors_total',        total,
    'countries_total',       total_countries,
    'gardener_24h',          g24,
    'self_watered_today',    self_today
  );
end $$;

grant execute on function public.my_wish_summary() to authenticated;
notify pgrst, 'reload schema';
