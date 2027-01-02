create table public.account_invitations (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete cascade,
  email text not null,
  full_name text not null,
  role text not null check (role in ('Parent','Pupil','Teacher','Driver','Accountant')),
  status text not null default 'pending' check (status in ('pending','cancelled','accepted','expired')),
  auth_user_id uuid references auth.users(id) on delete set null,
  created_by uuid not null references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index account_invitations_school_created_idx
  on public.account_invitations(school_id, created_at desc);
create unique index account_invitations_pending_email_idx
  on public.account_invitations(school_id, lower(email))
  where status = 'pending';

alter table public.account_invitations enable row level security;
revoke all on public.account_invitations from anon, authenticated;
