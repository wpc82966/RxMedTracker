# Shared database setup

Scripts for the shared Rx Meds Tracker database (Supabase project `RxMedTracker`). Inventory numbers only, no patient information.

1. `001_setup.sql` creates the tables, the access rules, the manager-only cost tables and the audit trail. Safe to run more than once.
2. `002_live_updates.sql` turns on live updates. Run once, after step 1.

No passwords or keys belong in this folder.
3. `003_tighten_function_access.sql` closes the items the Supabase security check flagged.
4. `004_staff_screen.sql` and `functions/staff-invite` power the Staff screen (permissions and invites).
5. `005_table_grants.sql` gives signed-in staff table access (the row rules still apply).
