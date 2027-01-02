-- Read policies for the first production security slice.
-- No client-side role selector grants access: every check uses auth.uid().
-- Writes remain closed until audited RPCs / explicit policies are implemented.
create or replace function app.has_school_role(_school_id uuid, _roles public.school_role[])
returns boolean
language sql stable security definer
set search_path = public, pg_temp
set row_security = off
as $$
  select exists (
    select 1 from public.school_memberships m
    where m.school_id = _school_id
      and m.user_id = auth.uid()
      and m.status = 'active'
      and m.role = any(_roles)
  );
$$;

create or replace function app.is_verified_guardian(_school_id uuid, _student_id uuid)
returns boolean
language sql stable security definer
set search_path = public, pg_temp
set row_security = off
as $$
  select exists (
    select 1 from public.guardian_links g
    where g.school_id = _school_id
      and g.student_id = _student_id
      and g.guardian_user_id = auth.uid()
      and g.status = 'active'
      and g.verified_at is not null
  );
$$;

create or replace function app.guardian_permission(_school_id uuid, _student_id uuid, _permission text)
returns boolean
language sql stable security definer
set search_path = public, pg_temp
set row_security = off
as $$
  select exists (
    select 1 from public.guardian_links g
    where g.school_id = _school_id
      and g.student_id = _student_id
      and g.guardian_user_id = auth.uid()
      and g.status = 'active'
      and g.verified_at is not null
      and ((_permission = 'academics' and g.can_view_academics)
        or (_permission = 'finance' and g.can_view_finance))
  );
$$;


create or replace function app.is_assigned_teacher(_school_id uuid, _class_id uuid)
returns boolean
language sql stable security definer
set search_path = public, pg_temp
set row_security = off
as $$
  select exists (
    select 1
    from public.class_subject_assignments a
    join public.school_memberships m
      on m.school_id = a.school_id
     and m.user_id = a.teacher_user_id
     and m.role = 'teacher'
     and m.status = 'active'
    where a.school_id = _school_id
      and a.class_id = _class_id
      and a.teacher_user_id = auth.uid()
  );
$$;
revoke all on function app.is_assigned_teacher(uuid, uuid) from public;
grant execute on function app.is_assigned_teacher(uuid, uuid) to authenticated;

create or replace function app.is_school_staff(_school_id uuid)
returns boolean
language sql stable security definer
set search_path = public, pg_temp
set row_security = off
as $$
  select app.has_school_role(_school_id, array[
    'owner','principal','vice_principal','bursar','accountant',
    'librarian','transport_manager','support_staff'
  ]::public.school_role[]);
$$;

revoke all on function app.has_school_role(uuid, public.school_role[]) from public;
revoke all on function app.is_verified_guardian(uuid, uuid) from public;
revoke all on function app.guardian_permission(uuid, uuid, text) from public;
revoke all on function app.is_school_staff(uuid) from public;
grant execute on function app.has_school_role(uuid, public.school_role[]) to authenticated;
grant execute on function app.is_verified_guardian(uuid, uuid) to authenticated;
grant execute on function app.guardian_permission(uuid, uuid, text) to authenticated;
grant execute on function app.is_school_staff(uuid) to authenticated;

create policy school_member_read_school on public.schools
for select to authenticated using (app.is_school_staff(id) or exists (
  select 1 from public.school_memberships m
  where m.school_id = id and m.user_id = auth.uid() and m.status = 'active'
));

create policy profile_self_or_school_colleague_read on public.profiles
for select to authenticated using (
  user_id = auth.uid() or exists (
    select 1 from public.school_memberships mine
    join public.school_memberships theirs on theirs.school_id = mine.school_id
    where mine.user_id = auth.uid() and mine.status = 'active'
      and theirs.user_id = profiles.user_id and theirs.status = 'active'
  )
);

create policy memberships_self_or_school_admin_read on public.school_memberships
for select to authenticated using (
  user_id = auth.uid()
  or app.has_school_role(school_id, array['owner','principal','vice_principal']::public.school_role[])
);

create policy student_staff_or_verified_guardian_read on public.students
for select to authenticated using (
  app.is_school_staff(school_id) or (class_id is not null and app.is_assigned_teacher(school_id,class_id)) or app.is_verified_guardian(school_id,id)
);

create policy guardian_links_self_or_school_admin_read on public.guardian_links
for select to authenticated using (
  guardian_user_id = auth.uid()
  or app.has_school_role(school_id, array['owner','principal','vice_principal']::public.school_role[])
);

create policy staff_profiles_school_staff_read on public.staff_profiles
for select to authenticated using (app.is_school_staff(school_id) or user_id = auth.uid());

create policy classes_school_member_read on public.classes
for select to authenticated using (
  app.is_school_staff(school_id)
  or exists (select 1 from public.school_memberships m
    where m.school_id = classes.school_id and m.user_id = auth.uid() and m.status = 'active')
);

create policy subjects_school_member_read on public.subjects
for select to authenticated using (
  exists (select 1 from public.school_memberships m
    where m.school_id = subjects.school_id and m.user_id = auth.uid() and m.status = 'active')
);

create policy sessions_school_member_read on public.academic_sessions
for select to authenticated using (
  exists (select 1 from public.school_memberships m
    where m.school_id = academic_sessions.school_id and m.user_id = auth.uid() and m.status = 'active')
);

create policy terms_school_member_read on public.terms
for select to authenticated using (
  exists (select 1 from public.school_memberships m
    where m.school_id = terms.school_id and m.user_id = auth.uid() and m.status = 'active')
);

create policy attendance_guardian_or_staff_read on public.attendance_records
for select to authenticated using (
  app.is_school_staff(school_id) or app.is_assigned_teacher(school_id,class_id) or app.guardian_permission(school_id,student_id,'academics')
);

create policy assessment_guardian_or_staff_read on public.assessments
for select to authenticated using (
  app.is_school_staff(school_id) or app.is_assigned_teacher(school_id,class_id) or exists (
    select 1 from public.assessment_scores s
    where s.assessment_id = assessments.id
      and app.guardian_permission(school_id,s.student_id,'academics')
  )
);

create policy scores_guardian_or_staff_read on public.assessment_scores
for select to authenticated using (
  app.is_school_staff(school_id) or exists (select 1 from public.assessments a where a.id = assessment_scores.assessment_id and app.is_assigned_teacher(a.school_id,a.class_id)) or app.guardian_permission(school_id,student_id,'academics')
);

create policy fee_categories_school_member_read on public.fee_categories
for select to authenticated using (
  app.is_school_staff(school_id) or exists (
    select 1 from public.school_memberships m
    where m.school_id = fee_categories.school_id and m.user_id = auth.uid() and m.status = 'active'
  )
);

create policy invoices_guardian_or_staff_read on public.invoices
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal','bursar','accountant']::public.school_role[])
  or app.guardian_permission(school_id,student_id,'finance')
);

create policy invoice_lines_guardian_or_finance_staff_read on public.invoice_lines
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal','bursar','accountant']::public.school_role[])
  or exists (select 1 from public.invoices i
    where i.id = invoice_lines.invoice_id
      and app.guardian_permission(i.school_id,i.student_id,'finance'))
);

create policy payments_guardian_or_finance_staff_read on public.payment_transactions
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal','bursar','accountant']::public.school_role[])
  or exists (select 1 from public.invoices i
    where i.id = payment_transactions.invoice_id
      and app.guardian_permission(i.school_id,i.student_id,'finance'))
);

create policy adjustments_finance_staff_read on public.payment_adjustments
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal','bursar','accountant']::public.school_role[])
);

create policy announcements_school_member_read on public.announcements
for select to authenticated using (
  published_at is not null and exists (
    select 1 from public.school_memberships m
    where m.school_id = announcements.school_id and m.user_id = auth.uid() and m.status = 'active'
  )
);

create policy messages_participant_read on public.messages
for select to authenticated using (
  sender_user_id = auth.uid() or recipient_user_id = auth.uid()
);

create policy vehicles_transport_staff_read on public.transport_vehicles
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal','transport_manager']::public.school_role[])
);

create policy transport_assignment_guardian_or_staff_read on public.transport_assignments
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal','transport_manager']::public.school_role[])
  or app.is_verified_guardian(school_id,student_id)
);

create policy vehicle_location_assigned_guardian_or_staff_read on public.vehicle_location_events
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal','vice_principal','transport_manager']::public.school_role[])
  or exists (
    select 1 from public.transport_assignments ta
    where ta.school_id = vehicle_location_events.school_id
      and ta.vehicle_id = vehicle_location_events.vehicle_id
      and app.is_verified_guardian(ta.school_id,ta.student_id)
      and (ta.active_from is null or ta.active_from <= current_date)
      and (ta.active_to is null or ta.active_to >= current_date)
  )
);

create policy audit_events_school_lead_read on public.audit_events
for select to authenticated using (
  app.has_school_role(school_id,array['owner','principal']::public.school_role[])
);

-- Deliberately no client INSERT/UPDATE/DELETE policies in this phase.
-- Provisioning, guardian verification, grades, attendance and finance writes must
-- go through reviewed server-side workflows that also append audit events.
