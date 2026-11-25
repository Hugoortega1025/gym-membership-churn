-- stg_plans
-- One row per membership plan, including the two legacy plans no longer
-- sold to new members. No cleaning needed (notebook 01).

CREATE OR REPLACE TABLE stg_plans AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/plans.csv')
)

SELECT
    plan_id,
    plan_name,
    access_tier,
    sold_to_new_members
FROM source;
