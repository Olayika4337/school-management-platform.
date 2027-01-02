-- Teacher classroom scope and class-wide teaching workflows.
-- Draft only: test on a staging Supabase project before applying in production.

create or replace function app.teacher_assigned_to_class(_school_id uuid, _class_id uuid)
returns boolean
language sql stable security definer
set search_path = public, pg_temp
set row_security = off
as $function$
  select exists (
    select 1
    from public.class_subject_assignments a
    join public.school_memberships m
      on m.school_id = a.school_id
     and m.user_id = a.teacher_user_id
     and m.role = 'teacher'
     and m.status = 'active'
    where a.school_id = _school_id
      and a.class_id = _class_id
      and a.teacher_user_id = auth.uid()
  );
$function$;

revoke all on function app.teacher_assigned_to_class(uuid,uuid) from public;
grant execute on function app.teacher_assigned_to_class(uuid,uuid) to authenticated;

-- Replace broad class directory access with assigned-class-only access for teachers.
drop policy if exists classes_school_member_read on public.classes;
create policy classes_school_member_read on public.classes
for select to authenticated using (
  app.is_school_staff(school_id)
  or app.teacher_assigned_to_class(school_id,id)
  or exists (
    select 1 from public.school_memberships m
    where m.school_id = classes.school_id
      and m.user_id = auth.uid()
      and m.status = 'active'
      and m.role in ('parent','student')
  )
);

drop policy if exists student_staff_or_verified_guardian_read on public.students;
create policy student_staff_or_verified_guardian_read on public.students
for select to authenticated using (
  app.is_school_staff(school_id)
  or (class_id is not null and app.teacher_assigned_to_class(school_id,class_id))
  or app.is_verified_guardian(school_id,id)
);

drop policy if exists teacher_assigned_class_subjects_read on public.class_subject_assignments;
create policy teacher_assigned_class_subjects_read on public.class_subject_assignments
for select to authenticated using (
  teacher_user_id = auth.uid()
  or app.is_school_staff(school_id)
);

create table if not exists public.class_work_items (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  class_id uuid not null,
  subject_id uuid not null,
  term_id uuid not null,
  created_by uuid not null references public.profiles(user_id) on delete restrict,
  work_type text not null check (work_type in ('assignment','class_test','continuous_assessment')),
  title text not null,
  instructions text,
  due_at timestamptz,
  starts_at timestamptz,
  duration_minutes integer check (duration_minutes is null or duration_minutes between 5 and 600),
  max_score numeric(8,2) check (max_score is null or max_score > 0),
  status text not null default 'draft' check (status in ('draft','published','closed','cancelled')),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict,
  foreign key (subject_id,school_id) references public.subjects(id,school_id) on delete restrict,
  foreign key (term_id,school_id) references public.terms(id,school_id) on delete restrict,
  unique (id,school_id)
);

create index if not exists class_work_items_class_due_idx
  on public.class_work_items(school_id,class_id,due_at desc);

alter table public.class_work_items enable row level security;

create policy class_work_items_assigned_teacher_read on public.class_work_items
for select to authenticated using (
  app.is_school_staff(school_id)
  or app.teacher_assigned_to_class(school_id,class_id)
  or (status = 'published' and exists (
    select 1
    from public.school_memberships m
    join public.students st
      on st.school_id = m.school_id
     and st.student_user_id = m.user_id
    where m.school_id = class_work_items.school_id
      and m.user_id = auth.uid()
      and m.status = 'active'
      and m.role = 'student'
      and st.status = 'active'
      and st.class_id = class_work_items.class_id
  ))
  or exists (
    select 1 from public.guardian_links g
    join public.students s on s.id = g.student_id and s.school_id = g.school_id
    where g.school_id = class_work_items.school_id
      and s.class_id = class_work_items.class_id
      and g.guardian_user_id = auth.uid()
      and g.status = 'active' and g.verified_at is not null
      and g.can_view_academics and class_work_items.status = 'published'
  )
);

create policy class_work_items_teacher_insert on public.class_work_items
for insert to authenticated with check (
  created_by = auth.uid()
  and app.teacher_assigned_to_class(school_id,class_id)
);

create policy class_work_items_teacher_update on public.class_work_items
for update to authenticated using (
  created_by = auth.uid()
  and app.teacher_assigned_to_class(school_id,class_id)
  and status in ('draft','published')
) with check (
  created_by = auth.uid()
  and app.teacher_assigned_to_class(school_id,class_id)
);

create table if not exists public.class_notices (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  class_id uuid not null,
  created_by uuid not null references public.profiles(user_id) on delete restrict,
  title text not null,
  body text not null,
  audience text not null default 'class_students_and_guardians'
    check (audience in ('class_students','class_guardians','class_students_and_guardians')),
  status text not null default 'draft' check (status in ('draft','published','withdrawn')),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict,
  unique (id,school_id)
);

create index if not exists class_notices_class_published_idx
  on public.class_notices(school_id,class_id,published_at desc)
  where status = 'published';

alter table public.class_notices enable row level security;

create policy class_notices_assigned_teacher_read on public.class_notices
for select to authenticated using (
  app.is_school_staff(school_id)
  or app.teacher_assigned_to_class(school_id,class_id)
  or (status = 'published' and exists (
    select 1
    from public.school_memberships m
    join public.students st
      on st.school_id = m.school_id
     and st.student_user_id = m.user_id
    where m.school_id = class_notices.school_id
      and m.user_id = auth.uid()
      and m.status = 'active'
      and m.role = 'student'
      and st.status = 'active'
      and st.class_id = class_notices.class_id
  ))
  or exists (
    select 1 from public.guardian_links g
    join public.students s on s.id = g.student_id and s.school_id = g.school_id
    where g.school_id = class_notices.school_id
      and s.class_id = class_notices.class_id
      and g.guardian_user_id = auth.uid()
      and g.status = 'active' and g.verified_at is not null
      and g.can_receive_notifications and class_notices.status = 'published'
  )
);

create policy class_notices_teacher_insert on public.class_notices
for insert to authenticated with check (
  created_by = auth.uid()
  and app.teacher_assigned_to_class(school_id,class_id)
);

create policy class_notices_teacher_update on public.class_notices
for update to authenticated using (
  created_by = auth.uid()
  and app.teacher_assigned_to_class(school_id,class_id)
  and status in ('draft','published')
) with check (
  created_by = auth.uid()
  and app.teacher_assigned_to_class(school_id,class_id)
);

-- One row per recipient lets a trusted server worker fan out a single class-wide
-- publish event into individual in-app/push deliveries without exposing recipients.
create table if not exists public.class_notification_deliveries (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  class_id uuid not null,
  notice_id uuid,
  work_item_id uuid,
  recipient_user_id uuid not null references public.profiles(user_id) on delete cascade,
  channel text not null default 'in_app' check (channel in ('in_app','push','sms','email')),
  status text not null default 'queued' check (status in ('queued','sent','failed','read')),
  queued_at timestamptz not null default now(),
  sent_at timestamptz,
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict,
  foreign key (notice_id,school_id) references public.class_notices(id,school_id) on delete cascade,
  foreign key (work_item_id,school_id) references public.class_work_items(id,school_id) on delete cascade,
  check ((notice_id is not null)::integer + (work_item_id is not null)::integer = 1)
);

alter table public.class_notification_deliveries enable row level security;

create policy class_notification_recipient_read on public.class_notification_deliveries
for select to authenticated using (recipient_user_id = auth.uid());

-- Delivery rows are written only by a trusted server-side publisher/worker.
-- No client insert/update/delete policies are intentionally granted.
