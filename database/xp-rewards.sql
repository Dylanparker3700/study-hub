-- Study Hub XP shop, profile-picture unlocks and one-time study challenges.
-- Safe to run in Supabase SQL Editor. Does not reset existing XP or quiz history.
begin;
create table if not exists public.hub_cosmetic_inventory (
  uid uuid not null references public.profiles(id) on delete cascade,
  cosmetic_id text not null,
  source text not null check (source in ('achievement','rank','shop')),
  unlocked_at timestamptz not null default now(),
  primary key (uid, cosmetic_id)
);
create table if not exists public.hub_cosmetic_equipped (
  uid uuid primary key references public.profiles(id) on delete cascade,
  avatar_id text not null default 'default',
  banner_id text not null default 'default',
  nameplate_id text not null default 'default',
  frame_id text not null default 'default',
  updated_at timestamptz not null default now()
);
create table if not exists public.hub_challenge_claims (
  uid uuid not null references public.profiles(id) on delete cascade,
  challenge_id text not null,
  reward integer not null check (reward > 0),
  claimed_at timestamptz not null default now(),
  primary key (uid, challenge_id)
);
alter table public.hub_cosmetic_inventory enable row level security;
alter table public.hub_cosmetic_equipped enable row level security;
alter table public.hub_challenge_claims enable row level security;
revoke all on table public.hub_cosmetic_inventory, public.hub_cosmetic_equipped, public.hub_challenge_claims from public, anon, authenticated;

create or replace function public.hub_cosmetics(operation text, p jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  item_id text := coalesce(p->>'id','');
  item_type text;
  item_cost integer;
  balance integer;
  mastered integer;
  goal integer;
  reward_xp integer;
begin
  if me is null then raise exception 'Please sign in.' using errcode='42501'; end if;
  select points into balance from public.profiles where id=me for update;
  if not found then raise exception 'Profile not found'; end if;

  if operation = 'get' then
    select count(*) into mastered from public.earned where uid=me;
    insert into public.hub_cosmetic_equipped(uid) values(me) on conflict(uid) do nothing;
    insert into public.hub_cosmetic_inventory(uid,cosmetic_id,source)
    select me,v.id,v.source from (values
      ('pfp-ach-first','achievement',1),('pfp-ach-25','achievement',25),
      ('pfp-ach-75','achievement',75),('pfp-ach-150','achievement',150)
    ) as v(id,source,threshold) where mastered >= v.threshold
    on conflict(uid,cosmetic_id) do nothing;
    insert into public.hub_cosmetic_inventory(uid,cosmetic_id,source)
    select me,v.id,'rank' from (values
      ('pfp-rank-bronze',200),('pfp-rank-silver',500),('pfp-rank-gold',900),
      ('pfp-rank-platinum',1400),('pfp-rank-diamond',2000)
    ) as v(id,threshold) where balance >= v.threshold
    on conflict(uid,cosmetic_id) do nothing;

    return jsonb_build_object(
      'points',balance,'mastered',mastered,
      'owned',coalesce((select jsonb_agg(cosmetic_id order by unlocked_at) from public.hub_cosmetic_inventory where uid=me),'[]'::jsonb),
      'equipped',(select jsonb_build_object('avatar',avatar_id,'banner',banner_id,'nameplate',nameplate_id,'frame',frame_id) from public.hub_cosmetic_equipped where uid=me),
      'challenges',jsonb_build_array(
        jsonb_build_object('id','master-5','title','Warm-up','description','Master 5 different questions.','progress',least(mastered,5),'goal',5,'reward',25,'claimed',exists(select 1 from public.hub_challenge_claims where uid=me and challenge_id='master-5')),
        jsonb_build_object('id','master-20','title','Getting serious','description','Master 20 different questions.','progress',least(mastered,20),'goal',20,'reward',75,'claimed',exists(select 1 from public.hub_challenge_claims where uid=me and challenge_id='master-20')),
        jsonb_build_object('id','master-50','title','Knowledge hunter','description','Master 50 different questions.','progress',least(mastered,50),'goal',50,'reward',150,'claimed',exists(select 1 from public.hub_challenge_claims where uid=me and challenge_id='master-50')),
        jsonb_build_object('id','master-100','title','Study legend','description','Master 100 different questions.','progress',least(mastered,100),'goal',100,'reward',300,'claimed',exists(select 1 from public.hub_challenge_claims where uid=me and challenge_id='master-100'))
      )
    );
  elsif operation = 'buy' then
    select v.category,v.cost into item_type,item_cost from (values
      ('banner-aurora','banner',140),('banner-inferno','banner',180),('banner-nebula','banner',220),
      ('plate-neon','nameplate',90),('plate-gold','nameplate',150),('plate-obsidian','nameplate',200),
      ('frame-ember','frame',120),('frame-prism','frame',250)
    ) as v(id,category,cost) where v.id=item_id;
    if not found then raise exception 'That item is not available in the XP shop'; end if;
    if exists(select 1 from public.hub_cosmetic_inventory where uid=me and cosmetic_id=item_id) then raise exception 'You already own this item'; end if;
    if balance < item_cost then raise exception 'Not enough XP. You need % XP.',item_cost; end if;
    update public.profiles set points=points-item_cost where id=me returning points into balance;
    insert into public.hub_cosmetic_inventory(uid,cosmetic_id,source) values(me,item_id,'shop');
    return public.hub_cosmetics('get','{}'::jsonb);
  elsif operation = 'equip' then
    if item_id='default' then item_type:='avatar';
    else
      select v.category into item_type from (values
        ('pfp-ach-first','avatar'),('pfp-ach-25','avatar'),('pfp-ach-75','avatar'),('pfp-ach-150','avatar'),
        ('pfp-rank-bronze','avatar'),('pfp-rank-silver','avatar'),('pfp-rank-gold','avatar'),('pfp-rank-platinum','avatar'),('pfp-rank-diamond','avatar'),
        ('banner-aurora','banner'),('banner-inferno','banner'),('banner-nebula','banner'),
        ('plate-neon','nameplate'),('plate-gold','nameplate'),('plate-obsidian','nameplate'),
        ('frame-ember','frame'),('frame-prism','frame')
      ) as v(id,category) where v.id=item_id;
      if not found then raise exception 'Unknown cosmetic'; end if;
      if not exists(select 1 from public.hub_cosmetic_inventory where uid=me and cosmetic_id=item_id) then raise exception 'You have not unlocked that cosmetic'; end if;
    end if;
    insert into public.hub_cosmetic_equipped(uid) values(me) on conflict(uid) do nothing;
    update public.hub_cosmetic_equipped set
      avatar_id=case when item_type='avatar' then item_id else avatar_id end,
      banner_id=case when item_type='banner' then item_id else banner_id end,
      nameplate_id=case when item_type='nameplate' then item_id else nameplate_id end,
      frame_id=case when item_type='frame' then item_id else frame_id end,
      updated_at=now() where uid=me;
    return public.hub_cosmetics('get','{}'::jsonb);
  elsif operation = 'claim' then
    select count(*) into mastered from public.earned where uid=me;
    select v.goal,v.reward into goal,reward_xp from (values
      ('master-5',5,25),('master-20',20,75),('master-50',50,150),('master-100',100,300)
    ) as v(id,goal,reward) where v.id=item_id;
    if not found then raise exception 'Unknown challenge'; end if;
    if mastered < goal then raise exception 'Challenge not completed yet'; end if;
    insert into public.hub_challenge_claims(uid,challenge_id,reward) values(me,item_id,reward_xp)
    on conflict(uid,challenge_id) do nothing;
    if not found then raise exception 'Challenge reward already claimed'; end if;
    update public.profiles set points=points+reward_xp where id=me returning points into balance;
    return public.hub_cosmetics('get','{}'::jsonb);
  else
    raise exception 'Unknown cosmetics operation';
  end if;
end;
$$;
revoke all on function public.hub_cosmetics(text,jsonb) from public, anon;
grant execute on function public.hub_cosmetics(text,jsonb) to authenticated;
notify pgrst, 'reload schema';
commit;
