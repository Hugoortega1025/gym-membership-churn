-- stg_checkins
-- One row per scan at the door. Cleans the raw check-ins using the
-- decisions from notebooks 01 and 02.
-- Double scans are kept here; later queries count one visit per member
-- per day (visit_date), so a double scan never counts as two visits.

CREATE OR REPLACE TABLE stg_checkins AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/checkins.csv')
)

SELECT
    checkin_id,
    member_id,
    location_id,
    checkin_timestamp,
    scan_method,
    CAST(checkin_timestamp AS DATE) AS visit_date,  -- the day of the visit, without the time
    -- TRUE for Oak Park check-ins during the 10 weeks its new scanners missed about half of all visits (notebook 02)
    CASE WHEN location_id = 5
              AND CAST(checkin_timestamp AS DATE) BETWEEN '2025-04-07' AND '2025-06-15'
         THEN TRUE
         ELSE FALSE
    END AS in_oak_park_scanner_gap
FROM source
WHERE CAST(checkin_timestamp AS DATE) < '2026-10-01'  -- drops the 6 check-ins dated 2062, after the export (notebook 01)
  AND member_id NOT IN (990001, 990002, 990003, 990004);  -- drops the 40 staff test scans at North Ridge (notebook 01)
