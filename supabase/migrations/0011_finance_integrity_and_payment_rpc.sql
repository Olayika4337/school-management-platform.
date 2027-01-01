-- Finance integrity hardening.
-- Apply only after testing the full migration chain in a staging project.
-- Payments are append-only. A correction is a separately authorised adjustment.
create or replace function app.prevent_financial_event_mutation()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  raise exception 'Financial history is append-only; record a reversal or adjustment instead.';
end;
$$;

drop trigger if exists payment_transactions_no_update on public.payment_transactions;
create trigger payment_transactions_no_update
before update or delete on public.payment_transactions
for each row execute function app.prevent_financial_event_mutation();

drop trigger if exists payment_adjustments_no_update on public.payment_adjustments;
create trigger payment_adjustments_no_update
before update or delete on public.payment_adjustments
for each row execute function app.prevent_financial_event_mutation();

create index if not exists invoices_school_student_due_idx
  on public.invoices(school_id, student_id, due_on);
create index if not exists payments_school_invoice_confirmed_idx
  on public.payment_transactions(school_id, invoice_id, confirmed_at)
  where status = 'confirmed';

-- Record a verified offline payment. Online gateway confirmation must use a
-- separately authenticated provider webhook, never a browser-supplied flag.
create or replace function public.record_verified_school_payment(
  p_school_id uuid,
  p_invoice_id uuid,
  p_amount numeric,
  p_channel text,
  p_reference text
)
returns uuid
language plpgsql
security definer
set search_path = public, app, pg_temp
as $$
declare
  v_invoice public.invoices%rowtype;
  v_total numeric(12,2);
  v_paid numeric(12,2);
  v_payment_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentication required.';
  end if;
  if not app.has_school_role(p_school_id,
    array['owner','principal','vice_principal','bursar','accountant']::public.school_role[]) then
    raise exception 'You are not authorised to record school payments.';
  end if;
  if p_amount is null or p_amount <= 0 or p_amount <> round(p_amount,2) then
    raise exception 'Enter a valid positive payment amount.';
  end if;
  if p_channel not in ('bank_transfer','cash','pos','other') then
    raise exception 'Unsupported offline payment channel.';
  end if;
  if p_reference is null or length(trim(p_reference)) < 3 then
    raise exception 'A verifiable transaction reference is required.';
  end if;

  select * into v_invoice
  from public.invoices
  where id = p_invoice_id and school_id = p_school_id
  for update;
  if not found or v_invoice.status not in ('issued','part_paid') then
    raise exception 'Invoice not found or not payable.';
  end if;

  select coalesce(sum(il.amount),0) into v_total
  from public.invoice_lines il
  where il.invoice_id = p_invoice_id and il.school_id = p_school_id;
  select coalesce(sum(pt.amount),0) into v_paid
  from public.payment_transactions pt
  where pt.invoice_id = p_invoice_id and pt.school_id = p_school_id
    and pt.status = 'confirmed';

  if v_total <= 0 or p_amount > v_total-v_paid then
    raise exception 'Payment exceeds the remaining invoice balance.';
  end if;

  insert into public.payment_transactions(
    school_id, invoice_id, amount, currency_code, status, channel,
    provider_reference, recorded_by, confirmed_at
  ) values (
    p_school_id, p_invoice_id, p_amount, 'NGN', 'confirmed', p_channel,
    trim(p_reference), auth.uid(), now()
  ) returning id into v_payment_id;

  update public.invoices
  set status = case when v_paid+p_amount = v_total then 'paid' else 'part_paid' end
  where id = p_invoice_id and school_id = p_school_id;

  insert into public.audit_events(school_id, actor_user_id, action, entity_type, entity_id, metadata)
  values (p_school_id, auth.uid(), 'finance.payment_recorded',
    'payment_transaction', v_payment_id,
    jsonb_build_object('invoice_id',p_invoice_id,'amount',p_amount,'channel',p_channel,'reference',trim(p_reference)));

  return v_payment_id;
end;
$$;

revoke all on function public.record_verified_school_payment(uuid,uuid,numeric,text,text) from public;
grant execute on function public.record_verified_school_payment(uuid,uuid,numeric,text,text) to authenticated;

comment on function public.record_verified_school_payment(uuid,uuid,numeric,text,text) is
  'Records a manually verified offline payment after locking and checking the invoice balance. Online payments require provider webhook confirmation.';
