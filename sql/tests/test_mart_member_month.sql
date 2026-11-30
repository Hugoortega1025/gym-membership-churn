-- Tests for mart_member_month. Every query should return 0.
-- Run after building the mart: .read sql/tests/test_mart_member_month.sql

-- 1. One row per member per snapshot
SELECT 'duplicate member-snapshot rows' AS test, COUNT(*) AS failures
FROM (
    SELECT member_id, snapshot_date
    FROM mart_member_month
    GROUP BY member_id, snapshot_date
    HAVING COUNT(*) > 1
);

-- 2. A member cannot cancel voluntarily and involuntarily in the same month
SELECT 'both targets TRUE' AS test, COUNT(*) AS failures
FROM mart_member_month
WHERE voluntary_cancel_next_month AND involuntary_cancel_next_month;

-- 3. Nobody in a snapshot after asking to cancel
SELECT 'member in snapshot after asking to cancel' AS test, COUNT(*) AS failures
FROM mart_member_month AS mm
JOIN stg_cancellations AS c
    ON c.member_id = mm.member_id
WHERE c.request_date < mm.snapshot_date;

-- 4. Nobody in a snapshot while frozen
SELECT 'member in snapshot while frozen' AS test, COUNT(*) AS failures
FROM mart_member_month AS mm
JOIN stg_billing AS b
    ON b.member_id = mm.member_id
   AND b.billing_month = mm.snapshot_date
WHERE b.is_frozen;

-- 5. Every voluntary target matches a voluntary request in that month
SELECT 'voluntary target without a matching request' AS test, COUNT(*) AS failures
FROM mart_member_month AS mm
LEFT JOIN stg_cancellations AS c
    ON c.member_id = mm.member_id
   AND c.is_voluntary
   AND c.request_date >= mm.snapshot_date
   AND c.request_date < mm.snapshot_date + INTERVAL 1 MONTH
WHERE mm.voluntary_cancel_next_month
  AND c.member_id IS NULL;

-- 6. Features that should never be blank
SELECT 'blank visit or tenure features' AS test, COUNT(*) AS failures
FROM mart_member_month
WHERE visit_days_last_month IS NULL
   OR days_since_last_visit IS NULL
   OR months_as_member IS NULL
   OR visit_data_unreliable IS NULL;
