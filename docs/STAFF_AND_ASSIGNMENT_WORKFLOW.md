# Staff and teaching assignment workflow

## Staff register
- Staff profiles are tied to a school membership and a global user identity.
- Staff numbers are unique within each school.
- Employment status and HR notes are restricted to school leadership; an individual may read their own staff profile.
- HR notes must not be used as a general document store for health, banking or identity data.

## Teaching allocation
- Management proposes or reviews teacher, class, subject and academic-session allocations.
- A request remains pending until an authorised school leader approves or declines it.
- Approval must be applied by a trusted server transaction to `class_subject_assignments`, with a matching `audit_events` record.
- A teacher must never grant themselves an assignment or sensitive student-profile permissions.
- Changes must preserve the historical assignment context; do not silently rewrite past term records.

## Current implementation status
- Staff directory and assignment approval interface: local preview only.
- Migration `0008_staff_and_teaching_assignments.sql`: draft only, not deployed or security-tested.
- No staff login invitation, payroll, leave workflow or live assignment changes are connected.
- Before production, add audited RPCs for staff onboarding and assignment approval, verify membership role transitions, and test RLS with users from multiple schools.
