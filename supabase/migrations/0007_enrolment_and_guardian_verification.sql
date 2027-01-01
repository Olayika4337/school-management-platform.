-- Enrolment, class placement history and verified guardian invitation workflow.
-- Draft only: review and test against a staging Supabase project before deployment.
-- All writes are intended to run through trusted server-side functions with audit logging.

create table if not exists public.student_enrolment_events (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  student_id uuid not null,
  event_type text not null check (event_type in ('enrolled','class_placed','class_transferred','withdrawn','reactivated')),
  from_class_id uuid,
  to_class_id uuid,
  admission_number text,
  effective_on date not null default current_date,
  academic_session_label text,
  reason text,
  recorded_by uuid not null references public.profiles(user_id) on delete restrict,
  created_at timestamptz not null default now(),
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  foreign key (from_class_id,school_id) references public.classes(id,school_id) on delete restrict,
  foreign key (to_class_id,school_id) references public.classes(id,school_id) on delete restrict,
  check (from_class_id is distinct from to_class_id)
);
create index if not exists student_enrolment_events_student_idx
  on public.student_enrolment_events(school_id,student_id,created_at desc);
alter table public.student_enrolment_events enable row level security;

-- Store only a cryptographic token hash. Raw invitation tokens must be generated,
-- delivered and verified by a trusted server endpoint and never written to this table.
create table if not exists public.guardian_link_invitations (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  student_id uuid not null,
  guardian_contact text not null,
  relationship text not null,
  token_hash text not null unique,
  invited_by uuid not null references public.profiles(user_id) on delete restrict,
  expires_at timestamptz not null,
  accepted_by uuid references public.profiles(user_id) on delete set null,
  verified_by uuid references public.profiles(user_id) on delete set null,
  verified_at timestamptz,
  status text not null default 'pending'
    check (status in ('pending','accepted_pending_verification','verified','expired','revoked')),
  created_at timestamptz not null default now(),
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  check (expires_at > created_at),
  check ((status = 'verified') = (verified_at is not null and verified_by is not null))
);
create index if not exists guardian_link_invitations_school_student_idx
  on public.guardian_link_invitations(school_id,student_id,created_at desc);
alter table public.guardian_link_invitations enable row level security;

-- No direct client policies are intentionally added. A trusted server workflow must:
-- 1) confirm the application is accepted and check duplicates within the school;
-- 2) create the student and enrolment event in one transaction;
-- 3) verify guardian identity through school-held evidence before activating guardian_links;
-- 4) write audit_events for enrolment, class placement and every guardian-link decision;
-- 5) never activate a guardian link solely because a name or phone number matches.
comment on table public.student_enrolment_events is
  'Append-only history of admission, class placement and status changes; write via audited server workflow.';
comment on table public.guardian_link_invitations is
  'Hashed, expiring guardian invitation records; guardian links remain inactive until school verification.';
