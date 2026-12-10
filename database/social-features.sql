-- Study Hub social profiles, friends, public study stats and friend notifications.
-- Run AFTER database/xp-rewards.sql and database/admin-studio.sql.
begin;

create table if not exists public.hub_friendships (
  requester_id uuid not null references public.profiles(id) on delete cascade,
  addressee_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (requester_id, addressee_id),
  check (requester_id <> addressee_id)
);

create table if not exists public.hub_social_stats (
  uid uuid primary key references public.profiles(id) on delete cascade,
  current_streak integer not null default 0 check (current_streak between 0 and 3650),
  highest_streak integer not null default 0 check (highest_streak between 0 and 3650),
  average_score numeric(5,2) check (average_score between 0 and 100),
  updated_at timestamptz not null default now()
);

alter table public.hub_friendships enable row level security;
alter table public.hub_social_stats enable row level security;
revoke all on table public.hub_friendships, public.hub_social_stats from public, anon, authenticated;

create or replace function public.hub_social_profile(target_id uuid, viewer_id uuid)
returns jsonb
language sql stable security definer set search_path=''
as $$
  select jsonb_build_object(
    'id', pr.id,
    'username', pr.username,
    'points', pr.points,
    'joined_at', au.created_at,
    'current_streak', coalesce(st.current_streak,0),
    'highest_streak', coalesce(st.highest_streak,0),
    'average_score', st.average_score,
    'avatar_id', coalesce(eq.avatar_id,'default'),
    'banner_id', coalesce(eq.banner_id,'default'),
    'frame_id', coalesce(eq.frame_id,'default'),
    'nameplate_id', coalesce(eq.nameplate_id,'default'),
    'avatar_image', (select si.image_url from public.hub_shop_items si where si.id=eq.avatar_id),
    'banner_image', (select si.image_url from public.hub_shop_items si where si.id=eq.banner_id),
    'frame_image', (select si.image_url from public.hub_shop_items si where si.id=eq.frame_id),
    'nameplate_image', (select si.image_url from public.hub_shop_items si where si.id=eq.nameplate_id),
    'friend_status', case
      when pr.id=viewer_id then 'self'
      when exists(select 1 from public.hub_friendships f where f.status='accepted'
        and ((f.requester_id=viewer_id and f.addressee_id=pr.id) or (f.requester_id=pr.id and f.addressee_id=viewer_id))) then 'friends'
      when exists(select 1 from public.hub_friendships f where f.status='pending'
        and f.requester_id=viewer_id and f.addressee_id=pr.id) then 'sent'
      when exists(select 1 from public.hub_friendships f where f.status='pending'
        and f.requester_id=pr.id and f.addressee_id=viewer_id) then 'received'
      else 'none' end
  )
  from public.profiles pr
  join auth.users au on au.id=pr.id
  left join public.hub_cosmetic_equipped eq on eq.uid=pr.id
  left join public.hub_social_stats st on st.uid=pr.id
  where pr.id=target_id;
$$;

create or replace function public.hub_social(operation text, p jsonb default '{}'::jsonb)
returns jsonb
language plpgsql security definer set search_path=''
as $$
declare
  me uuid := auth.uid();
  target uuid;
  result jsonb;
  current_value integer;
  highest_value integer;
  average_value numeric(5,2);
begin
  if me is null then raise exception 'Please sign in.' using errcode='42501'; end if;

  if operation='sync_stats' then
    current_value := greatest(0,least(3650,coalesce((p->>'current_streak')::integer,0)));
    highest_value := greatest(current_value,least(3650,coalesce((p->>'highest_streak')::integer,0)));
    average_value := nullif(p->>'average_score','')::numeric;
    if average_value is not null then average_value:=greatest(0,least(100,average_value)); end if;
    insert into public.hub_social_stats(uid,current_streak,highest_streak,average_score)
    values(me,current_value,highest_value,average_value)
    on conflict(uid) do update set
      current_streak=excluded.current_streak,
      highest_streak=greatest(public.hub_social_stats.highest_streak,excluded.highest_streak),
      average_score=coalesce(excluded.average_score,public.hub_social_stats.average_score),
      updated_at=now();
    return jsonb_build_object('ok',true);

  elsif operation='profile' then
    if coalesce(p->>'id','')<>'' then target:=(p->>'id')::uuid;
    else select id into target from public.profiles where username=p->>'username' limit 1; end if;
    if target is null then raise exception 'Student not found.'; end if;
    return coalesce(public.hub_social_profile(target,me),'{}'::jsonb);

  elsif operation='profiles' then
    return coalesce((
      select jsonb_agg(public.hub_social_profile(pr.id,me) order by pr.username)
      from public.profiles pr
      where pr.id in (select value::uuid from jsonb_array_elements_text(coalesce(p->'ids','[]'::jsonb)))
         or pr.username in (select value from jsonb_array_elements_text(coalesce(p->'usernames','[]'::jsonb)))
    ),'[]'::jsonb);

  elsif operation='friends' then
    return coalesce((
      select jsonb_agg(public.hub_social_profile(
        case when f.requester_id=me then f.addressee_id else f.requester_id end,me
      ) order by pr.username)
      from public.hub_friendships f
      join public.profiles pr on pr.id=case when f.requester_id=me then f.addressee_id else f.requester_id end
      where f.status='accepted' and (f.requester_id=me or f.addressee_id=me)
    ),'[]'::jsonb);

  elsif operation='notifications' then
    return coalesce((
      select jsonb_agg(
        public.hub_social_profile(f.requester_id,me) || jsonb_build_object('request_id',f.requester_id)
        order by f.created_at
      )
      from public.hub_friendships f
      where f.addressee_id=me and f.status='pending'
    ),'[]'::jsonb);

  elsif operation='request' then
    target:=(p->>'id')::uuid;
    if target=me then raise exception 'You cannot add yourself.'; end if;
    if not exists(select 1 from public.profiles where id=target) then raise exception 'Student not found.'; end if;
    if exists(select 1 from public.hub_friendships where requester_id=target and addressee_id=me and status='pending') then
      update public.hub_friendships set status='accepted',updated_at=now()
      where requester_id=target and addressee_id=me and status='pending';
    else
      insert into public.hub_friendships(requester_id,addressee_id,status)
      values(me,target,'pending')
      on conflict(requester_id,addressee_id) do update set updated_at=now()
      where public.hub_friendships.status='pending';
    end if;
    return public.hub_social_profile(target,me);

  elsif operation='accept' then
    target:=(p->>'id')::uuid;
    update public.hub_friendships set status='accepted',updated_at=now()
    where requester_id=target and addressee_id=me and status='pending';
    if not found then raise exception 'Friend request is no longer available.'; end if;
    return public.hub_social_profile(target,me);

  elsif operation='decline' then
    target:=(p->>'id')::uuid;
    delete from public.hub_friendships where requester_id=target and addressee_id=me and status='pending';
    return jsonb_build_object('ok',true);

  elsif operation='cancel' then
    target:=(p->>'id')::uuid;
    delete from public.hub_friendships where requester_id=me and addressee_id=target and status='pending';
    return jsonb_build_object('ok',true);

  elsif operation='remove' then
    target:=(p->>'id')::uuid;
    delete from public.hub_friendships
    where status='accepted' and ((requester_id=me and addressee_id=target) or (requester_id=target and addressee_id=me));
    return jsonb_build_object('ok',true);
  end if;

  raise exception 'Unknown social operation.';
end;
$$;

revoke all on function public.hub_social_profile(uuid,uuid) from public,anon,authenticated;
revoke all on function public.hub_social(text,jsonb) from public,anon;
grant execute on function public.hub_social(text,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
