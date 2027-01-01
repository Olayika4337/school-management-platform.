-- Staff HR extensions and approval-gated teaching assignment requests.
-- Draft only: validate policies and transactional RPCs in staging before deployment.

alter table public.staff_profiles
  add column if not exists employment_type text
    check (employment_type is null or employment_type in ('full_time','part_time','contract','temporary')),
  add column if not exists employment_end_on date,
  add column if not exists hr_notes text,
  add column if not exists updated_at timestamptz not null default now();

create table if not exists public.teaching_assignment_requests (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  teacher_user_id uuid not null references public.profiles(user_id) on delete restrict,
  class_id uuid not null,
  subject_id uuid not null,
  session_id uuid not null,
  request_type text not null default 'assign'
    check (request_type in ('assign','change','end')),
  status text not null default 'pending'
    check (status in ('pending','approved','declined','cancelled')),
  reason text not null,
  requested_by uuid not null references public.profiles(user_id) on delete restrict,
  decided_by uuid references public.profiles(user_id) on delete restrict,
  decision_note text,
  effective_on date,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict,
  foreign key (subject_id,school_id) references public.subjects(id,school_id) on delete restrict,
  foreign key (session_id,school_id) references public.academic_sessions(id,school_id) on delete restrict,
  check ((status in ('approved','declined')) = (decided_at is not null and decided_by is not null))
);
create index if not exists teaching_assignment_requests_review_idx
  on public.teaching_assignment_requests(school_id,status,created_at desc);
create index if not exists teaching_assignment_requests_teacher_idx
  on public.teaching_assignment_requests(school_id,teacher_user_id,session_id);

alter table public.staff_profiles enable row level security;
alter table public.teaching_assignment_requests enable row level security;

drop policy if exists staff_profiles_leadership_read on public.staff_profiles;
create policy staff_profiles_leadership_read on public.staff_profiles
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  or user_id = auth.uid()
);

drop policy if exists teaching_assignment_requests_read on public.teaching_assignment_requests;
create policy teaching_assignment_requests_read on public.teaching_assignment_requests
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  or teacher_user_id = auth.uid()
);

drop policy if exists teaching_assignment_requests_leadership_insert on public.teaching_assignment_requests;
create policy teaching_assignment_requests_leadership_insert on public.teaching_assignment_requests
for insert to authenticated with check (
  requested_by = auth.uid()
  and app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
);

drop policy if exists teaching_assignment_requests_leadership_update on public.teaching_assignment_requests;
create policy teaching_assignment_requests_leadership_update on public.teaching_assignment_requests
for update to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  and status = 'pending'
) with check (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  and decided_by = auth.uid()
  and status in ('approved','declined')
);

-- Approved requests must be applied to class_subject_assignments by a trusted,
-- transactional server function that validates the active session and writes
-- an audit_events row. Clients must never bypass approval by editing assignments.
comment on table public.teaching_assignment_requests is
  'Approval queue for teacher/class/subject allocation. Apply approved changes through audited server-side transaction.';
comment on column public.staff_profiles.hr_notes is
  'Restricted HR notes. Do not store health, banking, identity-document or other highly sensitive data here.';
