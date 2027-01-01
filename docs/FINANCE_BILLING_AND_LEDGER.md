# Fees, invoicing and payment ledger

## Preview workspace
Management, School Owner and Accountant roles now have a finance workspace under **Finance** and **Fees & payments**:
- Add fee categories with an amount and billing frequency.
- View a sample invoice register and calculated outstanding balances.
- Record sample offline payments against an invoice, with amount validation and a required reference.
- Generate a local receipt reference for each recorded payment.
- Reverse a sample ledger entry without deleting its history; the invoice balance is recalculated.
- Summary cards show invoice value, net recorded payments, outstanding balance and active receipt count.

All amounts and student names are illustrative. Browser state is temporary and resets on refresh. No actual fee has been charged, no real student account has been invoiced and no receipt is legally issued.

## Database baseline already present
The initial schema contains school-scoped fee categories, invoices, invoice lines, payment transactions and payment adjustments. Existing read policies allow verified guardians to see finance records only where the guardian link grants finance permission; finance roles and school leadership have scoped access.

## New integrity migration
`0011_finance_integrity_and_payment_rpc.sql`:
- Prevents updates/deletes of payment transaction and adjustment history.
- Adds lookup indexes for school invoice balances.
- Adds `record_verified_school_payment`, a server-side RPC for manually verified offline payments.
- Locks the invoice row and checks the outstanding balance before inserting a confirmed payment.
- Restricts the RPC to authorised finance/leadership roles.
- Writes a finance audit event.
- Does not accept browser assertions for online gateway success; provider webhook confirmation must be implemented separately.

## Required before production
1. Validate the full migration chain against a staging Supabase project; confirm audit table policies, role enum values and function ownership.
2. Add finance-specific insert/read/update workflows for fee categories and invoice issuance using trusted server functions.
3. Test concurrent payment attempts, duplicate bank references, overpayments, partial payments, refunds, reversals and invoice voiding.
4. Implement maker-checker approval for refunds and reversals, with mandatory reason and evidence.
5. Connect a payment gateway only after choosing a provider and completing webhook signature verification, idempotency and reconciliation.
6. Add downloadable receipts only from confirmed server records, with school identity, receipt numbering and tamper-resistant verification.
7. Add parent invoice and receipt screens with guardian permission checks; pupils should not see family financial records.
8. Test cross-school isolation with separate tenant accounts.

The UI is a local preview and the migration is a draft. Neither is a live accounting system yet.
