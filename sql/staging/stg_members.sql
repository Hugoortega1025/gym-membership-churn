-- stg_members
-- One row per member. Cleans the raw members table using the decisions
-- from notebook 01 (data quality report: docs/data_quality_report.md).

CREATE OR REPLACE TABLE stg_members AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/members.csv')
),

deduplicated AS (
    -- The raw file has 25 rows that are exact copies of another row.
    -- Keep one copy of each, so every member appears once.
    SELECT DISTINCT * FROM source
)

SELECT
    member_id,
    signup_date,
    home_location_id,
    signup_plan_id,
    NULLIF(age_band, 'Unknown') AS age_band,  -- "Unknown" is a hidden missing value, so it becomes a real blank (NULL)
    distance_band,
    COALESCE(acquisition_channel, 'unknown') AS acquisition_channel,  -- a blank channel becomes 'unknown' so it can be counted as its own group
    signup_promo,
    enrollment_fee_paid,
    payment_method,
    referred_by_member,
    previous_member_id,
    home_location_id NOT IN (3, 5) AS channel_reliable,  -- FALSE at Lakeview (3) and Oak Park (5), where staff default the channel to walk-in
    enrollment_fee_paid < 149 AS is_discounted_signup  -- TRUE if the member paid less than the regular $149 joining fee (promotion or staff waiver)
FROM deduplicated;
