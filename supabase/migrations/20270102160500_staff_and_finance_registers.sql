-- SchoolSpace staff directory and finance registers for the live core schema.
-- This is a forward-only migration for the existing schools/profiles/class_groups/students schema.
-- Client writes remain disabled until audited server-side workflows are implemented.

create schema if not exists app;

-- Composite keys ensure every staff, student, invoice, and payment row belongs
-- to the same school as its referenced record.
create unique index if not exists profiles_id_school_id_uidx
  on public.profiles(id, school_id);
create unique index if not exists students_id_school_id_uidx
  on public.students(id, school_id);

create table public.staff_profiles (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  profile_id uuid not null,
  staff_number text not null,
  job_title text not null,
  employment_type text not null default 'full_time'
    check (employment_type in ('full_time','part_time','contract','temporary')),
  hired_on date,
  employment_end_on date,
  status text not null default 'active'
    check (status in ('active','inactive','on_leave','ended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (profile_id, school_id)
    references public.profiles(id, school_id) on delete restrict,
  unique (school_id, staff_number),
  unique (school_id, profile_id),
  check (employment_end_on is null or hired_on is null or employment_end_on >= hired_on)
);

create index staff_profiles_school_status_idx
  on public.staff_profiles(school_id, status, job_title);

create table public.fee_categories (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  name text not null,
  description text,
  default_amount numeric(12,2) not null default 0 check (default_amount >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (id, school_id),
  unique (school_id, name)
);

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  student_id uuid not null,
  invoice_number text not null,
  academic_session text not null,
  issued_on date not null default current_date,
  due_on date,
  status text not null default 'draft'
    check (status in ('draft','issued','part_paid','paid','void')),
  subtotal numeric(12,2) not null default 0 check (subtotal >= 0),
  discount_amount numeric(12,2) not null default 0 check (discount_amount >= 0),
  total_amount numeric(12,2) not null default 0 check (total_amount >= 0),
  created_by uuid not null,
  created_at timestamptz not null default now(),
  foreign key (student_id, school_id)
    references public.students(id, school_id) on delete restrict,
  foreign key (created_by, school_id)
    references public.profiles(id, school_id) on delete restrict,
  unique (id, school_id),
  unique (school_id, invoice_number),
  check (due_on is null or due_on >= issued_on),
  check (discount_amount <= subtotal),
  check (total_amount = subtotal - discount_amount)
);

create index invoices_school_student_due_idx
  on public.invoices(school_id, student_id, due_on);

create table public.invoice_lines (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  invoice_id uuid not null,
  fee_category_id uuid not null,
  description text not null,
  quantity numeric(10,2) not null default 1 check (quantity > 0),
  unit_amount numeric(12,2) not null check (unit_amount >= 0),
  line_total numeric(12,2) generated always as (round(quantity * unit_amount, 2)) stored,
  created_at timestamptz not null default now(),
  foreign key (invoice_id, school_id)
    references public.invoices(id, school_id) on delete restrict,
  foreign key (fee_category_id, school_id)
    references public.fee_categories(id, school_id) on delete restrict
);

create index invoice_lines_invoice_idx on public.invoice_lines(school_id, invoice_id);

create table public.payment_transactions (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  invoice_id uuid not null,
  amount numeric(12,2) not null check (amount > 0),
  currency_code char(3) not null default 'NGN',
  status text not null default 'pending'
    check (status in ('pending','confirmed','failed','reversed')),
  channel text not null
    check (channel in ('online','bank_transfer','cash','pos','other')),
  provider_reference text,
  recorded_by uuid not null,
  confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (invoice_id, school_id)
    references public.invoices(id, school_id) on delete restrict,
  foreign key (recorded_by, school_id)
    references public.profiles(id, school_id) on delete restrict,
  unique (id, school_id),
  unique (school_id, provider_reference)
);

create index payments_school_invoice_confirmed_idx
  on public.payment_transactions(school_id, invoice_id, confirmed_at)
  where status = 'confirmed';

create table public.payment_adjustments (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  payment_id uuid not null,
  adjustment_type text not null
    check (adjustment_type in ('reversal','refund','correction')),
  amount numeric(12,2) not null check (amount > 0),
  reason text not null check (char_length(trim(reason)) between 3 and 500),
  approved_by uuid not null,
  created_at timestamptz not null default now(),
  foreign key (payment_id, school_id)
    references public.payment_transactions(id, school_id) on delete restrict,
  foreign key (approved_by, school_id)
    references public.profiles(id, school_id) on delete restrict
);

create table public.expense_categories (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  name text not null,
  description text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (id, school_id),
  unique (school_id, name)
);

create table public.expenses (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  expense_category_id uuid not null,
  expense_number text not null,
  description text not null,
  vendor_name text,
  amount numeric(12,2) not null check (amount > 0),
  currency_code char(3) not null default 'NGN',
  payment_method text not null
    check (payment_method in ('cash','bank_transfer','pos','other')),
  payment_reference text,
  incurred_on date not null default current_date,
  status text not null default 'recorded'
    check (status in ('recorded','void')),
  recorded_by uuid not null,
  created_at timestamptz not null default now(),
  foreign key (expense_category_id, school_id)
    references public.expense_categories(id, school_id) on delete restrict,
  foreign key (recorded_by, school_id)
    references public.profiles(id, school_id) on delete restrict,
  unique (school_id, expense_number)
);

create index expenses_school_date_idx on public.expenses(school_id, incurred_on desc);

create table public.finance_audit_events (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  actor_profile_id uuid,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  reason text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  foreign key (actor_profile_id, school_id)
    references public.profiles(id, school_id) on delete restrict
);

create index finance_audit_school_time_idx
  on public.finance_audit_events(school_id, created_at desc);

-- A narrowly scoped helper grants finance reads only to an active finance
-- administrator in the same school. It never grants write access.
create or replace function app.can_read_school_finance(_school_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.school_id = _school_id
      and p.account_status = 'active'
      and p.role in ('School Owner', 'Management', 'Accountant')
  );
$$;

create or replace function app.can_read_school_staff(_school_id uuid, _profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.school_id = _school_id
      and p.account_status = 'active'
      and (
        p.id = _profile_id
        or p.role in ('School Owner', 'Management')
      )
  );
$$;

revoke all on schema app from public, anon;
grant usage on schema app to authenticated;
revoke all on function app.can_read_school_finance(uuid) from public, anon;
revoke all on function app.can_read_school_staff(uuid, uuid) from public, anon;
grant execute on function app.can_read_school_finance(uuid) to authenticated;
grant execute on function app.can_read_school_staff(uuid, uuid) to authenticated;

-- Exposed tables always have RLS. Explicit grants are paired with row policies.
do $$
declare t text;
begin
  foreach t in array array[
    'staff_profiles','fee_categories','invoices','invoice_lines',
    'payment_transactions','payment_adjustments','expense_categories',
    'expenses','finance_audit_events'
  ] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on table public.%I from anon, authenticated', t);
  end loop;
end $$;

grant select on public.staff_profiles to authenticated;
create policy staff_profiles_scoped_read on public.staff_profiles
for select to authenticated
using (app.can_read_school_staff(school_id, profile_id));

grant select on public.fee_categories, public.invoices, public.invoice_lines,
  public.payment_transactions, public.payment_adjustments,
  public.expense_categories, public.expenses, public.finance_audit_events
to authenticated;

create policy fee_categories_finance_read on public.fee_categories
for select to authenticated using (app.can_read_school_finance(school_id));
create policy invoices_finance_read on public.invoices
for select to authenticated using (app.can_read_school_finance(school_id));
create policy invoice_lines_finance_read on public.invoice_lines
for select to authenticated using (app.can_read_school_finance(school_id));
create policy payment_transactions_finance_read on public.payment_transactions
for select to authenticated using (app.can_read_school_finance(school_id));
create policy payment_adjustments_finance_read on public.payment_adjustments
for select to authenticated using (app.can_read_school_finance(school_id));
create policy expense_categories_finance_read on public.expense_categories
for select to authenticated using (app.can_read_school_finance(school_id));
create policy expenses_finance_read on public.expenses
for select to authenticated using (app.can_read_school_finance(school_id));
create policy finance_audit_events_finance_read on public.finance_audit_events
for select to authenticated using (app.can_read_school_finance(school_id));

-- No INSERT, UPDATE, or DELETE policies are created. Writes must be added
-- through reviewed, transactional RPCs that also record finance_audit_events.
comment on table public.payment_transactions is
  'Financial ledger. Client writes are blocked; add verified payment RPCs before production use.';
comment on table public.expenses is
  'School expense register. Client writes are blocked pending audited finance workflows.';
