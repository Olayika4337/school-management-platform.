# Admissions and enrolment workflow

## Current preview

The Management and School Owner workspaces include an admissions screen with a sample application queue, applicant registration form, class/session selection and review-stage selector. These interactions use local browser state only. They do not create live applications, send messages, upload documents or enrol a pupil in the database.

## Proposed production flow

1. Parent or applicant submits an application through a rate-limited public endpoint with bot protection and server-side validation.
2. The server assigns a school-scoped application reference and records the submission event.
3. Authorised admissions staff verify required documents and guardian identity.
4. School leadership reviews and records an offer, decline or request for more information.
5. On acceptance, a trusted server workflow checks duplicates and creates the student record, admission number, class placement and verified guardian-link invitation.
6. The school verifies guardian identity and student account linkage. Do not grant access based on a matching name alone.
7. All status changes and enrolment conversions are recorded in the immutable audit history.

## Privacy and security

- Guardian contact details are restricted to authorised admissions and school leadership.
- Do not put medical information or other highly sensitive child details in general office notes.
- Uploaded documents must use private storage, malware scanning, size/type validation, short-lived signed access and retention rules.
- Never expose one school's applications to another school.
- The public application endpoint must not permit arbitrary school IDs, mass submissions or direct database writes.
- The migration `0006_admission_applications.sql` is a draft and has not been deployed or security-tested.
