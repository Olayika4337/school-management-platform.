# SchoolSpace — School Management Platform

A mobile-first, multi-school management and learning platform for Nigerian schools.

## School structure

The primary-school experience uses the agreed Nigerian class structure:

- Creche
- Nursery 1, Nursery 2 and Nursery 3
- Primary 1, Primary 2, Primary 3, Primary 4 and Primary 5

Schools can create multiple sections (arms) under a grade, for example **Primary 1 Blue** and **Primary 1 Pink**. Primary 6 is not part of this product's agreed primary-school structure.

## Current status

This repository contains the SchoolSpace front-end prototype and draft Supabase schema/migrations. Demo dashboards and local-preview workflows are not production data.

Implemented prototype areas include:
- Parent and pupil dashboards
- Teacher and school-management dashboards
- Separate multi-school owner dashboard
- Class and section management with the agreed grade structure
- Grade-appropriate learning activities and quiz content
- Student study/lesson planning
- Demo finance, certificates, student documents and transport views

The Supabase client scaffold and database migrations are present, but live Supabase authentication, deployed database access, tenant-scoped production permissions, and persistence are not yet connected to a confirmed Supabase project. Do not treat demo records as real pupil or school records.

## Run locally

1. Install dependencies: `npm install`
2. Start the development server: `npm run dev`

Use only authorised, non-production test data while developing.

## Design direction

Original school-product interface using warm cream surfaces, teal accents, sunny orange highlights, rounded neutral cards, generous spacing and playful details. The supplied reference is used for visual style only.

## Product and security principles

- Parents see only their verified linked children and the information relevant to them.
- Teachers are limited to assigned classes and subjects.
- School owner and principal have separate dashboards and permission scopes.
- School data must be isolated server-side before production.
- Row Level Security (RLS) must be enabled and tested for exposed tables.
- Never expose a Supabase service-role or secret key in browser code.
- Financial records require auditable corrections, not silent deletion.
- No parent-teacher appointment booking.
- Never display fabricated live bus locations; GPS must be integrated and tested first.

## Work still requiring a live Supabase project

- Configure the project URL and public/publishable key as deployment environment variables.
- Implement and test registration, sign-in, session refresh and sign-out.
- Add protected routes and server-enforced school-role permissions.
- Review and apply migrations in order against the intended project.
- Test RLS policies with separate school, teacher, parent and pupil accounts.
- Replace demo records with authorised school data only after access controls pass review.
