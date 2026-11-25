-- stg_pilot_assignments
-- One row per member on the spring 2026 pilot list, with the group the coin
-- flip assigned them to. No cleaning needed (notebook 01).
-- Riverside only texted part of its text group (notebook 02), so the pilot
-- is analyzed by assigned_group, not by who actually got a text.

CREATE OR REPLACE TABLE stg_pilot_assignments AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/pilot_assignments.csv')
)

SELECT
    member_id,
    location_id,
    list_date,
    assigned_group
FROM source;
