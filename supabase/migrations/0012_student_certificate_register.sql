-- School-scoped certificate register. PDF generation/storage is a later trusted service.
create table public.student_certificates (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null,
  student_id uuid not null,
  certificate_number text not null,
  certificate_type text not null check (certificate_type in (
    'participation','academic_achievement','completion','school_leaving','activity_recognition','conduct'
  )),
  academic_session_label text not null,
  issued_on date not null,
  signatory_title text not null,
  achievement_note text,
  status text not null default 'draft' check (status in ('draft','approved','issued','void')),
  created_by uuid not null references public.profiles(user_id) on delete restrict,
  approved_by uuid references public.profiles(user_id) on delete restrict,
  approved_at timestamptz,
  issued_by uuid references public.profiles(user_id) on delete restrict,
  issued_at timestamptz,
  void_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (student_id,school_id) references public.students(id,school_id) on delete restrict,
  unique (school_id,certificate_number),
  check ((status in ('approved','issued') and approved_by is not null and approved_at is not null) or status in ('draft','void')),
  check ((status = 'issued' and issued_by is not null and issued_at is not null) or status <> 'issued'),
  check ((status = 'void' and length(trim(coalesce(void_reason,''))) >= 5) or status <> 'void')
);

create index student_certificates_school_student_idx
  on public.student_certificates(school_id,student_id,issued_on desc);

alter table public.student_certificates enable row level security;

create policy certificates_leadership_read
on public.student_certificates for select to authenticated
using (app.has_school_role(school_id,
  array['owner','principal','vice_principal']::public.school_role[]));

create policy certificates_student_read
on public.student_certificates for select to authenticated
using (status = 'issued' and exists (
  select 1 from public.students st
  where st.id = student_certificates.student_id
    and st.school_id = student_certificates.school_id
    and st.student_user_id = auth.uid()
));

create policy certificates_guardian_read
on public.student_certificates for select to authenticated
using (status = 'issued' and app.is_verified_guardian(school_id,student_id));

create policy certificates_leadership_insert
on public.student_certificates for insert to authenticated
with check (
  status = 'draft' and created_by = auth.uid()
  and approved_by is null and approved_at is null
  and issued_by is null and issued_at is null
  and app.has_school_role(school_id,
    array['owner','principal','vice_principal']::public.school_role[])
);

-- Direct browser updates are intentionally not granted. Approval/issue transitions
-- must be implemented as audited server-side RPCs after staging policy tests.
comment on table public.student_certificates is
  'School certificate register. Draft insert and issued-record reads only; approval, issue, void and PDF creation require trusted server workflows.';
