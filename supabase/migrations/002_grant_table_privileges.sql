-- Grant explicit table & sequence privileges for service_role and RLS-governed authenticated access
grant usage on schema public to authenticated, service_role;

grant all privileges on table
  public.users,
  public.item_categories,
  public.centers,
  public.center_item_categories,
  public.saved_centers,
  public.notifications
to service_role;

grant usage, select on all sequences in schema public to service_role, authenticated;

grant select on table
  public.users,
  public.item_categories,
  public.centers,
  public.center_item_categories
to authenticated;

grant select, insert, delete on table public.saved_centers to authenticated;
grant select, update on table public.notifications to authenticated;
