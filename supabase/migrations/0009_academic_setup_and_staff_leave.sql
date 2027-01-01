-- Academic configuration metadata and staff leave requests.
-- Draft only; deploy after staging validation and audited RPC implementation.

alter table public.classes
  add column if not exists arm_label text,
  add column if not exists room_label text,
  add column if not exists planned_capacity smallint
    check (planned_capacity is null or planned_capacity between 1 and 100);

create table if not exists public.staff_leave_requests (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  staff_user_id uuid not null references public.profiles(user_id) on delete restrict,
  leave_type text not null
    check (leave_type in ('annual','personal','study','unpaid','other')),
  starts_on date not null,
  ends_on date not null,
  reason text not null,
  status text not null default 'pending'
    check (status in ('pending','approved','declined','cancelled')),
  requested_by uuid not null references public.profiles(user_id) on delete restrict,
  decided_by uuid references public.profiles(user_id) on delete restrict,
  decision_note text,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_on >= starts_on),
  check ((status in ('approved','declined')) = (decided_at is not null and decided_by is not null))
);
create index if not exists staff_leave_requests_review_idx
  on public.staff_leave_requests(school_id,status,starts_on);
create index if not exists staff_leave_requests_staff_idx
  on public.staff_leave_requests(school_id,staff_user_id,starts_on desc);

alter table public.staff_leave_requests enable row level security;

drop policy if exists staff_leave_requests_read on public.staff_leave_requests;
create policy staff_leave_requests_read on public.staff_leave_requests
for select to authenticated using (
  staff_user_id = auth.uid()
  or app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
);

drop policy if exists staff_leave_requests_insert on public.staff_leave_requests;
create policy staff_leave_requests_insert on public.staff_leave_requests
for insert to authenticated with check (
  requested_by = auth.uid()
  and staff_user_id = auth.uid()
  and app.has_school_role(school_id,array['teacher','bursar','accountant','librarian','transport_manager','support_staff','vice_principal','principal','owner']::public.school_role[])
);

drop policy if exists staff_leave_requests_decide on public.staff_leave_requests;
create policy staff_leave_requests_decide on public.staff_leave_requests
for update to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  and status = 'pending'
) with check (
  app.has_school_role(school_id,array['owner','principal','vice_principal']::public.school_role[])
  and decided_by = auth.uid()
  and status in ('approved','declined')
);

comment on table public.staff_leave_requests is
  'School-scoped leave workflow. Decisions and any payroll impact require audited server-side processing.';
comment on column public.classes.planned_capacity is
  'Planned room capacity only; not a substitute for current enrolment counts or safeguarding limits.';
