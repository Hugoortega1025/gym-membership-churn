-- stg_billing
-- One row per member per month. In the raw file, a refund is a second,
-- negative row for the same member and month (30 cases, notebook 01).
-- Grouping by member and month puts each payment and its refund back
-- into one row.

CREATE OR REPLACE TABLE stg_billing AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/billing_monthly.csv')
)

SELECT
    member_id,
    billing_month,
    -- These columns are the same on the payment row and the refund row, so take either one
    ANY_VALUE(plan_id) AS plan_id,
    ANY_VALUE(access_tier) AS access_tier,
    ANY_VALUE(list_price) AS list_price,
    ANY_VALUE(discount_amount) AS discount_amount,
    ANY_VALUE(is_frozen) AS is_frozen,
    SUM(fee_charged) AS net_fee_paid,  -- payment plus refund; a fully refunded month adds up to $0
    BOOL_OR(payment_status = 'refunded') AS was_refunded,  -- TRUE if this member-month had a refund
    MAX(CASE WHEN payment_status <> 'refunded' THEN payment_status END) AS payment_status  -- status of the original charge, ignoring the refund row
FROM source
GROUP BY member_id, billing_month;
