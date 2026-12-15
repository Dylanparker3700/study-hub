-- Study Hub role and teacher foundation. Additive only; preserves all existing records.
begin;

create table if not exists private.hub_teacher_roles (
  uid uuid primary key references public.profiles(id) on delete cascade,
  granted_by uuid not null references public.profiles(id),
  granted_at timestamptz not null default now()
);
create table if not exists private.hub_teacher_classes (
  class_id uuid not null references private.hub_classes(id) on delete cascade,
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  assigned_by uuid not null references public.profiles(id),
  assigned_at timestamptz not null default now(),
  primary key(class_id, teacher_id)
);
alter table private.hub_teacher_roles enable row level security;
alter table private.hub_teacher_classes enable row level security;
revoke all on private.hub_teacher_roles, private.hub_teacher_classes from public, anon, authenticated;

create or replace function private.hub_is_owner(who uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(select 1 from public.profiles where id=who and admin)
$$;
revoke all on function private.hub_is_owner(uuid) from public, anon, authenticated;

create or replace function private.hub_is_teacher(who uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select private.hub_is_owner(who)
   or exists(select 1 from private.hub_teacher_roles where uid=who)
$$;
revoke all on function private.hub_is_teacher(uuid) from public, anon, authenticated;

create or replace function private.hub_access(who uuid, cls uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select private.hub_is_owner(who)
   or exists(select 1 from private.hub_members m join private.hub_classes c on c.id=m.class_id
             where m.uid=who and m.class_id=cls and not c.archived)
   or exists(select 1 from private.hub_teacher_classes tc join private.hub_classes c on c.id=tc.class_id
             where tc.teacher_id=who and tc.class_id=cls and not c.archived)
$$;
revoke all on function private.hub_access(uuid,uuid) from public, anon, authenticated;

create or replace function public.hub_role_dashboard()
returns jsonb language plpgsql security definer set search_path=''
as $$
declare me uuid:=auth.uid(); owner_mode boolean; teacher_mode boolean;
begin
 if me is null then raise exception 'Sign in required'; end if;
 if not exists(select 1 from public.profiles where id=me) then raise exception 'Profile not found'; end if;
 owner_mode:=private.hub_is_owner(me); teacher_mode:=private.hub_is_teacher(me);
 return jsonb_build_object(
  'role',case when owner_mode then 'owner' when teacher_mode then 'teacher' else 'student' end,
  'classes',coalesce((select jsonb_agg(jsonb_build_object(
    'id',c.id,'name',c.name,'color',c.color,'icon',c.icon,'archived',c.archived,
    'students',(select count(*) from private.hub_members m where m.class_id=c.id),
    'tests',(select count(*) from public.units u where u.class_id=c.id and u.kind='Test' and not u.archived),
    'assignments',(select count(*) from public.units u where u.class_id=c.id and u.kind='Assignment' and not u.archived),
    'items',coalesce((select jsonb_agg(jsonb_build_object('id',u.id,'title',u.title,'kind',u.kind,'due',u.due,'questions',(select count(*) from public.questions q where q.unit=u.id)) order by u.due nulls last,u.title) from public.units u where u.class_id=c.id and not u.archived),'[]'::jsonb)
  ) order by c.name) from private.hub_classes c
   where owner_mode or exists(select 1 from private.hub_teacher_classes tc where tc.class_id=c.id and tc.teacher_id=me)
   ),'[]'::jsonb),
  'students',case when owner_mode or teacher_mode then coalesce((
    select jsonb_agg(jsonb_build_object('id',p.id,'username',p.username,'points',p.points,'admin',p.admin,'classes',(
      select coalesce(jsonb_agg(c.name order by c.name),'[]'::jsonb)
      from private.hub_members m join private.hub_classes c on c.id=m.class_id
      where m.uid=p.id and (owner_mode or exists(select 1 from private.hub_teacher_classes tc where tc.class_id=c.id and tc.teacher_id=me))
    )) order by p.username)
    from public.profiles p where exists(select 1 from private.hub_members m join private.hub_classes c on c.id=m.class_id
       where m.uid=p.id and (owner_mode or exists(select 1 from private.hub_teacher_classes tc where tc.class_id=c.id and tc.teacher_id=me)))
  ),'[]'::jsonb) else '[]'::jsonb end,
  'teacher_roles',case when owner_mode then coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'username',p.username,'granted_at',tr.granted_at,'classes',(
    select coalesce(jsonb_agg(c.name order by c.name),'[]'::jsonb) from private.hub_teacher_classes tc join private.hub_classes c on c.id=tc.class_id where tc.teacher_id=p.id
  )) order by p.username) from private.hub_teacher_roles tr join public.profiles p on p.id=tr.uid),'[]'::jsonb) else '[]'::jsonb end
 );
end $$;
revoke all on function public.hub_role_dashboard() from public, anon;
grant execute on function public.hub_role_dashboard() to authenticated;

create or replace function public.hub_owner_roles(operation text, p jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare me uuid:=auth.uid(); target uuid; cls uuid;
begin
 if not private.hub_is_owner(me) then raise exception 'Owner access required'; end if;
 target:=nullif(p->>'uid','')::uuid;
 if operation='grant_teacher' then
   if target is null or not exists(select 1 from public.profiles where id=target) then raise exception 'Student account not found'; end if;
   insert into private.hub_teacher_roles(uid,granted_by) values(target,me) on conflict(uid) do nothing;
   return jsonb_build_object('ok',true);
 elsif operation='revoke_teacher' then
   if target is null then raise exception 'Teacher account required'; end if;
   delete from private.hub_teacher_classes where teacher_id=target;
   delete from private.hub_teacher_roles where uid=target;
   return jsonb_build_object('ok',true);
 elsif operation='assign_class' then
   cls:=nullif(p->>'class_id','')::uuid;
   if target is null or cls is null or not exists(select 1 from private.hub_teacher_roles where uid=target) then raise exception 'Select a teacher and class'; end if;
   insert into private.hub_teacher_classes(class_id,teacher_id,assigned_by) values(cls,target,me) on conflict do nothing;
   return jsonb_build_object('ok',true);
 elsif operation='unassign_class' then
   cls:=nullif(p->>'class_id','')::uuid;
   delete from private.hub_teacher_classes where class_id=cls and teacher_id=target;
   return jsonb_build_object('ok',true);
 else raise exception 'Unknown owner role operation';
 end if;
end $$;
revoke all on function public.hub_owner_roles(text,jsonb) from public, anon;
grant execute on function public.hub_owner_roles(text,jsonb) to authenticated;

create or replace function public.hub_teacher_manage(operation text, p jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path=''
as $$
declare me uuid:=auth.uid(); target uuid; cls uuid; unit_id text; class_name text; class_color text; class_icon text;
begin
 if not private.hub_is_teacher(me) then raise exception 'Teacher access required'; end if;
 if operation='create_class' then
   if length(trim(coalesce(p->>'name',''))) not between 1 and 60 then raise exception 'Enter a class name'; end if;
   class_color:=coalesce(p->>'color','#6788f5');
   if class_color !~ '^#[0-9A-Fa-f]{6}$' then raise exception 'Invalid class color'; end if;
   cls:=gen_random_uuid();
   insert into private.hub_classes(id,name,color,icon) values(cls,trim(p->>'name'),class_color,left(coalesce(p->>'icon','science'),30));
   insert into private.hub_teacher_classes(class_id,teacher_id,assigned_by) values(cls,me,me);
   return jsonb_build_object('ok',true,'id',cls);
 elsif operation='save_unit' then
   cls:=nullif(p->>'class_id','')::uuid;
   if not private.hub_access(me,cls) or not exists(select 1 from private.hub_teacher_classes where class_id=cls and teacher_id=me) then raise exception 'Assigned class required'; end if;
   select name into class_name from private.hub_classes where id=cls and not archived;
   if not found then raise exception 'Class not found'; end if;
   if length(trim(coalesce(p->>'title',''))) not between 1 and 160 then raise exception 'Enter a title'; end if;
   if p->>'kind' not in ('Test','Assignment') then raise exception 'Invalid type'; end if;
   unit_id:=coalesce(nullif(p->>'id',''),gen_random_uuid()::text);
   insert into public.units(id,title,class_name,class_id,due,archived,kind)
   values(unit_id,trim(p->>'title'),class_name,cls,nullif(p->>'due','')::date,false,p->>'kind')
   on conflict(id) do update set title=excluded.title,due=excluded.due,kind=excluded.kind
   where public.units.class_id=cls;
   if not found then raise exception 'Study item not found in your assigned class'; end if;
   return jsonb_build_object('ok',true,'id',unit_id);
 elsif operation='save_question' then
   cls:=nullif(p->>'class_id','')::uuid;
   unit_id:=p->>'unit';
   if not private.hub_access(me,cls) or not exists(select 1 from private.hub_teacher_classes where class_id=cls and teacher_id=me) then raise exception 'Assigned class required'; end if;
   if not exists(select 1 from public.units where id=unit_id and class_id=cls and kind='Test' and not archived) then raise exception 'Test not found in your assigned class'; end if;
   if length(trim(coalesce(p->>'prompt','')))<1 or length(trim(coalesce(p->>'topic','')))<1 or length(trim(coalesce(p->>'explanation','')))<1 then raise exception 'Question, topic and explanation required'; end if;
   if jsonb_typeof(p->'options') is distinct from 'array' or jsonb_array_length(p->'options')<>4 or (select count(distinct trim(v)) from jsonb_array_elements_text(p->'options') v where trim(v)<>'')<>4 or not (p->'options' ? (p->>'answer')) then raise exception 'Four distinct choices including the correct answer are required'; end if;
   insert into public.questions(id,unit,topic,prompt,options,answer,explanation,translation,image_url,aliases,duel_enabled)
   values(coalesce(nullif(p->>'id',''),gen_random_uuid()::text),unit_id,trim(p->>'topic'),trim(p->>'prompt'),p->'options',p->>'answer',trim(p->>'explanation'),nullif(p->>'translation',''),nullif(p->>'image_url',''),coalesce(p->'aliases','[]'),coalesce((p->>'duel_enabled')::boolean,false))
   on conflict(id) do update set topic=excluded.topic,prompt=excluded.prompt,options=excluded.options,answer=excluded.answer,explanation=excluded.explanation,translation=excluded.translation,image_url=excluded.image_url,aliases=excluded.aliases,duel_enabled=excluded.duel_enabled
   where public.questions.unit=unit_id;
   if not found then raise exception 'Question not found in this test'; end if;
   return jsonb_build_object('ok',true);
 elsif operation='delete_question' then
   cls:=nullif(p->>'class_id','')::uuid; unit_id:=p->>'unit';
   if not private.hub_access(me,cls) or not exists(select 1 from private.hub_teacher_classes where class_id=cls and teacher_id=me) then raise exception 'Assigned class required'; end if;
   if not exists(select 1 from public.units where id=unit_id and class_id=cls) then raise exception 'Test not found'; end if;
   if exists(select 1 from public.attempts a where a.unit=unit_id and exists(select 1 from jsonb_array_elements(a.details) d where d->>'id'=p->>'id')) or exists(select 1 from public.earned where qid=p->>'id') then raise exception 'Question has saved results or mastery records and cannot be deleted'; end if;
   delete from public.questions where id=p->>'id' and unit=unit_id;
   return jsonb_build_object('ok',true);
 elsif operation='assign_student' then
   cls:=nullif(p->>'class_id','')::uuid;
   if not private.hub_access(me,cls) or not exists(select 1 from private.hub_teacher_classes where class_id=cls and teacher_id=me) then raise exception 'Assigned class required'; end if;
   if not exists(select 1 from public.profiles where id=(p->>'uid')::uuid and not admin) then raise exception 'Student account not found'; end if;
   insert into private.hub_members(class_id,uid) values(cls,(p->>'uid')::uuid) on conflict do nothing;
   return jsonb_build_object('ok',true);
 elsif operation='add_student_by_username' then
   cls:=nullif(p->>'class_id','')::uuid;
   if not private.hub_access(me,cls) or not exists(select 1 from private.hub_teacher_classes where class_id=cls and teacher_id=me) then raise exception 'Assigned class required'; end if;
   select id into target from public.profiles where lower(username)=lower(trim(p->>'username')) and not admin;
   if target is null then raise exception 'Student username not found'; end if;
   insert into private.hub_members(class_id,uid) values(cls,target) on conflict do nothing;
   return jsonb_build_object('ok',true);
 elsif operation='remove_student' then
   cls:=nullif(p->>'class_id','')::uuid;
   if not private.hub_access(me,cls) or not exists(select 1 from private.hub_teacher_classes where class_id=cls and teacher_id=me) then raise exception 'Assigned class required'; end if;
   delete from private.hub_members where class_id=cls and uid=(p->>'uid')::uuid;
   return jsonb_build_object('ok',true);
 else raise exception 'Unknown teacher operation';
 end if;
end $$;
revoke all on function public.hub_teacher_manage(text,jsonb) from public, anon;
grant execute on function public.hub_teacher_manage(text,jsonb) to authenticated;

commit;
