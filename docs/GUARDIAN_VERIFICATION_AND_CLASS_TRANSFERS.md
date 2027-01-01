# Guardian verification and class transfer workflow

## Guardian linking
1. School staff creates a request against an existing student and records the claimed guardian relationship and contact channel.
2. The trusted server sends a short-lived invitation using a single-use random token. Only a cryptographic hash is stored in `guardian_link_invitations.token_hash`; raw tokens are never stored.
3. The guardian signs in or creates a global account and accepts the invitation. Acceptance alone does not activate access.
4. An authorised school officer checks identity and legal authority using the school's approved evidence process, records the reviewer and decision, and writes an audit event.
5. Only after verification does the server activate the matching `guardian_links` row and apply least-privilege academic, finance, health and notification permissions separately.
6. Revocation, expiry, or a change in custody/authority must disable access and be audited.

A matching name, phone number, email address, or knowledge of a pupil's details is not sufficient by itself to establish a guardian relationship. Do not expose student records while verification is pending.

## Class placement and transfers
- Enrolment and class transfer must be performed by an authorised school role through a trusted server transaction.
- Validate that the student and destination class belong to the same school and that the destination class is active.
- Check school-scoped admission-number uniqueness and prevent duplicate active enrolment.
- Update the student's current class and append a `student_enrolment_events` history row in the same transaction.
- Preserve the previous class, destination, effective date, actor and reason. Never overwrite historical placement.
- Transfers remain pending until approved; declined requests do not change the student's current class.

## Production requirements
- The UI currently demonstrates these workflows with local state only.
- The migrations are drafts and have not been deployed or tested against a live Supabase project.
- Implement invitation delivery, token verification, guardian approval, transfer approval, audit writes and permission activation in trusted server-side functions.
- Add rate limits, short expiry, single-use token enforcement, notification delivery controls, abuse monitoring and tests for cross-school access.
- Keep all student/guardian information private and never put real pupil data in this repository's demo records.
