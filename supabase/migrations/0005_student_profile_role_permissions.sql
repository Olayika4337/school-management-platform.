-- Permissioned access to student profile contacts and health details.
-- Draft migration only: validate on staging after reviewing the deployed schema.
-- Never treat a front-end role switcher as authorization; all access uses auth.uid().

alter table public.students
  add column if not exists student_user_id uuid references public.profiles(user_id) on delete set null;

create unique index if not exists students_student_user_unique
  on public.students(student_user_id)
  where student_user_id is not null;

create table if not exists public.student_sensitive_access_grants (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  student_id uuid not null,
  grantee_user_id uuid not null references public.profiles(user_id) on delete cascade,
  can_view_contacts boolean not null default false,
  can_view_health boolean not null default false,
  reason text not null,
  granted_by uuid not null references public.profiles(user_id) on delete restrict,
  granted_at timestamptz not null default now(),
  expires_at timestamptz,
  revoked_at timestamptz,
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  check (can_view_contacts or can_view_health),
  check (expires_at is null or expires_at > granted_at),
  unique (id,school_id)
);

create index if not exists student_sensitive_grants_lookup_idx
  on public.student_sensitive_access_grants(school_id,student_id,grantee_user_id)
  where revoked_at is null;

alter table public.student_sensitive_access_grants enable row level security;

create policy student_sensitive_grants_admin_read
on public.student_sensitive_access_grants
for select to authenticated
using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  or grantee_user_id = auth.uid()
);

-- This function is the single check used by contact and health policies.
create or replace function app.has_student_sensitive_access(
  _school_id uuid,
  _student_id uuid,
  _permission text
)
returns boolean
language sql stable security definer
set search_path = public, app, pg_temp
set row_security = off
as $function$
  select exists (
    select 1
    from public.student_sensitive_access_grants g
    join public.students s
      on s.id = g.student_id and s.school_id = g.school_id
    where g.school_id = _school_id
      and g.student_id = _student_id
      and g.grantee_user_id = auth.uid()
      and g.revoked_at is null
      and (g.expires_at is null or g.expires_at > now())
      and (
        (_permission = 'contacts' and g.can_view_contacts)
        or (_permission = 'health' and g.can_view_health)
      )
      and app.teacher_assigned_to_class(s.school_id,s.class_id)
  );
$function$;

revoke all on function app.has_student_sensitive_access(uuid,uuid,text) from public;
grant execute on function app.has_student_sensitive_access(uuid,uuid,text) to authenticated;

-- Students can read only their own student row once the school has linked
-- their authenticated account to that record.
drop policy if exists student_staff_or_verified_guardian_read on public.students;
create policy student_staff_or_verified_guardian_read on public.students
for select to authenticated using (
  app.is_school_staff(school_id)
  or (class_id is not null and app.teacher_assigned_to_class(school_id,class_id))
  or app.is_verified_guardian(school_id,id)
  or student_user_id = auth.uid()
);

-- A teacher can resolve guardian contacts only for an assigned student and
-- only while a school-approved contact grant is active.
drop policy if exists teacher_granted_student_guardian_contacts_read on public.guardian_links;
create policy teacher_granted_student_guardian_contacts_read
on public.guardian_links
for select to authenticated using (
  app.has_student_sensitive_access(school_id,student_id,'contacts')
);

-- Replace the earlier health policy with student-self, verified guardian,
-- authorised leadership and explicitly granted assigned-teacher access.
drop policy if exists student_health_authorised_read on public.student_health_records;
create policy student_health_authorised_read
on public.student_health_records
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  or exists (
    select 1 from public.students s
    where s.id = student_health_records.student_id
      and s.school_id = student_health_records.school_id
      and s.student_user_id = auth.uid()
  )
  or exists (
    select 1 from public.guardian_links g
    where g.school_id = student_health_records.school_id
      and g.student_id = student_health_records.student_id
      and g.guardian_user_id = auth.uid()
      and g.status = 'active'
      and g.verified_at is not null
      and g.can_view_health
  )
  or app.has_student_sensitive_access(school_id,student_id,'health')
);

comment on column public.students.student_user_id is
  'Authenticated pupil account linked and verified by school administration; enables self-only profile and health access.';

comment on table public.student_sensitive_access_grants is
  'Time-bounded, reasoned permissions for assigned teachers to view student guardian contacts and/or health records. Grants are created and revoked only through an audited management workflow.';

-- Deliberately no client INSERT/UPDATE/DELETE policy for grants or health records.
-- A trusted server-side workflow must verify the manager, write an audit event,
-- and create/revoke grants. A pupil account must be linked by school staff.
