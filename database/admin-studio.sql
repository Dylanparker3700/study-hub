-- Study Hub Admin Studio: onboarding, editable shop, custom pages and draft Battle Passes.
-- Run AFTER database/xp-rewards.sql. Existing XP, quiz history and owned cosmetics are preserved.
begin;
alter table public.profiles add column if not exists tutorial_seen_at timestamptz;

create table if not exists public.hub_shop_items (
 id text primary key,
 name text not null check(length(name) between 2 and 60),
 description text not null default '',
 item_type text not null check(item_type in ('avatar','banner','nameplate','frame')),
 cost integer not null default 0 check(cost between 0 and 100000),
 image_url text not null default '',
 active boolean not null default true,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
insert into public.hub_shop_items(id,name,description,item_type,cost,active) values
 ('banner-aurora','Aurora Banner','Cool northern-light colors.','banner',140,true),
 ('banner-inferno','Inferno Banner','A warm red and orange banner.','banner',180,true),
 ('banner-nebula','Nebula Banner','A deep space gradient.','banner',220,true),
 ('plate-neon','Neon Nameplate','A bright electric outline.','nameplate',90,true),
 ('plate-gold','Gold Nameplate','A gold ranked-player finish.','nameplate',150,true),
 ('plate-obsidian','Obsidian Nameplate','A dark polished plate.','nameplate',200,true),
 ('frame-ember','Ember Frame','A fiery avatar border.','frame',120,true),
 ('frame-prism','Prism Frame','A shifting-color avatar border.','frame',250,true)
on conflict(id) do nothing;

create table if not exists public.hub_battle_passes (
 id uuid primary key default gen_random_uuid(),
 title text not null check(length(title) between 2 and 80),
 description text not null default '',
 status text not null default 'draft' check(status in ('draft','released','ended')),
 starts_on date,
 ends_on date,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 check(ends_on is null or starts_on is null or ends_on>=starts_on)
);
create table if not exists public.hub_battle_pass_tiers (
 id uuid primary key default gen_random_uuid(),
 pass_id uuid not null references public.hub_battle_passes(id) on delete cascade,
 tier_number integer not null check(tier_number between 1 and 200),
 xp_required integer not null check(xp_required between 0 and 1000000),
 reward_type text not null check(reward_type in ('cosmetic','xp')),
 reward_id text not null default '',
 reward_label text not null default '',
 reward_xp integer not null default 0 check(reward_xp between 0 and 100000),
 created_at timestamptz not null default now(),
 unique(pass_id,tier_number)
);
create table if not exists public.hub_battle_pass_claims (
 uid uuid not null references public.profiles(id) on delete cascade,
 tier_id uuid not null references public.hub_battle_pass_tiers(id) on delete cascade,
 claimed_at timestamptz not null default now(),
 primary key(uid,tier_id)
);
create table if not exists public.hub_custom_pages (
 id uuid primary key default gen_random_uuid(),
 slug text not null unique,
 title text not null check(length(title) between 2 and 80),
 subtitle text not null default '',
 icon text not null default 'book',
 accent_color text not null default '#8199ff',
 body text not null default '',
 status text not null default 'draft' check(status in ('draft','published')),
 sort_order integer not null default 0,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);

alter table public.hub_shop_items enable row level security;
alter table public.hub_battle_passes enable row level security;
alter table public.hub_battle_pass_tiers enable row level security;
alter table public.hub_battle_pass_claims enable row level security;
alter table public.hub_custom_pages enable row level security;
revoke all on table public.hub_shop_items,public.hub_battle_passes,public.hub_battle_pass_tiers,public.hub_battle_pass_claims,public.hub_custom_pages from public,anon,authenticated;

create or replace function public.hub_tutorial(operation text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare me uuid:=auth.uid(); seen boolean;
begin
 if me is null then raise exception 'Please sign in.' using errcode='42501'; end if;
 if operation='get' then
  select tutorial_seen_at is not null into seen from public.profiles where id=me;
  return jsonb_build_object('seen',coalesce(seen,false));
 elsif operation='complete' then
  update public.profiles set tutorial_seen_at=coalesce(tutorial_seen_at,now()) where id=me;
  return jsonb_build_object('seen',true);
 end if;
 raise exception 'Unknown tutorial operation';
end;
$$;

create or replace function public.hub_site_pages()
returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',id,'slug',slug,'title',title,'subtitle',subtitle,'icon',icon,
 'accent_color',accent_color,'body',body,'status',status,'sort_order',sort_order) order by sort_order,title),'[]'::jsonb)
 from public.hub_custom_pages where status='published';
$$;

create or replace function public.hub_admin_studio(operation text,p jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 me uuid:=auth.uid(); item_id text; item_type text; item_name text; image_value text;
 pass_uuid uuid; tier_uuid uuid; page_uuid uuid; page_slug text;
 reward_type_value text; reward_id_value text;
begin
 if me is null or not exists(select 1 from public.profiles where id=me and admin=true) then
  raise exception 'Administrator access required.' using errcode='42501';
 end if;
 if operation='list' then
  return jsonb_build_object(
   'items',coalesce((select jsonb_agg(to_jsonb(i) order by i.created_at,i.name) from public.hub_shop_items i),'[]'::jsonb),
   'passes',coalesce((select jsonb_agg(jsonb_build_object('id',bp.id,'title',bp.title,'description',bp.description,'status',bp.status,
    'starts_on',bp.starts_on,'ends_on',bp.ends_on,'tiers',coalesce((select jsonb_agg(to_jsonb(t) order by t.tier_number)
    from public.hub_battle_pass_tiers t where t.pass_id=bp.id),'[]'::jsonb)) order by bp.created_at desc)
    from public.hub_battle_passes bp),'[]'::jsonb),
   'pages',coalesce((select jsonb_agg(to_jsonb(pg) order by pg.sort_order,pg.title) from public.hub_custom_pages pg),'[]'::jsonb)
  );
 elsif operation='save_item' then
  item_id:=coalesce(nullif(p->>'id',''),'item-'||substr(gen_random_uuid()::text,1,8));
  item_type:=coalesce(p->>'item_type',''); item_name:=coalesce(p->>'name',''); image_value:=coalesce(p->>'image_url','');
  if item_id !~ '^[a-z0-9][a-z0-9_-]{1,49}$' then raise exception 'Use a lowercase item ID with letters, numbers, hyphens or underscores.'; end if;
  if item_type not in ('avatar','banner','nameplate','frame') then raise exception 'Choose a valid item type.'; end if;
  if length(item_name)<2 or length(item_name)>60 then raise exception 'Item name must be 2–60 characters.'; end if;
  if image_value<>'' and not (image_value like 'https://%' or image_value ~ '^\./avatars/[A-Za-z0-9_-]+\.(png|webp|jpg)$') then
   raise exception 'Image must be an HTTPS URL or a file inside ./avatars/.';
  end if;
  insert into public.hub_shop_items(id,name,description,item_type,cost,image_url,active,updated_at)
  values(item_id,item_name,coalesce(p->>'description',''),item_type,coalesce((p->>'cost')::integer,0),image_value,coalesce((p->>'active')::boolean,true),now())
  on conflict(id) do update set name=excluded.name,description=excluded.description,item_type=excluded.item_type,
   cost=excluded.cost,image_url=excluded.image_url,active=excluded.active,updated_at=now();
  return jsonb_build_object('id',item_id,'saved',true);
 elsif operation='delete_item' then
  update public.hub_shop_items set active=false,updated_at=now() where id=p->>'id';
  return jsonb_build_object('removed',found);
 elsif operation='save_pass' then
  if nullif(p->>'id','') is null then
   insert into public.hub_battle_passes(title,description,status,starts_on,ends_on)
   values(coalesce(p->>'title','New Battle Pass'),coalesce(p->>'description',''),coalesce(p->>'status','draft'),
    nullif(p->>'starts_on','')::date,nullif(p->>'ends_on','')::date) returning id into pass_uuid;
  else
   pass_uuid:=(p->>'id')::uuid;
   update public.hub_battle_passes set title=coalesce(p->>'title',title),description=coalesce(p->>'description',''),
    status=coalesce(p->>'status','draft'),starts_on=nullif(p->>'starts_on','')::date,ends_on=nullif(p->>'ends_on','')::date,
    updated_at=now() where id=pass_uuid;
   if not found then raise exception 'Battle Pass not found.'; end if;
  end if;
  return jsonb_build_object('id',pass_uuid,'saved',true);
 elsif operation='delete_pass' then
  delete from public.hub_battle_passes where id=(p->>'id')::uuid;
  return jsonb_build_object('removed',found);
 elsif operation='save_tier' then
  pass_uuid:=(p->>'pass_id')::uuid;
  if not exists(select 1 from public.hub_battle_passes where id=pass_uuid) then raise exception 'Battle Pass not found.'; end if;
  reward_type_value:=coalesce(p->>'reward_type','cosmetic'); reward_id_value:=coalesce(p->>'reward_id','');
  if reward_type_value not in ('cosmetic','xp') then raise exception 'Invalid reward type.'; end if;
  if reward_type_value='cosmetic' and not exists(select 1 from public.hub_shop_items where id=reward_id_value) then raise exception 'Add the shop item before assigning it as a reward.'; end if;
  if nullif(p->>'id','') is null then
   insert into public.hub_battle_pass_tiers(pass_id,tier_number,xp_required,reward_type,reward_id,reward_label,reward_xp)
   values(pass_uuid,(p->>'tier_number')::integer,(p->>'xp_required')::integer,reward_type_value,reward_id_value,
    coalesce(p->>'reward_label',''),coalesce((p->>'reward_xp')::integer,0)) returning id into tier_uuid;
  else
   tier_uuid:=(p->>'id')::uuid;
   update public.hub_battle_pass_tiers set tier_number=(p->>'tier_number')::integer,xp_required=(p->>'xp_required')::integer,
    reward_type=reward_type_value,reward_id=reward_id_value,reward_label=coalesce(p->>'reward_label',''),
    reward_xp=coalesce((p->>'reward_xp')::integer,0) where id=tier_uuid and pass_id=pass_uuid;
   if not found then raise exception 'Battle Pass tier not found.'; end if;
  end if;
  return jsonb_build_object('id',tier_uuid,'saved',true);
 elsif operation='delete_tier' then
  delete from public.hub_battle_pass_tiers where id=(p->>'id')::uuid;
  return jsonb_build_object('removed',found);
 elsif operation='save_page' then
  page_slug:=coalesce(p->>'slug',''); image_value:=coalesce(p->>'accent_color','#8199ff');
  if page_slug !~ '^[a-z0-9][a-z0-9-]{1,59}$' then raise exception 'Page slug must use 2–60 lowercase letters, numbers or hyphens.'; end if;
  if image_value !~ '^#[0-9A-Fa-f]{6}$' then raise exception 'Choose a valid accent color.'; end if;
  if length(coalesce(p->>'title',''))<2 or length(p->>'title')>80 then raise exception 'Page title must be 2–80 characters.'; end if;
  if nullif(p->>'id','') is null then
   insert into public.hub_custom_pages(slug,title,subtitle,icon,accent_color,body,status,sort_order)
   values(page_slug,p->>'title',coalesce(p->>'subtitle',''),coalesce(p->>'icon','book'),image_value,
    coalesce(p->>'body',''),coalesce(p->>'status','draft'),coalesce((p->>'sort_order')::integer,0)) returning id into page_uuid;
  else
   page_uuid:=(p->>'id')::uuid;
   update public.hub_custom_pages set slug=page_slug,title=p->>'title',subtitle=coalesce(p->>'subtitle',''),
    icon=coalesce(p->>'icon','book'),accent_color=image_value,body=coalesce(p->>'body',''),
    status=coalesce(p->>'status','draft'),sort_order=coalesce((p->>'sort_order')::integer,0),updated_at=now() where id=page_uuid;
   if not found then raise exception 'Page not found.'; end if;
  end if;
  return jsonb_build_object('id',page_uuid,'saved',true);
 elsif operation='delete_page' then
  delete from public.hub_custom_pages where id=(p->>'id')::uuid;
  return jsonb_build_object('removed',found);
 end if;
 raise exception 'Unknown Admin Studio operation.';
end;
$$;

create or replace function public.hub_battle_pass(operation text,p jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare me uuid:=auth.uid(); pts integer; v_pass_id uuid; tier public.hub_battle_pass_tiers%rowtype; inserted_count integer;
begin
 if me is null then raise exception 'Please sign in.' using errcode='42501'; end if;
 select points into pts from public.profiles where id=me for update;
 if not found then raise exception 'Profile not found.'; end if;
 select id into v_pass_id from public.hub_battle_passes where status='released'
  and (starts_on is null or starts_on<=current_date) and (ends_on is null or ends_on>=current_date)
  order by created_at desc limit 1;
 if operation='get' then
  if v_pass_id is null then return jsonb_build_object('pass',null,'tiers','[]'::jsonb,'points',pts); end if;
  return jsonb_build_object(
   'pass',(select jsonb_build_object('id',id,'title',title,'description',description,'starts_on',starts_on,'ends_on',ends_on) from public.hub_battle_passes where id=v_pass_id),
   'points',pts,
   'tiers',coalesce((select jsonb_agg(jsonb_build_object('id',t.id,'tier_number',t.tier_number,'xp_required',t.xp_required,
    'reward_type',t.reward_type,'reward_id',t.reward_id,'reward_label',t.reward_label,'reward_xp',t.reward_xp,
    'claimed',exists(select 1 from public.hub_battle_pass_claims c where c.uid=me and c.tier_id=t.id),
    'available',pts>=t.xp_required) order by t.tier_number)
    from public.hub_battle_pass_tiers t where t.pass_id=v_pass_id),'[]'::jsonb)
  );
 elsif operation='claim' then
  if v_pass_id is null then raise exception 'There is no active Battle Pass.'; end if;
  select * into tier from public.hub_battle_pass_tiers t where t.id=(p->>'tier_id')::uuid and t.pass_id=v_pass_id;
  if not found then raise exception 'Reward tier not found.'; end if;
  if pts<tier.xp_required then raise exception 'You need % XP to claim this reward.',tier.xp_required; end if;
  insert into public.hub_battle_pass_claims(uid,tier_id) values(me,tier.id) on conflict(uid,tier_id) do nothing;
  get diagnostics inserted_count=row_count;
  if inserted_count=0 then raise exception 'You already claimed this reward.'; end if;
  if tier.reward_type='xp' then update public.profiles set points=points+tier.reward_xp where id=me;
  else insert into public.hub_cosmetic_inventory(uid,cosmetic_id,source) values(me,tier.reward_id,'shop') on conflict(uid,cosmetic_id) do nothing;
  end if;
  return public.hub_battle_pass('get','{}'::jsonb);
 end if;
 raise exception 'Unknown Battle Pass operation.';
end;
$$;

create or replace function public.hub_cosmetics(operation text,p jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare me uuid:=auth.uid(); item_id text:=coalesce(p->>'id',''); item_type text; item_cost integer;
 balance integer; mastered integer; goal integer; reward_xp integer; inserted_count integer;
begin
 if me is null then raise exception 'Please sign in.' using errcode='42501'; end if;
 select points into balance from public.profiles where id=me for update;
 if not found then raise exception 'Profile not found.'; end if;
 if operation='get' then
  select count(*) into mastered from public.earned where uid=me;
  insert into public.hub_cosmetic_equipped(uid) values(me) on conflict(uid) do nothing;
  insert into public.hub_cosmetic_inventory(uid,cosmetic_id,source)
   select me,v.id,v.source from (values('pfp-ach-first','achievement',1),('pfp-ach-25','achievement',25),
    ('pfp-ach-75','achievement',75),('pfp-ach-150','achievement',150)) as v(id,source,threshold)
   where mastered>=v.threshold on conflict(uid,cosmetic_id) do nothing;
  insert into public.hub_cosmetic_inventory(uid,cosmetic_id,source)
   select me,v.id,'rank' from (values('pfp-rank-bronze',200),('pfp-rank-silver',500),('pfp-rank-gold',900),
    ('pfp-rank-platinum',1400),('pfp-rank-diamond',2000)) as v(id,threshold)
   where balance>=v.threshold on conflict(uid,cosmetic_id) do nothing;
  return jsonb_build_object(
   'points',balance,'mastered',mastered,
   'owned',coalesce((select jsonb_agg(cosmetic_id order by unlocked_at) from public.hub_cosmetic_inventory where uid=me),'[]'::jsonb),
   'equipped',(select jsonb_build_object('avatar',avatar_id,'banner',banner_id,'nameplate',nameplate_id,'frame',frame_id) from public.hub_cosmetic_equipped where uid=me),
   'shop_items',coalesce((select jsonb_agg(jsonb_build_object('id',id,'name',name,'description',description,'item_type',i.item_type,
    'cost',cost,'image_url',image_url,'active',active) order by created_at,name) from public.hub_shop_items where active),'[]'::jsonb),
   'challenges',jsonb_build_array(
    jsonb_build_object('id','master-5','title','Warm-up','description','Master 5 different questions.','progress',least(mastered,5),'goal',5,'reward',25,'claimed',exists(select 1 from public.hub_challenge_claims where uid=me and challenge_id='master-5')),
    jsonb_build_object('id','master-20','title','Getting serious','description','Master 20 different questions.','progress',least(mastered,20),'goal',20,'reward',75,'claimed',exists(select 1 from public.hub_challenge_claims where uid=me and challenge_id='master-20')),
    jsonb_build_object('id','master-50','title','Knowledge hunter','description','Master 50 different questions.','progress',least(mastered,50),'goal',50,'reward',150,'claimed',exists(select 1 from public.hub_challenge_claims where uid=me and challenge_id='master-50')),
    jsonb_build_object('id','master-100','title','Study legend','description','Master 100 different questions.','progress',least(mastered,100),'goal',100,'reward',300,'claimed',exists(select 1 from public.hub_challenge_claims where uid=me and challenge_id='master-100'))
   )
  );
 elsif operation='buy' then
  select i.item_type,i.cost into item_type,item_cost from public.hub_shop_items i where i.id=item_id and i.active=true;
  if not found then raise exception 'That item is not available in the XP shop.'; end if;
  if exists(select 1 from public.hub_cosmetic_inventory where uid=me and cosmetic_id=item_id) then raise exception 'You already own this item.'; end if;
  if balance<item_cost then raise exception 'Not enough XP. You need % XP.',item_cost; end if;
  update public.profiles set points=points-item_cost where id=me returning points into balance;
  insert into public.hub_cosmetic_inventory(uid,cosmetic_id,source) values(me,item_id,'shop');
  return public.hub_cosmetics('get','{}'::jsonb);
 elsif operation='equip' then
  if item_id='default' then item_type:='avatar';
  else
   select v.category into item_type from (values('pfp-ach-first','avatar'),('pfp-ach-25','avatar'),('pfp-ach-75','avatar'),
    ('pfp-ach-150','avatar'),('pfp-rank-bronze','avatar'),('pfp-rank-silver','avatar'),('pfp-rank-gold','avatar'),
    ('pfp-rank-platinum','avatar'),('pfp-rank-diamond','avatar')) as v(id,category) where v.id=item_id;
   if not found then select i.item_type into item_type from public.hub_shop_items i where i.id=item_id; end if;
   if item_type is null then raise exception 'Unknown cosmetic.'; end if;
   if not exists(select 1 from public.hub_cosmetic_inventory where uid=me and cosmetic_id=item_id) then raise exception 'You have not unlocked this cosmetic.'; end if;
  end if;
  insert into public.hub_cosmetic_equipped(uid) values(me) on conflict(uid) do nothing;
  update public.hub_cosmetic_equipped set avatar_id=case when item_type='avatar' then item_id else avatar_id end,
   banner_id=case when item_type='banner' then item_id else banner_id end,
   nameplate_id=case when item_type='nameplate' then item_id else nameplate_id end,
   frame_id=case when item_type='frame' then item_id else frame_id end,updated_at=now() where uid=me;
  return public.hub_cosmetics('get','{}'::jsonb);
 elsif operation='claim' then
  select count(*) into mastered from public.earned where uid=me;
  select v.goal,v.reward into goal,reward_xp from (values('master-5',5,25),('master-20',20,75),
   ('master-50',50,150),('master-100',100,300)) as v(id,goal,reward) where v.id=item_id;
  if not found then raise exception 'Unknown challenge.'; end if;
  if mastered<goal then raise exception 'Challenge not completed yet.'; end if;
  insert into public.hub_challenge_claims(uid,challenge_id,reward) values(me,item_id,reward_xp) on conflict(uid,challenge_id) do nothing;
  get diagnostics inserted_count=row_count;
  if inserted_count=0 then raise exception 'Challenge reward already claimed.'; end if;
  update public.profiles set points=points+reward_xp where id=me returning points into balance;
  return public.hub_cosmetics('get','{}'::jsonb);
 end if;
 raise exception 'Unknown cosmetics operation.';
end;
$$;

revoke all on function public.hub_tutorial(text) from public,anon;
revoke all on function public.hub_site_pages() from public,anon;
revoke all on function public.hub_admin_studio(text,jsonb) from public,anon;
revoke all on function public.hub_battle_pass(text,jsonb) from public,anon;
revoke all on function public.hub_cosmetics(text,jsonb) from public,anon;
grant execute on function public.hub_tutorial(text) to authenticated;
grant execute on function public.hub_site_pages() to authenticated;
grant execute on function public.hub_admin_studio(text,jsonb) to authenticated;
grant execute on function public.hub_battle_pass(text,jsonb) to authenticated;
grant execute on function public.hub_cosmetics(text,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
