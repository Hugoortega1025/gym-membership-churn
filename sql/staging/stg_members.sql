-- stg_members: the members table with the decisions from notebook 01 applied

CREATE OR REPLACE TABLE stg_members AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/members.csv')
),

deduplicated AS (
    -- 25 exact duplicate rows (notebook 01): keep one copy of each
    SELECT DISTINCT * FROM source
)

SELECT
    member_id,
    signup_date,
    home_location_id,
    signup_plan_id,
    NULLIF(age_band, 'Unknown') AS age_band,      -- "Unknown" becomes NULL
    distance_band,
    COALESCE(acquisition_channel, 'unknown') AS acquisition_channel,     -- blank becomes 'unknown'
    signup_promo,
    enrollment_fee_paid,
    payment_method,
    referred_by_member,
    previous_member_id,
    home_location_id NOT IN (3,5) AS channel_reliable,     -- TRUE unless home location is 3 or 5
    enrollment_fee_paid < 149 AS is_discounted_signup     -- TRUE if the joining fee was below 149
FROM deduplicated;
