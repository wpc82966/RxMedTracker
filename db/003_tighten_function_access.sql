-- Closes the items Supabase's security check flagged. Run after 001 and 002.
alter function public.my_email() set search_path = '';
revoke execute on function public.stamp_and_audit(), public.stamp_who() from public, anon, authenticated;
revoke execute on function public.is_staff(), public.is_manager(), public.my_email() from public, anon;
grant execute on function public.is_staff(), public.is_manager(), public.my_email() to authenticated;
