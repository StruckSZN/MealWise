-- Membership changes must go through SECURITY DEFINER workflows.
-- Direct authenticated writes could otherwise let an admin promote/demote roles
-- or remove the final owner through table-level DML.
revoke insert, update, delete
on table public.household_members
from anon, authenticated, public;

drop policy if exists household_members_update_admins on public.household_members;
drop policy if exists household_members_delete_self_or_admin on public.household_members;

-- Current membership creation paths:
--   * create_household() assigns the first owner atomically.
--   * accept_household_invitation() adds an invited member after email validation.
-- Add audited SECURITY DEFINER RPCs before implementing leave/remove/role-change UI.
