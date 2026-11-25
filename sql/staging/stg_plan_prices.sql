-- stg_plan_prices
-- One row per plan per price period. A blank valid_to means the price is
-- still current. No cleaning needed (notebook 01).

CREATE OR REPLACE TABLE stg_plan_prices AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/plan_prices.csv')
)

SELECT
    plan_id,
    list_price,
    valid_from,
    valid_to
FROM source;
