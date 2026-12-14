-- Repair dynamic shop integration and add permanent shop-item deletion.
-- Run this once in Supabase SQL Editor after admin-studio.sql.
begin;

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

create or replace function public.hub_admin_delete_shop_item(p_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  item_name text;
begin
  if me is null or not exists (
    select 1 from public.profiles where id=me and admin=true
  ) then
    raise exception 'Administrator access required.' using errcode='42501';
  end if;

  select name into item_name
  from public.hub_shop_items
  where id=p_id
  for update;

  if not found then
    raise exception 'Shop item not found.';
  end if;

  if exists (
    select 1 from public.hub_battle_pass_tiers
    where reward_type='cosmetic' and reward_id=p_id
  ) then
    raise exception 'This item is used in a Battle Pass tier. Remove it from that tier before deleting it.';
  end if;

  update public.hub_cosmetic_equipped
  set avatar_id=case when avatar_id=p_id then 'default' else avatar_id end,
      banner_id=case when banner_id=p_id then 'default' else banner_id end,
      nameplate_id=case when nameplate_id=p_id then 'default' else nameplate_id end,
      frame_id=case when frame_id=p_id then 'default' else frame_id end,
      updated_at=now()
  where p_id in (avatar_id,banner_id,nameplate_id,frame_id);

  delete from public.hub_cosmetic_inventory where cosmetic_id=p_id;
  delete from public.hub_shop_items where id=p_id;

  return jsonb_build_object('deleted',true,'id',p_id,'name',item_name);
end;
$$;

revoke all on function public.hub_admin_delete_shop_item(text) from public, anon;
grant execute on function public.hub_admin_delete_shop_item(text) to authenticated;
revoke all on function public.hub_cosmetics(text,jsonb) from public, anon;
grant execute on function public.hub_cosmetics(text,jsonb) to authenticated;
notify pgrst, 'reload schema';
commit;
