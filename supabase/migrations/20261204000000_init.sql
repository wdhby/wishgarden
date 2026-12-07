-- 愿园 Wishgarden · 两周测试版 数据库
-- 原则：愿望文字永远不进数据库；客户端不能直接写任何表，只能调用下面的函数。

create extension if not exists pgcrypto;

-- ───────────────────────── 类型 ─────────────────────────
create type public.wish_status   as enum ('growing', 'fulfilled', 'released');
create type public.wish_category as enum ('health', 'family', 'study', 'work', 'peace');

-- ───────────────────────── 表 ─────────────────────────
create table public.profiles (
  id            uuid primary key references auth.users(id) on delete cascade,
  city          text,
  country_code  text,
  is_gardener   boolean not null default false,   -- 真人园丁：冷启动时补位，界面上会标明“园丁来过”
  created_at    timestamptz not null default now()
);

create table public.wishes (
  id            uuid primary key default gen_random_uuid(),
  owner_id      uuid not null references public.profiles(id) on delete cascade,
  category      public.wish_category,               -- 可为空 = 用户选了“不说”
  city          text,
  country_code  text,
  status        public.wish_status not null default 'growing',
  created_at    timestamptz not null default now(),
  resolved_at   timestamptz
);
-- 每人同时只能有一个生长中的愿望
create unique index one_growing_wish_per_user on public.wishes(owner_id) where status = 'growing';
create index wishes_growing_idx on public.wishes(status, created_at);

create table public.waterings (
  id              bigint generated always as identity primary key,
  wish_id         uuid not null references public.wishes(id) on delete cascade,
  waterer_id      uuid not null references public.profiles(id) on delete cascade,
  is_self         boolean not null,
  is_gardener     boolean not null default false,
  waterer_country text,
  watered_on      date not null default ((now() at time zone 'utc')::date),
  created_at      timestamptz not null default now(),
  unique (wish_id, waterer_id, watered_on)          -- 每个愿望每人每天只能浇一次
);
create index waterings_wish_time    on public.waterings(wish_id, created_at);
create index waterings_waterer_day  on public.waterings(waterer_id, watered_on);

create table public.echoes (
  id            bigint generated always as identity primary key,
  recipient_id  uuid not null references public.profiles(id) on delete cascade,
  wish_id       uuid references public.wishes(id) on delete set null,
  kind          text not null check (kind in ('fulfilled', 'released')),
  thanks_code   text check (thanks_code in ('thanks', 'did_it', 'wish_you_well')),
  seen          boolean not null default false,
  created_at    timestamptz not null default now()
);
create index echoes_recipient on public.echoes(recipient_id, seen);

create table public.app_opens (
  user_id    uuid not null references public.profiles(id) on delete cascade,
  opened_on  date not null default ((now() at time zone 'utc')::date),
  primary key (user_id, opened_on)
);

-- ───────────────────────── 行级安全 ─────────────────────────
alter table public.profiles  enable row level security;
alter table public.wishes    enable row level security;
alter table public.waterings enable row level security;
alter table public.echoes    enable row level security;
alter table public.app_opens enable row level security;

create policy profiles_select_own on public.profiles for select using (id = auth.uid());
create policy wishes_select_own   on public.wishes   for select using (owner_id = auth.uid());
create policy echoes_select_own   on public.echoes   for select using (recipient_id = auth.uid());
-- waterings、app_opens：客户端不需要直接读。所有表都没有 insert/update/delete 策略。

revoke all on public.profiles, public.wishes, public.waterings, public.echoes, public.app_opens from anon, authenticated;
grant select on public.profiles, public.wishes, public.echoes to authenticated;

-- ───────────────────────── 工具函数 ─────────────────────────
create or replace function public._uid() returns uuid
language plpgsql stable as $$
declare u uuid := auth.uid();
begin
  if u is null then raise exception 'not_signed_in'; end if;
  return u;
end $$;

create or replace function public._today() returns date
language sql stable as $$ select (now() at time zone 'utc')::date $$;

-- 生长阶段：只看“不同的陌生人”数量；开花只在本人说“实现了”时。门槛可在测试中直接改。
create or replace function public.stage_for(strangers int, st public.wish_status) returns int
language sql immutable as $$
  select case
    when st = 'fulfilled' then 5
    when strangers >= 12 then 4
    when strangers >= 5  then 3
    when strangers >= 1  then 2
    else 1
  end
$$;

-- ───────────────────────── 客户端可调用的函数 ─────────────────────────
create or replace function public.ensure_profile(p_city text, p_country text) returns void
language plpgsql security definer set search_path = public as $$
declare uid uuid := public._uid();
begin
  insert into profiles(id, city, country_code)
  values (uid, left(nullif(trim(p_city), ''), 60), upper(left(nullif(trim(p_country), ''), 2)))
  on conflict (id) do update
    set city = excluded.city, country_code = excluded.country_code;
end $$;

create or replace function public.log_open() returns void
language plpgsql security definer set search_path = public as $$
begin
  insert into app_opens(user_id) values (public._uid()) on conflict do nothing;
end $$;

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
  -- “还有可浇的”= 今天还有自己没浇过的陌生人愿望。花园里人少时，新用户不会被卡住好几天
  select exists(select 1 from public.next_wish_to_water()) into others;
  select coalesce((select is_gardener from profiles where id = uid), false) into gardener;
  return json_build_object(
    'stranger_waterings', n_stranger,
    'has_growing_wish',   has_growing,
    'others_available',   others,
    'can_plant',          (not has_growing) and (n_stranger >= 3 or not others or gardener)
  );
end $$;

create or replace function public.plant_wish(p_category text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  me profiles;
  st json;
  new_id uuid;
begin
  select * into me from profiles where id = uid;
  if not found then raise exception 'no_profile'; end if;
  st := public.onboarding_status();
  if (st->>'has_growing_wish')::boolean then raise exception 'already_has_wish'; end if;
  if not (st->>'can_plant')::boolean then raise exception 'water_others_first'; end if;
  insert into wishes(owner_id, category, city, country_code)
  values (uid, nullif(p_category, '')::public.wish_category, me.city, me.country_code)
  returning id into new_id;
  return new_id;
end $$;

-- 分配一个该浇水的陌生人愿望：优先过去 24 小时水最少的，再按种下时间
-- p_exclude：用户在这一轮里点了“下一位”跳过的愿望
create or replace function public.next_wish_to_water(p_exclude uuid[] default '{}')
returns table(wish_id uuid, city text, country_code text, category text, day_number int, watered_24h int)
language sql stable security definer set search_path = public as $$
  select w.id,
         w.city,
         w.country_code,
         w.category::text,
         (public._today() - (w.created_at at time zone 'utc')::date) + 1,
         coalesce(c.n, 0)::int
  from wishes w
  left join lateral (
    select count(distinct x.waterer_id) as n
    from waterings x
    where x.wish_id = w.id and not x.is_self and x.created_at > now() - interval '24 hours'
  ) c on true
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

create or replace function public.water_wish(p_wish uuid) returns json
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  w wishes;
  me profiles;
  n_today int;
  inserted int;
begin
  select * into me from profiles where id = uid;
  if not found then raise exception 'no_profile'; end if;
  select * into w from wishes where id = p_wish;
  if not found or w.status <> 'growing' then raise exception 'wish_not_available'; end if;

  if w.owner_id <> uid then
    select count(*) into n_today from waterings
    where waterer_id = uid and watered_on = public._today() and not is_self;
    if n_today >= 50 then raise exception 'daily_limit'; end if;
  end if;

  insert into waterings(wish_id, waterer_id, is_self, is_gardener, waterer_country)
  values (p_wish, uid, w.owner_id = uid, me.is_gardener, me.country_code)
  on conflict (wish_id, waterer_id, watered_on) do nothing;
  get diagnostics inserted = row_count;

  select count(*) into n_today from waterings
  where waterer_id = uid and watered_on = public._today() and not is_self;

  return json_build_object('inserted', inserted > 0, 'strangers_watered_today', n_today);
end $$;

create or replace function public.my_wish_summary() returns json
language plpgsql stable security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  w wishes;
  total int; total_countries int;
  v24 int; c24 int;
  g24 boolean; self_today boolean;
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

  return json_build_object(
    'has_wish',           true,
    'wish_id',            w.id,
    'category',           w.category,
    'stage',              public.stage_for(total, w.status),
    'day_number',         (public._today() - (w.created_at at time zone 'utc')::date) + 1,
    'visitors_24h',       v24,
    'countries_24h',      c24,
    'visitors_total',     total,
    'countries_total',    total_countries,
    'gardener_24h',       g24,
    'self_watered_today', self_today
  );
end $$;

create or replace function public.resolve_wish(p_kind text, p_thanks text) returns json
language plpgsql security definer set search_path = public as $$
declare
  uid uuid := public._uid();
  w wishes;
  sent int;
  total int; total_countries int;
begin
  if p_kind not in ('fulfilled', 'released') then raise exception 'bad_kind'; end if;
  if p_thanks is not null and p_thanks not in ('thanks', 'did_it', 'wish_you_well') then
    raise exception 'bad_thanks';
  end if;

  update wishes set status = p_kind::public.wish_status, resolved_at = now()
  where owner_id = uid and status = 'growing'
  returning * into w;
  if not found then raise exception 'no_growing_wish'; end if;

  select count(distinct waterer_id), count(distinct waterer_country)
    into total, total_countries
    from waterings where wish_id = w.id and not is_self;

  insert into echoes(recipient_id, wish_id, kind, thanks_code)
  select distinct waterer_id, w.id, p_kind, p_thanks
  from waterings where wish_id = w.id and not is_self;
  get diagnostics sent = row_count;

  return json_build_object(
    'echoes_sent',     sent,
    'visitors_total',  total,
    'countries_total', total_countries,
    'days',            (public._today() - (w.created_at at time zone 'utc')::date) + 1
  );
end $$;

create or replace function public.my_echoes()
returns table(id bigint, kind text, thanks_code text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select e.id, e.kind, e.thanks_code, e.created_at
  from echoes e
  where e.recipient_id = auth.uid() and not e.seen
  order by e.created_at asc
  limit 20
$$;

create or replace function public.mark_echoes_seen() returns void
language plpgsql security definer set search_path = public as $$
begin
  update echoes set seen = true where recipient_id = public._uid() and not seen;
end $$;

-- 删除本人在服务器上的全部数据（UK GDPR）
create or replace function public.delete_my_data() returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from profiles where id = public._uid();   -- 级联删除愿望、浇水、回音、打开记录
end $$;

-- 只允许登录用户（包括匿名登录）调用
revoke execute on all functions in schema public from public, anon;
grant execute on function
  public.ensure_profile(text, text), public.log_open(), public.onboarding_status(),
  public.plant_wish(text), public.next_wish_to_water(uuid[]), public.water_wish(uuid),
  public.my_wish_summary(), public.resolve_wish(text, text), public.my_echoes(),
  public.mark_echoes_seen(), public.delete_my_data()
to authenticated;
-- 内部工具函数也要能被上面的函数调用（security definer 以所有者身份运行，所以不必再授权）

-- ───────────────────────── 测试指标（只在 Supabase 后台查看） ─────────────────────────
create view public.metric_wishes_watered_24h as
select round(avg(case when t.watered then 1.0 else 0 end), 3) as share,
       count(*) as wishes_older_than_24h
from (
  select w.id,
         exists(select 1 from public.waterings x
                where x.wish_id = w.id and not x.is_self
                  and x.created_at <= w.created_at + interval '24 hours') as watered
  from public.wishes w
  where w.created_at <= now() - interval '24 hours'
) t;

create view public.metric_daily_waterings as
select watered_on,
       round(count(*)::numeric / nullif(count(distinct waterer_id), 0), 2) as per_user,
       count(distinct waterer_id) as active_waterers
from public.waterings
where not is_self
group by watered_on
order by watered_on desc;

create view public.metric_d7_retention as
with first_open as (
  select user_id, min(opened_on) as d0 from public.app_opens group by user_id
)
select count(*) as cohort,
       round(avg(case when exists(select 1 from public.app_opens a
                                  where a.user_id = f.user_id and a.opened_on >= f.d0 + 7)
                      then 1.0 else 0 end), 3) as d7_share
from first_open f
where f.d0 <= public._today() - 7;

revoke all on public.metric_wishes_watered_24h, public.metric_daily_waterings, public.metric_d7_retention
  from anon, authenticated;
