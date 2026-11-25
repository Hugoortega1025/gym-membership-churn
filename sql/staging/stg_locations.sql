-- stg_locations
-- One row per gym. No cleaning needed (notebook 01).

CREATE OR REPLACE TABLE stg_locations AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/locations.csv')
)

SELECT
    location_id,
    location_name,
    opened_date,
    size_sqft,
    peak_capacity,
    has_cycling_studio,
    has_courts,
    has_recovery_amenities
FROM source;
