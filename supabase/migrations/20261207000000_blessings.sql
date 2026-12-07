-- 愿园 · 第二次数据库更新：祝福语 + 来访国家 + 陌生人愿望的生长阶段
-- 在 Supabase 的 SQL Editor 里，把本文件全部粘进去运行一次即可（可以重复运行）。

-- 1) 浇水记录上加一句可选的祝福（只能从预设的几句里选，不存任何自由文字）
alter table public.waterings
  add column if not exists blessing_code text;

alter table public.waterings drop constraint if exists waterings_blessing_code_check;
alter table public.waterings
  add constraint waterings_blessing_code_check
  check (blessing_code in ('peace', 'not_alone', 'sweet_dreams', 'getting_better', 'on_your_side', 'be_gentle'));

-- 2) 送祝福：今天先浇过水，才能给这个愿望送一句祝福；每天一句，可以改选
create or replace function public.bless_wish(p_wish uuid, p_code text) returns void
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  n int;
begin
  if p_code not in ('peace', 'not_alone', 'sweet_dreams', 'getting_better', 'on_your_side', 'be_gentle') then
    raise exception 'bad_blessing';
  end if;
  update waterings set blessing_code = p_code
  where wish_id = p_wish and waterer_id = uid and not is_self and watered_on = public._today();
  get diagnostics n = row_count;
  if n = 0 then raise exception 'water_first'; end if;
end $$;

-- 3) 我的愿望：增加“今天来的人来自哪些国家”和“今天收到的祝福”
create or replace function public.my_wish_summary() returns json
language plpgsql stable security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  w wishes;
  total int; total_countries int;
  v24 int; c24 int;
  g24 boolean; self_today boolean;
  clist json; blist json;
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

  select coalesce(json_agg(c order by c), '[]'::json) into clist
  from (select distinct waterer_country as c from waterings
        where wish_id = w.id and not is_self and created_at > now() - interval '24 hours'
          and coalesce(waterer_country, '') <> '') t;

  select coalesce(json_agg(json_build_object('code', blessing_code, 'n', n) order by n desc), '[]'::json) into blist
  from (select blessing_code, count(*) as n from waterings
        where wish_id = w.id and not is_self and blessing_code is not null
          and created_at > now() - interval '24 hours'
        group by blessing_code) t;

  return json_build_object(
    'has_wish',           true,
    'wish_id',            w.id,
    'category',           w.category,
    'stage',              public.stage_for(total, w.status),
    'day_number',         (public._today() - (w.created_at at time zone 'utc')::date) + 1,
    'visitors_24h',       v24,
    'countries_24h',      c24,
    'countries_24h_list', clist,
    'blessings_24h',      blist,
    'visitors_total',     total,
    'countries_total',    total_countries,
    'gardener_24h',       g24,
    'self_watered_today', self_today
  );
end $$;

-- 4) 去别人的花园：返回对方愿望现在长到第几阶段，好显示对应的愿望花
drop function if exists public.next_wish_to_water(uuid[]);
create or replace function public.next_wish_to_water(p_exclude uuid[] default '{}')
returns table(wish_id uuid, city text, country_code text, category text, day_number int, watered_24h int, stage int)
language sql stable security definer set search_path = public as $$
  select w.id,
         w.city,
         w.country_code,
         w.category::text,
         (public._today() - (w.created_at at time zone 'utc')::date) + 1,
         coalesce(c.n, 0)::int,
         public.stage_for(coalesce(t.n, 0)::int, w.status)
  from wishes w
  left join lateral (
    select count(distinct x.waterer_id) as n
    from waterings x
    where x.wish_id = w.id and not x.is_self and x.created_at > now() - interval '24 hours'
  ) c on true
  left join lateral (
    select count(distinct z.waterer_id) as n
    from waterings z
    where z.wish_id = w.id and not z.is_self
  ) t on true
  where w.status = 'growing'
    and w.owner_id <> auth.uid()
    and not (w.id = any(coalesce(p_exclude, '{}')))
    and not exists (
      select 1 from waterings y
      where y.wish_id = w.id and y.waterer_id = auth.uid() and y.watered_on = public._today()
    )
  order by coalesce(c.n, 0) asc, w.created_at asc, random()
  limit 1
$$;

-- onboarding_status() 调用了 next_wish_to_water()，重建后要确认它仍然可用
create or replace function public.onboarding_status() returns json
language plpgsql stable security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  n_stranger int;
  has_growing boolean;
  others boolean;
  gardener boolean;
begin
  select count(*) into n_stranger from waterings where waterer_id = uid and not is_self;
  select exists(select 1 from wishes where owner_id = uid and status = 'growing') into has_growing;
  select exists(select 1 from public.next_wish_to_water()) into others;
  select coalesce((select is_gardener from profiles where id = uid), false) into gardener;
  return json_build_object(
    'stranger_waterings', n_stranger,
    'has_growing_wish',   has_growing,
    'others_available',   others,
    'can_plant',          (not has_growing) and (n_stranger >= 3 or not others or gardener)
  );
end $$;

revoke execute on function public.bless_wish(uuid, text), public.next_wish_to_water(uuid[]) from public, anon;
grant execute on function public.bless_wish(uuid, text), public.next_wish_to_water(uuid[]),
  public.my_wish_summary(), public.onboarding_status() to authenticated;

-- 让 Supabase 的接口立刻认出新函数
notify pgrst, 'reload schema';
