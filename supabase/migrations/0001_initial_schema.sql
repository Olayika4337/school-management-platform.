-- SchoolSpace multi-tenant foundation
-- Draft migration only: review against the selected Supabase project before deployment.
-- RLS is enabled with no permissive policies in this foundation migration (deny by default).
create extension if not exists pgcrypto;
create schema if not exists app;

create type public.school_division as enum ('primary','secondary','combined');
create type public.school_role as enum ('owner','principal','vice_principal','teacher','bursar','accountant','librarian','transport_manager','support_staff','parent','student');
create type public.record_status as enum ('active','inactive','archived');
create type public.payment_status as enum ('pending','confirmed','failed','reversed');

create table public.schools (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  division public.school_division not null,
  logo_url text,
  brand_primary text,
  brand_accent text,
  timezone text not null default 'Africa/Lagos',
  currency_code char(3) not null default 'NGN',
  contact_email text,
  contact_phone text,
  address text,
  profile jsonb not null default '{}'::jsonb,
  status public.record_status not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- One global identity can belong to several schools and link to several children.
create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.school_memberships (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  role public.school_role not null,
  status public.record_status not null default 'active',
  created_at timestamptz not null default now(),
  unique (school_id,user_id,role)
);
create index school_memberships_user_idx on public.school_memberships(user_id,school_id);

create table public.academic_sessions (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  name text not null,
  starts_on date not null,
  ends_on date not null,
  is_current boolean not null default false,
  check (ends_on >= starts_on),
  unique (school_id,name),
  unique (id,school_id)
);
create unique index one_current_session_per_school on public.academic_sessions(school_id) where is_current;

create table public.terms (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  session_id uuid not null,
  name text not null,
  starts_on date not null,
  ends_on date not null,
  check (ends_on >= starts_on),
  foreign key (session_id,school_id) references public.academic_sessions(id,school_id) on delete restrict,
  unique (id,school_id),
  unique (session_id,name)
);

create table public.classes (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  division public.school_division not null,
  name text not null,
  level_order smallint not null,
  status public.record_status not null default 'active',
  unique (id,school_id),
  unique (school_id,division,name)
);

create table public.subjects (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  name text not null,
  code text,
  unique (id,school_id),
  unique (school_id,name)
);

create table public.students (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  admission_number text not null,
  first_name text not null,
  last_name text not null,
  other_names text,
  date_of_birth date,
  student_user_id uuid references public.profiles(user_id) on delete set null,
  class_id uuid,
  status public.record_status not null default 'active',
  admitted_on date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict,
  unique (id,school_id),
  unique (school_id,admission_number)
);
create index students_school_class_idx on public.students(school_id,class_id,status);

create table public.guardian_links (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  student_id uuid not null,
  guardian_user_id uuid not null references public.profiles(user_id) on delete cascade,
  relationship text not null,
  can_view_academics boolean not null default true,
  can_view_finance boolean not null default false,
  can_receive_notifications boolean not null default true,
  verified_by uuid references public.profiles(user_id) on delete set null,
  verified_at timestamptz,
  status public.record_status not null default 'inactive',
  created_at timestamptz not null default now(),
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  unique (school_id,student_id,guardian_user_id)
);
create index guardian_links_guardian_idx on public.guardian_links(guardian_user_id,school_id,status);

create table public.staff_profiles (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  staff_number text not null,
  job_title text,
  hired_on date,
  status public.record_status not null default 'active',
  unique (school_id,user_id),
  unique (school_id,staff_number)
);

create table public.class_subject_assignments (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  class_id uuid not null,
  subject_id uuid not null,
  teacher_user_id uuid not null references public.profiles(user_id) on delete restrict,
  session_id uuid not null,
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict,
  foreign key (subject_id,school_id) references public.subjects(id,school_id) on delete restrict,
  foreign key (session_id,school_id) references public.academic_sessions(id,school_id) on delete restrict,
  unique (school_id,class_id,subject_id,session_id)
);

create table public.attendance_records (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  student_id uuid not null,
  class_id uuid not null,
  term_id uuid not null,
  attendance_date date not null,
  status text not null check (status in ('present','absent','late','excused')),
  recorded_by uuid not null references public.profiles(user_id) on delete restrict,
  note text,
  created_at timestamptz not null default now(),
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict,
  foreign key (term_id,school_id) references public.terms(id,school_id) on delete restrict,
  unique (school_id,student_id,attendance_date)
);

create table public.assessments (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  class_id uuid not null,
  subject_id uuid not null,
  term_id uuid not null,
  title text not null,
  assessment_type text not null,
  max_score numeric(8,2) not null check (max_score > 0),
  due_on date,
  created_by uuid not null references public.profiles(user_id) on delete restrict,
  foreign key (class_id,school_id) references public.classes(id,school_id) on delete restrict,
  foreign key (subject_id,school_id) references public.subjects(id,school_id) on delete restrict,
  foreign key (term_id,school_id) references public.terms(id,school_id) on delete restrict,
  unique (id,school_id)
);

create table public.assessment_scores (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  assessment_id uuid not null,
  student_id uuid not null,
  score numeric(8,2) not null check (score >= 0),
  teacher_comment text,
  entered_by uuid not null references public.profiles(user_id) on delete restrict,
  updated_at timestamptz not null default now(),
  foreign key (assessment_id,school_id) references public.assessments(id,school_id) on delete restrict,
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  unique (school_id,assessment_id,student_id)
);

create table public.fee_categories (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  name text not null,
  description text,
  is_active boolean not null default true,
  unique (id,school_id),
  unique (school_id,name)
);

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  student_id uuid not null,
  term_id uuid not null,
  invoice_number text not null,
  issued_on date not null default current_date,
  due_on date,
  status text not null default 'issued' check (status in ('draft','issued','part_paid','paid','void')),
  created_by uuid not null references public.profiles(user_id) on delete restrict,
  created_at timestamptz not null default now(),
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  foreign key (term_id,school_id) references public.terms(id,school_id) on delete restrict,
  unique (school_id,invoice_number),
  unique (id,school_id)
);

create table public.invoice_lines (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  invoice_id uuid not null,
  fee_category_id uuid not null,
  description text not null,
  amount numeric(12,2) not null check (amount >= 0),
  foreign key (invoice_id,school_id) references public.invoices(id,school_id) on delete restrict,
  foreign key (fee_category_id,school_id) references public.fee_categories(id,school_id) on delete restrict
);

-- Financial events are append-only by design. Corrections use reversal/adjustment entries.
create table public.payment_transactions (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  invoice_id uuid not null,
  amount numeric(12,2) not null check (amount > 0),
  currency_code char(3) not null default 'NGN',
  status public.payment_status not null default 'pending',
  channel text not null check (channel in ('online','bank_transfer','cash','pos','other')),
  provider_reference text,
  recorded_by uuid references public.profiles(user_id) on delete restrict,
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (invoice_id,school_id) references public.invoices(id,school_id) on delete restrict,
  unique (school_id,provider_reference),
  unique (id,school_id)
);

create table public.payment_adjustments (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  payment_id uuid not null,
  adjustment_type text not null check (adjustment_type in ('reversal','refund','correction')),
  amount numeric(12,2) not null check (amount > 0),
  reason text not null,
  approved_by uuid not null references public.profiles(user_id) on delete restrict,
  created_at timestamptz not null default now(),
  foreign key (payment_id,school_id) references public.payment_transactions(id,school_id) on delete restrict
);

create table public.announcements (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  title text not null,
  body text not null,
  audience text not null default 'all',
  published_at timestamptz,
  created_by uuid not null references public.profiles(user_id) on delete restrict,
  created_at timestamptz not null default now()
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  sender_user_id uuid not null references public.profiles(user_id) on delete restrict,
  recipient_user_id uuid not null references public.profiles(user_id) on delete restrict,
  student_id uuid,
  body text not null,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict
);
create index messages_inbox_idx on public.messages(school_id,recipient_user_id,created_at desc);

create table public.transport_vehicles (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  vehicle_label text not null,
  registration_number text not null,
  capacity integer check (capacity > 0),
  status public.record_status not null default 'active',
  unique (school_id,registration_number),
  unique (id,school_id)
);

create table public.transport_assignments (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  student_id uuid not null,
  vehicle_id uuid not null,
  route_name text not null,
  pickup_label text,
  dropoff_label text,
  active_from date,
  active_to date,
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  foreign key (vehicle_id,school_id) references public.transport_vehicles(id,school_id) on delete restrict,
  unique (school_id,student_id,vehicle_id)
);

-- Location events should be retained only as long as operationally and legally necessary.
-- Parent-facing access must be scoped to the child's active transport assignment.
create table public.vehicle_location_events (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  vehicle_id uuid not null,
  latitude numeric(9,6) not null check (latitude between -90 and 90),
  longitude numeric(9,6) not null check (longitude between -180 and 180),
  accuracy_m numeric(8,2),
  recorded_at timestamptz not null,
  source text not null check (source in ('driver_app','gps_device')),
  created_at timestamptz not null default now(),
  foreign key (vehicle_id,school_id) references public.transport_vehicles(id,school_id) on delete restrict
);
create index vehicle_location_latest_idx on public.vehicle_location_events(school_id,vehicle_id,recorded_at desc);

create table public.audit_events (
  id uuid primary key default gen_random_uuid(),
  school_id uuid references public.schools(id) on delete restrict,
  actor_user_id uuid references public.profiles(user_id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  reason text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index audit_events_school_time_idx on public.audit_events(school_id,created_at desc);

-- Enforce tenant isolation at the database boundary before any application rollout.
do $$
declare t text;
begin
  foreach t in array array[
    'schools','profiles','school_memberships','academic_sessions','terms','classes','subjects',
    'students','guardian_links','staff_profiles','class_subject_assignments','attendance_records',
    'assessments','assessment_scores','fee_categories','invoices','invoice_lines',
    'payment_transactions','payment_adjustments','announcements','messages','transport_vehicles',
    'transport_assignments','vehicle_location_events','audit_events'
  ] loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

comment on schema app is 'Reserved for reviewed tenant-aware security helper functions.';
comment on table public.guardian_links is 'School-verified relationship; inactive until verified by authorised school staff.';
comment on table public.payment_transactions is 'Append-only ledger event; never edit or delete confirmed financial events.';
comment on table public.vehicle_location_events is 'Sensitive live-location data; apply strict role and guardian-assignment policies plus retention controls.';
