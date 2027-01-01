# Student certificate register

## Preview
Management and School Owner can prepare certificates for participation, achievement, completion, school leaving, club/activity recognition and conduct. The register assigns sample references and models Draft → Approved → Issued review stages.

The current interface is local demo state. It does not create an official PDF, validate a student's completion status, write to the database or provide certificate verification.

## Database draft
Migration `0012_student_certificate_register.sql` adds a school-scoped certificate register tied to the student's school record. It includes unique school certificate references, approval and issue metadata, and restricted reads for school leadership, the linked pupil and verified guardians. Browser-side approval/issue updates are deliberately not granted.

## Production requirements
- Build trusted, audited approval and issue RPCs with role checks and one-way state transitions.
- Generate a PDF from an approved school template on the server, with the correct school identity and signatory.
- Store the PDF in a private bucket and deliver it only to the pupil's own account and verified guardians.
- Use unguessable public verification tokens and expose only minimal certificate facts on verification.
- Record reprints, voids, corrections and access in the audit trail; never recycle certificate numbers.
- Validate eligibility against approved academic records before issuing completion or school-leaving certificates.
- Test that pupils and guardians cannot enumerate or retrieve another student's certificates.

All certificate names and references in the preview are sample data.
