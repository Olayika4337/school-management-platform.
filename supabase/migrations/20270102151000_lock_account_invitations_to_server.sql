create policy "No direct client access to account invitations"
on public.account_invitations
for all
to authenticated
using (false)
with check (false);
