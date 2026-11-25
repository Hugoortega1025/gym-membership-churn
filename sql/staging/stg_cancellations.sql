-- stg_cancellations
-- One row per cancellation. No rows need removing (notebook 01).
-- The churn target only counts voluntary cancellations, where the member
-- chose to leave. Involuntary ones (failed payments) are reported separately.
-- 303 effective dates fall after the export date: members still serving their
-- 30-day notice. These are scheduled dates, not errors.

CREATE OR REPLACE TABLE stg_cancellations AS

WITH source AS (
    SELECT * FROM read_csv('data/raw/cancellations.csv')
)

SELECT
    cancellation_id,
    member_id,
    request_date,
    effective_date,
    cancel_type,
    channel,
    reason,
    cancel_type = 'voluntary' AS is_voluntary  -- TRUE if the member chose to cancel, FALSE if a failed payment ended the membership
FROM source;
