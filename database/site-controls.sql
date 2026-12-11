-- Study Hub site controls: feature visibility and dismissible student announcements.
-- Run once in Supabase SQL Editor after the Admin Studio migration.
begin;

create table if not exists public.hub_site_settings (
  singleton boolean primary key default true check (singleton),
  features jsonb not null default '{"current":true,"past":true,"leaders":true,"classes":true,"battle":true,"flash":true,"rewards":true,"progress":true,"custom_pages":true,"battlepass":true}'::jsonb,
  announcement_id uuid not null default gen_random_uuid(),
  announcement_title text not null default '',
  announcement_message text not null default '',
  updated_at timestamptz not null default now()
);
insert into public.hub_site_settings(singleton) values(true) on conflict(singleton) do nothing;
alter table public.hub_site_settings enable row level security;
revoke all on table public.hub_site_settings from public, anon, authenticated;

create or replace function public.hub_site_controls()
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object(
    'features',features,
    'announcement',case when announcement_message='' then null else jsonb_build_object(
      'id',announcement_id,'title',announcement_title,'message',announcement_message
    ) end
  ) from public.hub_site_settings where singleton=true;
$$;
revoke all on function public.hub_site_controls() from public;
grant execute on function public.hub_site_controls() to anon,authenticated;

create or replace function public.hub_admin_site_controls(operation text,p jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
declare me uuid:=auth.uid(); old_message text; old_title text;
begin
  if me is null or not exists(select 1 from public.profiles where id=me and admin=true) then
    raise exception 'Administrator access required.' using errcode='42501';
  end if;
  if operation<>'save' then raise exception 'Unknown site controls operation.'; end if;
  select announcement_title,announcement_message into old_title,old_message from public.hub_site_settings where singleton=true for update;
  update public.hub_site_settings set
    features=features || coalesce(p->'features','{}'::jsonb),
    announcement_title=coalesce(p->>'announcement_title',''),
    announcement_message=coalesce(p->>'announcement_message',''),
    announcement_id=case when old_title is distinct from coalesce(p->>'announcement_title','')
       or old_message is distinct from coalesce(p->>'announcement_message','') then gen_random_uuid() else announcement_id end,
    updated_at=now()
  where singleton=true;
  return public.hub_site_controls();
end;
$$;
revoke all on function public.hub_admin_site_controls(text,jsonb) from public,anon;
grant execute on function public.hub_admin_site_controls(text,jsonb) to authenticated;
notify pgrst,'reload schema';
commit;
