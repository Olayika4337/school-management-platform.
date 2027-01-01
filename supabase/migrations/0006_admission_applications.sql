-- Admissions application records and management-only review.
-- Draft migration: do not deploy until reviewed and tested against the target Supabase project.

create table if not exists public.admission_applications (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  application_reference text not null,
  applicant_first_name text not null,
  applicant_last_name text not null,
  applicant_other_names text,
  date_of_birth date,
  class_applied_for text not null,
  academic_session_id uuid,
  guardian_name text not null,
  guardian_phone text,
  guardian_email text,
  status text not null default 'submitted'
    check (status in ('draft','submitted','under_review','documents_pending','assessment_scheduled','offer_issued','accepted','declined','withdrawn','enrolled')),
  office_notes text,
  reviewed_by uuid references public.profiles(user_id) on delete restrict,
  reviewed_at timestamptz,
  submitted_at timestamptz,
  enrolled_student_id uuid,
  created_by uuid references public.profiles(user_id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (academic_session_id,school_id)
    references public.academic_sessions(id,school_id) on delete restrict,
  foreign key (enrolled_student_id,school_id)
    references public.students(id,school_id) on delete restrict,
  unique (school_id,application_reference),
  unique (enrolled_student_id),
  check (status <> 'enrolled' or enrolled_student_id is not null)
);

create index if not exists admission_applications_queue_idx
  on public.admission_applications(school_id,status,created_at desc);

alter table public.admission_applications enable row level security;

create policy admission_applications_management_read
on public.admission_applications
for select to authenticated
using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
);

create policy admission_applications_management_insert
on public.admission_applications
for insert to authenticated
with check (
  app.has_school_role(school_id,array['owner','principal','vice_principal','support_staff']::public.school_role[])
  and created_by = auth.uid()
);

create policy admission_applications_management_update
on public.admission_applications
for update to authenticated
using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
)
with check (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
);

comment on table public.admission_applications is
  'School-scoped admissions queue. Guardian contact data is restricted to authorised admissions and school leadership roles. Public application submission requires a separate rate-limited server endpoint and abuse controls.';
comment on column public.admission_applications.office_notes is
  'Internal admissions notes only. Do not store medical or other highly sensitive child information here.';
