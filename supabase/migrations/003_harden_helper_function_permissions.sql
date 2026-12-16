revoke execute on function public.current_app_user_id() from public, anon;
revoke execute on function public.current_app_user_role() from public, anon;
grant execute on function public.current_app_user_id() to authenticated, service_role;
grant execute on function public.current_app_user_role() to authenticated, service_role;
