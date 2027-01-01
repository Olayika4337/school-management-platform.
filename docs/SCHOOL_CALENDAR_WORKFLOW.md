# School calendar and event workflow

## Purpose
Provide one school-scoped calendar for term activities, holidays, assessment windows, sports, meetings, trips and deadlines. Parents and pupils see only published events intended for their audience. School leaders maintain the official schedule.

## Preview implementation
- Management and School Owner can add an event with title, category, date range, time range, venue, audience and notes.
- Date and time ranges are validated before saving.
- New entries begin as drafts.
- Management can publish or cancel entries in the local preview.
- The pupil calendar reads the same local event list and displays published events for pupils.
- This is front-end demo state only. Refreshing the page resets it; no SMS, push notification or live database write occurs.

## Database draft
Migration `0010_school_calendar_events.sql` adds tenant-scoped events with publication metadata and audience values. Read policies limit family visibility to published events and verified guardian/student relationships; leadership policies govern authoring and publication.

## Required before production
1. Apply the full migration chain in a staging Supabase project and run policy tests with separate school, leader, teacher, guardian and pupil accounts.
2. Add an audited server-side publication RPC so publication metadata cannot be forged by a client.
3. Verify that staff and family audience filters match each school's policies.
4. Add change-history records for create, edit, publish and cancellation.
5. Connect notification delivery only after consent, channel configuration, retry handling and delivery logs are implemented.
6. Add parent calendar rendering and accessible calendar/list views across mobile and desktop.
7. Confirm timezone handling per school; the default platform timezone is Africa/Lagos but each school may configure its own timezone.

No live event data or notification delivery is claimed by this preview.
