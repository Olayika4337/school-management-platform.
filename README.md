# SchoolSpace — School Management Platform

A multi-school Nigerian school-management platform, beginning with the Primary School experience (Nursery 1–3 and Primary 1–6). A separate Secondary School product is planned on shared services.

## Current status
This repository currently contains a front-end prototype with demo data. It is not production-ready. Authentication, tenant-isolated database access, payment processing, SMS, push notifications and GPS tracking are not connected.

## Run locally
`npm install` then `npm run dev`.

## Design direction
Original school-product interface using warm cream surfaces, teal accents, sunny orange highlights, rounded neutral cards, generous spacing and playful hand-drawn details. The supplied reference is used for visual style only.

## Product principles
- Parents see only their verified linked children and the information relevant to them.
- Teachers are limited to assigned classes and subjects.
- School owner and principal have separate dashboards and permission scopes.
- School data must be isolated server-side before production.
- Financial records require auditable corrections, not silent deletion.
- No parent-teacher appointment booking.
- Never display fabricated live bus locations; GPS must be integrated and tested first.
