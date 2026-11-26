-- mart_member_month
-- One row per active member per snapshot date (the 1st of each month,
-- 2024-01-01 to 2026-09-01). Design: docs/member_month_design.md
--
-- Step 1 of 3: the spine (who is in each photo). Targets and features come next.
-- How it works: pair every member with every snapshot date (cross join),
-- then keep only the pairs where the member was really in the photo (WHERE).

CREATE OR REPLACE TABLE mart_member_month AS

WITH snapshots AS (
    -- One row per snapshot date: the 1st of every month.
    -- range(start, stop, step) makes the list of dates; the stop date is not included.
    SELECT CAST(range AS DATE) AS snapshot_date
    FROM range(DATE '2024-01-01', DATE '2026-10-01', INTERVAL 1 MONTH)
),

members AS (
    -- One row per member, with the date their membership really started.
    -- North Ridge (6) opened 2026-01-05; members who signed up there before
    -- opening (the pre-sale) start on opening day, since nobody could use the gym earlier.
    SELECT
        member_id,
        home_location_id,
        CASE WHEN home_location_id = 6 AND signup_date < '2026-01-05'
             THEN DATE '2026-01-05'
             ELSE signup_date
        END AS membership_start
    FROM stg_members
)

SELECT
    s.snapshot_date,
    m.member_id,
    m.home_location_id,
    m.membership_start
FROM snapshots AS s
CROSS JOIN members AS m  -- every member paired with every snapshot date
LEFT JOIN stg_cancellations AS c  -- left join keeps members who never cancelled (their request_date is blank)
    ON c.member_id = m.member_id
LEFT JOIN stg_billing AS b  -- this member's bill for the snapshot month, to see if they were frozen
    ON b.member_id = m.member_id
   AND b.billing_month = s.snapshot_date
WHERE m.membership_start < s.snapshot_date  -- membership started before the photo
  AND (c.request_date IS NULL                -- never asked to cancel,
       OR c.request_date >= s.snapshot_date) -- or asked only after the photo (rules out members serving notice and members already gone)
  AND b.is_frozen = FALSE;                   -- not frozen this month
