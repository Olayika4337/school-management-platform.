-- Student scholarship awards are stored as percentages and copied onto each invoice.
-- The invoice snapshot keeps historical billing accurate if a student's award changes later.

alter table public.students
  add column scholarship_percent numeric(5,2) not null default 0
  check (scholarship_percent between 0 and 100);

alter table public.invoices
  add column scholarship_percent numeric(5,2) not null default 0
  check (scholarship_percent between 0 and 100),
  add column scholarship_amount numeric(12,2) not null default 0
  check (scholarship_amount >= 0);

alter table public.invoices
  drop constraint invoices_check2,
  add constraint invoices_scholarship_not_over_balance
    check (scholarship_amount <= subtotal - discount_amount),
  add constraint invoices_scholarship_matches_percent
    check (
      scholarship_amount = round(
        (subtotal - discount_amount) * scholarship_percent / 100,
        2
      )
    ),
  add constraint invoices_total_after_scholarship
    check (
      total_amount = subtotal - discount_amount - scholarship_amount
    );

comment on column public.students.scholarship_percent is
  'Approved student scholarship percentage, from 0 to 100.';
comment on column public.invoices.scholarship_percent is
  'Scholarship percentage copied from the student record when the invoice is issued.';
comment on column public.invoices.scholarship_amount is
  'Currency value of the scholarship on this invoice; retained as a historical snapshot.';
