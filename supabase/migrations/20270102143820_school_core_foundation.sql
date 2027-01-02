-- SchoolSpace core identity and school-record foundation.
-- All exposed tables use RLS. Elevated school setup and approvals must be performed
-- through trusted administrative tooling, never from browser-supplied role metadata.

create table public.schools (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  timezone text not null default 'Africa/Lagos',
  created_at timestamptz not null default now()
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  school_id uuid references public.schools(id) on delete restrict,
  full_name text not null default '',
  role text not null default 'Parent'
    check (role in ('Parent','Pupil','Teacher','Driver','Accountant','Management','School Owner','Platform Admin')),
  account_status text not null default 'pending'
    check (account_status in ('pending','active','suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.class_groups (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete cascade,
  stage text not null,
  class_name text not null,
  arm text not null default '',
  academic_session text not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (school_id, class_name, arm, academic_session)
);

create table public.students (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete cascade,
  class_group_id uuid references public.class_groups(id) on delete set null,
  admission_number text not null,
  first_name text not null,
  last_name text not null,
  enrolment_status text not null default 'Active'
    check (enrolment_status in ('Active','On hold','Withdrawn')),
  created_at timestamptz not null default now(),
  unique (school_id, admission_number)
);

create table public.guardian_links (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.students(id) on delete cascade,
  guardian_id uuid not null references public.profiles(id) on delete cascade,
  relationship text not null,
  status text not null default 'pending'
    check (status in ('pending','verified','rejected')),
  verified_by uuid references public.profiles(id) on delete set null,
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  unique (student_id, guardian_id),
  check (char_length(trim(relationship)) between 2 and 40)
);

create table public.staff_class_assignments (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references public.profiles(id) on delete cascade,
  class_group_id uuid not null references public.class_groups(id) on delete cascade,
  status text not null default 'active'
    check (status in ('active','inactive')),
  created_at timestamptz not null default now(),
  unique (staff_id, class_group_id)
);

create index students_school_class_idx on public.students(school_id, class_group_id);
create index guardian_links_guardian_status_idx on public.guardian_links(guardian_id, status);
create index staff_assignments_staff_status_idx on public.staff_class_assignments(staff_id, status);

alter table public.schools enable row level security;
alter table public.profiles enable row level security;
alter table public.class_groups enable row level security;
alter table public.students enable row level security;
alter table public.guardian_links enable row level security;
alter table public.staff_class_assignments enable row level security;

revoke all on public.schools, public.profiles, public.class_groups, public.students,
  public.guardian_links, public.staff_class_assignments from anon, authenticated;

grant select on public.schools, public.profiles, public.class_groups, public.students,
  public.guardian_links, public.staff_class_assignments to authenticated;
grant insert on public.profiles, public.guardian_links to authenticated;
grant update (full_name) on public.profiles to authenticated;

create policy "Users can read their own profile"
on public.profiles for select to authenticated
using (id = (select auth.uid()));

create policy "Users can create their own parent profile"
on public.profiles for insert to authenticated
with check (
  id = (select auth.uid())
  and role = 'Parent'
  and school_id is null
  and account_status = 'pending'
);

create policy "Users can update their own display name"
on public.profiles for update to authenticated
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

create policy "School members can read their school"
on public.schools for select to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.school_id = schools.id
      and p.account_status = 'active'
  )
);

create policy "School members can read class groups"
on public.class_groups for select to authenticated
using (
  exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.school_id = class_groups.school_id
      and p.account_status = 'active'
  )
);

create policy "Verified guardians and assigned staff can read student records"
on public.students for select to authenticated
using (
  exists (
    select 1 from public.guardian_links gl
    where gl.student_id = students.id
      and gl.guardian_id = (select auth.uid())
      and gl.status = 'verified'
  )
  or exists (
    select 1
    from public.staff_class_assignments sca
    join public.profiles p on p.id = sca.staff_id
    where sca.class_group_id = students.class_group_id
      and sca.status = 'active'
      and p.id = (select auth.uid())
      and p.school_id = students.school_id
      and p.account_status = 'active'
  )
);

create policy "Guardians can read their own link requests"
on public.guardian_links for select to authenticated
using (guardian_id = (select auth.uid()));

create policy "Guardians can submit pending link requests"
on public.guardian_links for insert to authenticated
with check (
  guardian_id = (select auth.uid())
  and status = 'pending'
  and verified_by is null
  and verified_at is null
);

create policy "Staff can read their own class assignments"
on public.staff_class_assignments for select to authenticated
using (staff_id = (select auth.uid()));
