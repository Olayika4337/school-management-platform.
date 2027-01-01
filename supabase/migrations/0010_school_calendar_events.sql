-- School calendar and event publication.
-- Draft only: validate with the complete migration chain in a staging Supabase project.
create table public.school_calendar_events (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete restrict,
  title text not null check (char_length(trim(title)) between 1 and 100),
  event_type text not null check (event_type in ('school_event','holiday','assessment','sports','meeting','trip','deadline','other')),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  venue text,
  audience text not null default 'everyone'
    check (audience in ('everyone','students_parents','parents','students','staff')),
  details text,
  status text not null default 'draft'
    check (status in ('draft','published','cancelled')),
  created_by uuid not null references public.profiles(user_id) on delete restrict,
  published_by uuid references public.profiles(user_id) on delete restrict,
  published_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at >= starts_at),
  check ((status = 'published') = (published_at is not null and published_by is not null))
);
create index school_calendar_events_feed_idx
  on public.school_calendar_events(school_id, starts_at)
  where status = 'published';
create index school_calendar_events_admin_idx
  on public.school_calendar_events(school_id, status, starts_at);

alter table public.school_calendar_events enable row level security;

create policy school_calendar_events_leadership_read
on public.school_calendar_events for select to authenticated
using (app.has_school_role(school_id,
  array['owner','principal','vice_principal']::public.school_role[]));

create policy school_calendar_events_family_read
on public.school_calendar_events for select to authenticated
using (
  status = 'published'
  and (
    (audience in ('everyone','students_parents')
      and (
        app.has_school_role(school_id,array['teacher','bursar','accountant','librarian','transport_manager','support_staff']::public.school_role[])
        or exists (select 1 from public.students st
          where st.school_id = school_calendar_events.school_id
            and st.student_user_id = auth.uid()
            and st.status = 'active')
        or exists (select 1 from public.guardian_links gl
          where gl.school_id = school_calendar_events.school_id
            and gl.guardian_user_id = auth.uid()
            and gl.status = 'active' and gl.verified_at is not null)
      ))
    or (audience = 'parents' and exists (
      select 1 from public.guardian_links gl
      where gl.school_id = school_calendar_events.school_id
        and gl.guardian_user_id = auth.uid()
        and gl.status = 'active' and gl.verified_at is not null
    ))
    or (audience = 'students' and exists (
      select 1 from public.students st
      where st.school_id = school_calendar_events.school_id
        and st.student_user_id = auth.uid()
        and st.status = 'active'
    ))
    or (audience = 'staff' and app.has_school_role(school_id,
      array['teacher','bursar','accountant','librarian','transport_manager','support_staff','vice_principal','principal','owner']::public.school_role[]))
  )
);

create policy school_calendar_events_leadership_insert
on public.school_calendar_events for insert to authenticated
with check (
  created_by = auth.uid()
  and status = 'draft'
  and published_at is null
  and published_by is null
  and app.has_school_role(school_id,
    array['owner','principal','vice_principal']::public.school_role[])
);

create policy school_calendar_events_leadership_update
on public.school_calendar_events for update to authenticated
using (app.has_school_role(school_id,
  array['owner','principal','vice_principal']::public.school_role[]))
with check (
  app.has_school_role(school_id,
    array['owner','principal','vice_principal']::public.school_role[])
  and (
    (status = 'draft' and published_at is null and published_by is null)
    or (status = 'cancelled')
    or (status = 'published' and published_at is not null and published_by = auth.uid())
  )
);

comment on table public.school_calendar_events is
  'Tenant-scoped calendar. Family visibility is limited to published events and the configured audience.';
