# Shared database setup

Scripts for the shared Rx Meds Tracker database (Supabase project `rxmedtracker-test`). Inventory numbers only, no patient information.

1. `001_setup.sql` creates the tables, the access rules, the manager-only cost tables and the audit trail. Safe to run more than once.
2. `002_live_updates.sql` turns on live updates. Run once, after step 1.

No passwords or keys belong in this folder.
