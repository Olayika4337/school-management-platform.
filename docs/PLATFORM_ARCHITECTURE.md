# Platform architecture and implementation plan

## Product boundaries
- Primary School product: Nursery 1–3 and Primary 1–6.
- Secondary School product: JSS 1–3 and SSS 1–3, maintained as a separate product experience.
- Shared services: identity, tenant registry, guardian relationships, notifications, payments integration layer, file storage and audit events.

## Tenant and identity model
A school is a tenant. Every school-owned record must carry a school/tenant identifier and be protected by database-enforced row-level policies. A user identity is global to the platform, while a guardian-to-student relationship is explicitly verified and scoped to a school. A guardian can have verified links to children in multiple schools. Never authorize access from a submitted child name alone.

## Initial relational model
- platform_users: global identity and account status.
- schools: tenant profile, product type, branding and configuration.
- school_memberships: user, school, role, status and scoped permissions.
- students: school-scoped pupil record and lifecycle status.
- guardian_links: guardian user, student, school, relationship, verification status and granular permissions.
- staff_profiles: school-scoped staff profile.
- academic_sessions, terms, classes, class_arms, subjects and teaching_assignments.
- enrollments: student, class/arm, session and status.
- attendance_records: student, date, session, status, recorder and audit metadata.
- assessments, assessment_scores and report_cards.
- assignments, assignment_submissions and learning_resources.
- fee_categories, invoices, invoice_lines, payment_records and payment_adjustments.
- messages, announcements, notification_preferences and delivery_attempts.
- vehicles, drivers, routes, student_transport_assignments, trips and location_events.
- audit_events: actor, tenant, action, entity reference, timestamp and safe metadata.

## Authorization rules
- Platform support access is explicit, time-bound where possible, and audited.
- School owners see approved school-wide summaries and only the detail allowed by their permissions.
- Principals manage school operations within their tenant.
- Teachers see assigned classes, subjects and pupils only.
- Bursars manage finance records, not academic or safeguarding records unless separately granted.
- Parents see only verified linked children and only the permitted data for each relationship.
- Pupils see their own approved learning information.
- No role can access another school's records by changing an identifier in a request.

## Financial integrity
Do not hard-delete posted financial transactions. Corrections use linked reversals or adjustments with actor, reason and timestamp. Keep provider payment references and reconciliation status. Payment provider and settlement arrangement remain undecided and must be configured per approved business arrangement.

## Child safety and privacy
- Minimise personal data in notifications and lock-screen previews.
- Do not cache private student, guardian, academic or financial records in the PWA service worker.
- Do not expose public pupil rankings or sensitive behaviour notes.
- Record access to sensitive child records.
- Establish retention, consent, safeguarding escalation and incident-response policies before production.

## Transport tracking
The interface may show tracking status, but never fabricated coordinates. Live location requires an approved GPS device or driver application, explicit location permission, authenticated ingestion, timestamp freshness checks, parent-to-student assignment verification and retention controls. Parents see only their assigned child's vehicle; authorised transport management sees the fleet.

## Delivery sequence
1. Complete role-specific front-end workspaces and accessible mobile navigation.
2. Decide school configuration rules (grading, term dates, fees, class structure).
3. Provision database and authentication; implement and test tenant isolation and row-level policies.
4. Implement academic workflows and audit history.
5. Implement finance and payment-provider integration after settlement decisions.
6. Implement notifications after choosing providers and consent rules.
7. Implement transport workflows; integrate GPS after hardware/driver-app choice.
8. Build separate Secondary School experience on shared services.
9. Run automated tests, security review, accessibility checks, backup/restore drills and deployment verification.

## Current implementation status
The repository currently contains a React/Vite front-end prototype and a PWA app-shell scaffold. Demo data is not a real school record. Database, authentication, tenant isolation, payment provider, SMS, push notifications and GPS are not implemented or verified.