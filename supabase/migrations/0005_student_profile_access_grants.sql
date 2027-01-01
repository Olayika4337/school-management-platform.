-- Student profile permissions: explicit, class-scoped teacher access.
-- Draft migration only. Review and test on a staging Supabase project before rollout.
-- Permission changes must be performed by a trusted server-side workflow that writes audit_events.

alter table public.students
  add column if not exists student_user_id uuid references public.profiles(user_id) on delete set null;

create unique index if not exists students_student_user_school_unique
  on public.students(school_id,student_user_id)
  where student_user_id is not null;

create table if not exists public.student_profile_access_grants (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  teacher_user_id uuid not null references public.profiles(user_id) on delete cascade,
  class_id uuid not null,
  can_view_guardian_contacts boolean not null default false,
  can_view_health boolean not null default false,
  reason text not null,
  approved_by uuid not null references public.profiles(user_id) on delete restrict,
  starts_at timestamptz not null default now(),
  expires_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  check (expires_at is null or expires_at > starts_at),
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict
);

create index if not exists student_profile_access_teacher_scope_idx
  on public.student_profile_access_grants(school_id,teacher_user_id,class_id)
  where revoked_at is null;

alter table public.student_profile_access_grants enable row level security;

create or replace function app.teacher_has_student_profile_permission(
  _school_id uuid,
  _student_id uuid,
  _permission text
)
returns boolean
language sql stable security definer
set search_path = public, pg_temp
set row_security = off
as $function$
  select exists (
    select 1
    from public.students s
    join public.student_profile_access_grants g
      on g.school_id = s.school_id
     and g.class_id = s.class_id
     and g.teacher_user_id = auth.uid()
    join public.school_memberships m
      on m.school_id = g.school_id
     and m.user_id = g.teacher_user_id
     and m.role = 'teacher'
     and m.status = 'active'
    where s.school_id = _school_id
      and s.id = _student_id
      and s.status = 'active'
      and g.revoked_at is null
      and g.starts_at <= now()
      and (g.expires_at is null or g.expires_at > now())
      and ((_permission = 'guardian_contacts' and g.can_view_guardian_contacts)
        or (_permission = 'health' and g.can_view_health))
      and app.teacher_assigned_to_class(s.school_id,s.class_id)
  );
$function$;

revoke all on function app.teacher_has_student_profile_permission(uuid,uuid,text) from public;
grant execute on function app.teacher_has_student_profile_permission(uuid,uuid,text) to authenticated;

create policy profile_access_grants_admin_or_teacher_read
on public.student_profile_access_grants
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  or teacher_user_id = auth.uid()
);

-- Teachers may read guardian-link contact fields only while an explicit,
-- time-bounded management grant is active for the student's assigned class.
drop policy if exists teacher_granted_student_guardian_contacts_read on public.guardian_links;
create policy teacher_granted_student_guardian_contacts_read
on public.guardian_links
for select to authenticated using (
  app.teacher_has_student_profile_permission(school_id,student_id,'guardian_contacts')
);

-- Students may read only their own student row after a verified account link is set.
drop policy if exists student_staff_or_verified_guardian_read on public.students;
create policy student_staff_or_verified_guardian_read on public.students
for select to authenticated using (
  app.is_school_staff(school_id)
  or (class_id is not null and app.teacher_assigned_to_class(school_id,class_id))
  or app.is_verified_guardian(school_id,id)
  or student_user_id = auth.uid()
);

-- Students may read their own health record; verified guardians need the explicit
-- can_view_health flag; teachers need an active, class-scoped management grant.
drop policy if exists student_health_authorised_read on public.student_health_records;
create policy student_health_authorised_read on public.student_health_records
for select to authenticated using (
  exists (
    select 1 from public.students s
    where s.id = student_health_records.student_id
      and s.school_id = student_health_records.school_id
      and s.student_user_id = auth.uid()
  )
  or app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  or exists (
    select 1 from public.guardian_links g
    where g.school_id = student_health_records.school_id
      and g.student_id = student_health_records.student_id
      and g.guardian_user_id = auth.uid()
      and g.status = 'active'
      and g.verified_at is not null
      and g.can_view_health
  )
  or app.teacher_has_student_profile_permission(school_id,student_id,'health')
);

comment on table public.student_profile_access_grants is
  'Time-bounded class-scoped teacher access grants. Grant/revoke writes must use a trusted audited server-side workflow.';
comment on column public.students.student_user_id is
  'Verified student account link. Set only by school-controlled provisioning, never by name matching or student self-selection.';
