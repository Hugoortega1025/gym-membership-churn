-- stg_pt_packages
-- One row per personal training package a member bought. A blank end_date
-- means the package was still running on the export date. No cleaning
-- needed (notebook 01).

CREATE OR REPLACE TABLE stg_pt_packages AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/pt_packages.csv')
)

SELECT
    package_id,
    member_id,
    trainer_id,
    start_date,
    end_date,
    sessions_per_month,
    monthly_price
FROM source;
