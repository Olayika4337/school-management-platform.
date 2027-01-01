# Academic setup and staff leave

## Academic setup
- School leaders configure academic sessions and term date ranges.
- A school must have at most one current academic session (enforced by the existing partial unique index).
- Class names and arms are school-scoped; adding a class never moves existing students.
- Publish dates only after reviewing the full term calendar, holidays, examination periods and school-specific grading settings.

## Staff leave
- Staff members submit a leave request for their own account.
- School leadership reviews and approves or declines pending requests.
- A decision must record the authorised decision-maker and timestamp.
- Leave approval does not automatically change payroll, staff access, teaching allocations or timetables; each requires its own authorised workflow.

## Status
- Academic session, class/arm and leave screens are local preview interactions with sample data.
- Migration `0009_academic_setup_and_staff_leave.sql` is a draft and has not been deployed or security-tested.
- Production requires audited server-side workflows, date/overlap validation, entitlement rules, substitute-teacher planning, and RLS tests across school tenants.
