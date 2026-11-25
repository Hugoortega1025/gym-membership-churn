-- run_staging.sql
-- Builds every staging table in order. From the project folder, inside DuckDB:
--     .read sql/run_staging.sql

.read sql/staging/stg_locations.sql
.read sql/staging/stg_plans.sql
.read sql/staging/stg_plan_prices.sql
.read sql/staging/stg_members.sql
.read sql/staging/stg_billing.sql
.read sql/staging/stg_checkins.sql
.read sql/staging/stg_cancellations.sql
.read sql/staging/stg_contacts.sql
.read sql/staging/stg_pilot_assignments.sql
.read sql/staging/stg_class_bookings.sql
.read sql/staging/stg_pt_packages.sql
.read sql/staging/stg_pt_sessions.sql
