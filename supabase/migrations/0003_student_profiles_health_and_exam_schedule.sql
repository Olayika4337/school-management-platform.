-- Student biodata, restricted medical records, guardian permissions and exam schedules.
-- Draft migration: review and test in a non-production Supabase project before rollout.

alter table public.students
  add column if not exists home_address text,
  add column if not exists photo_storage_path text;

-- Guardian contact numbers already live on public.profiles.phone.
-- Health access is a separate, explicit permission and defaults to denied.
alter table public.guardian_links
  add column if not exists can_view_health boolean not null default false;

create table if not exists public.student_health_records (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  student_id uuid not null,
  allergies text,
  medical_conditions text,
  medication_instructions text,
  emergency_contact_name text,
  emergency_contact_phone text,
  notes text,
  recorded_by uuid not null references public.profiles(user_id) on delete restrict,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  unique (id,school_id)
);

create index if not exists student_health_student_idx
  on public.student_health_records(school_id,student_id,created_at desc);

alter table public.student_health_records enable row level security;

create policy student_health_authorised_read on public.student_health_records
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  or exists (
    select 1 from public.guardian_links g
    where g.school_id = student_health_records.school_id
      and g.student_id = student_health_records.student_id
      and g.guardian_user_id = auth.uid()
      and g.status = 'active'
      and g.verified_at is not null
      and g.can_view_health
  )
);

-- The profile phone field is the guardian contact number; guardian links remain
-- school-verified before any guardian can access a child's record.
comment on column public.profiles.phone is 'Verified account contact phone; used for parent/guardian contact details.';
comment on column public.students.home_address is 'Sensitive student home address; expose only through authorised student-record workflows.';
comment on column public.students.photo_storage_path is 'Private object path for the student profile image; do not use a public bucket.';
comment on table public.student_health_records is 'Highly sensitive child health information. Read access is restricted; all writes must use audited server-side workflows.';

create table if not exists public.exam_schedule_items (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  term_id uuid not null,
  class_id uuid not null,
  subject_id uuid not null,
  assessment_type text not null check (assessment_type in ('examination','class_test','continuous_assessment')),
  title text not null,
  starts_at timestamptz not null,
  duration_minutes integer not null check (duration_minutes between 5 and 600),
  venue text,
  instructions text,
  status text not null default 'draft' check (status in ('draft','published','cancelled')),
  created_by uuid not null references public.profiles(user_id) on delete restrict,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (term_id,school_id) references public.terms(id,school_id) on delete restrict,
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict,
  foreign key (subject_id,school_id) references public.subjects(id,school_id) on delete restrict,
  unique (id,school_id)
);

create index if not exists exam_schedule_class_time_idx
  on public.exam_schedule_items(school_id,class_id,starts_at)
  where status = 'published';

alter table public.exam_schedule_items enable row level security;

create policy published_exam_schedule_school_access on public.exam_schedule_items
for select to authenticated using (
  status = 'published' and (
    app.is_school_staff(school_id)
    or app.is_assigned_teacher(school_id,class_id)
    or exists (
      select 1 from public.guardian_links g
      join public.students s on s.id = g.student_id and s.school_id = g.school_id
      where g.school_id = exam_schedule_items.school_id
        and s.class_id = exam_schedule_items.class_id
        and g.guardian_user_id = auth.uid()
        and g.status = 'active'
        and g.verified_at is not null
        and g.can_view_academics
    )
  )
);

-- Deliberately no direct client write policies. Profile, health, photo and
-- timetable changes must be implemented through authenticated, audited workflows.
