-- mart_member_month
-- One row per active member per snapshot date. Snapshots are taken on the 1st
-- of each month, from 2024-01-01 to 2026-09-01.
-- Each row holds what the gym knew about the member before that morning
-- (features) and whether they cancelled during the month that followed (targets).
-- Features only use data from before the snapshot date.
-- Design: docs/member_month_design.md

CREATE OR REPLACE TABLE mart_member_month AS

WITH snapshots AS (
    -- The 1st of every month. range() leaves out the stop date, so 2026-09-01 is the last snapshot.
    SELECT CAST(range AS DATE) AS snapshot_date
    FROM range(DATE '2024-01-01', DATE '2026-10-01', INTERVAL 1 MONTH)
),

members AS (
    -- Each member and the date their membership started.
    -- North Ridge (6) opened on 2026-01-05, so pre-sale members start on opening day.
    SELECT
        member_id,
        home_location_id,
        CASE WHEN home_location_id = 6 AND signup_date < '2026-01-05'
             THEN DATE '2026-01-05'
             ELSE signup_date
        END AS membership_start
    FROM stg_members
),

spine AS (
    -- Every member in every snapshot they belong to, with the targets.
    -- A member is in a snapshot if their membership had started, they had not
    -- asked to cancel, and they were not frozen that month.
    SELECT
        s.snapshot_date,
        m.member_id,
        m.home_location_id,
        m.membership_start,


        -- What the member is charged this month: the revenue lost if they cancel.
        -- Blank for refunded months, where the original charge was not kept.
        CASE WHEN b.was_refunded = TRUE THEN NULL
             ELSE b.net_fee_paid
        END AS monthly_fee,
        b.plan_id,                          -- plan on this month's bill
        b.access_tier,                      -- Base or Premium access


        -- Targets: did the member ask to cancel between the snapshot date and the next one?
        -- Members who never cancelled have no request date, so COALESCE sets them to FALSE.
        COALESCE(
            c.request_date >= s.snapshot_date
            AND c.request_date < s.snapshot_date + INTERVAL 1 MONTH
            AND c.is_voluntary = TRUE,
            FALSE
        ) AS voluntary_cancel_next_month,  -- the member chose to cancel

        COALESCE(
            c.request_date >= s.snapshot_date
            AND c.request_date < s.snapshot_date + INTERVAL 1 MONTH
            AND c.is_voluntary = FALSE,
            FALSE
        ) AS involuntary_cancel_next_month  -- membership ended after failed payments

    FROM snapshots AS s
    CROSS JOIN members AS m                 -- every member with every snapshot date
    LEFT JOIN stg_cancellations AS c        -- keeps members who never cancelled
        ON c.member_id = m.member_id
    LEFT JOIN stg_billing AS b              -- the bill for the snapshot month, to check for a freeze
        ON b.member_id = m.member_id
       AND b.billing_month = s.snapshot_date
    WHERE m.membership_start < s.snapshot_date        -- membership had started
      AND (c.request_date IS NULL                      -- never asked to cancel
           OR c.request_date >= s.snapshot_date)       -- or asked after the snapshot
      AND b.is_frozen = FALSE                          -- not frozen that month
),

-- Visit features

visit_days AS (
    -- One row per member per day they came in. A double scan on the same day counts once.
    SELECT DISTINCT
        member_id,
        visit_date
    FROM stg_checkins
),

visits_last_month AS (
    -- Days the member came in during the month before the snapshot.
    -- Example: for the 2025-07-01 snapshot, visits from June 1 to June 30.
    -- Members with no visits keep their row and get 0.
    SELECT
        sp.snapshot_date,
        sp.member_id,
        COUNT(v.visit_date) AS visit_days_last_month
    FROM spine AS sp
    LEFT JOIN visit_days AS v
        ON v.member_id = sp.member_id
       AND v.visit_date >= sp.snapshot_date - INTERVAL 1 MONTH  -- on or after the 1st of last month
       AND v.visit_date < sp.snapshot_date                      -- before the snapshot date
    GROUP BY sp.snapshot_date, sp.member_id
),

last_visit AS (
    -- The member's most recent visit before the snapshot date, looking back as far as the data goes.
    -- Blank if they have no visit in the data before the snapshot.
    SELECT
        sp.snapshot_date,
        sp.member_id,
        MAX(v.visit_date) AS last_visit_date
    FROM spine AS sp
    LEFT JOIN visit_days AS v
        ON v.member_id = sp.member_id
       AND v.visit_date < sp.snapshot_date                      -- before the snapshot date
    GROUP BY sp.snapshot_date, sp.member_id
),

visits_prior_3_months AS (
    -- The member's usual level: average visit days per month in the 3 months before last month.
    -- Example: for the 2025-07-01 snapshot, visits from March 1 to May 31.
    -- Blank when the member had not started by the start of that window, or when the window
    -- starts before the check-in history begins on 2023-10-01 (only the 2024-01-01 snapshot).
    SELECT
        sp.snapshot_date,
        sp.member_id,
        CASE WHEN sp.membership_start > sp.snapshot_date - INTERVAL 4 MONTH                                           -- started after the window began
               OR sp.snapshot_date - INTERVAL 4 MONTH < '2023-10-01'                                           -- window starts before 2023-10-01
             THEN NULL
             ELSE COUNT(v.visit_date) / 3.0                                           -- visit days in the window, per month
        END AS avg_visit_days_prior_3_months
    FROM spine AS sp
    LEFT JOIN visit_days AS v
        ON v.member_id = sp.member_id
       AND v.visit_date >= sp.snapshot_date - INTERVAL 4 MONTH                                                 -- on or after the 1st, 4 months before
       AND v.visit_date < sp.snapshot_date - INTERVAL 1 MONTH                                                  -- before the 1st of last month
    GROUP BY sp.snapshot_date, sp.member_id, sp.membership_start
),

-- Money features

failed_payments AS (
    -- TRUE if any bill in the 3 months before the snapshot failed on the first try.
    -- Example: for the 2025-07-01 snapshot, the April, May and June bills.
    SELECT
        sp.snapshot_date,
        sp.member_id,
        COALESCE(BOOL_OR(fb.payment_status = 'failed' OR fb.payment_status = 'paid after retry'), FALSE) AS had_failed_payment
    FROM spine AS sp
    LEFT JOIN stg_billing AS fb
        ON fb.member_id = sp.member_id
       AND fb.billing_month >= sp.snapshot_date - INTERVAL 3 MONTH                                                  -- on or after the 1st, 3 months before
       AND fb.billing_month < sp.snapshot_date                                                  -- before the snapshot month
    GROUP BY sp.snapshot_date, sp.member_id
),

fee_history AS (
    -- Each member's normal monthly bills (not frozen, not refunded), with the fee
    -- they were charged 3 bills earlier, to spot price increases.
    SELECT
        member_id,
        billing_month,
        net_fee_paid,
        LAG(net_fee_paid, 3) OVER (PARTITION BY member_id ORDER BY billing_month) AS fee_3_bills_earlier
    FROM stg_billing
    WHERE is_frozen = FALSE AND was_refunded = FALSE                        -- leave out frozen and refunded months
)

-- Final table: the spine with each feature added

SELECT
    sp.*,
    vl.visit_days_last_month,

    -- Days since the member last came in. With no visit in the data, count from the later of
    -- their membership start and 2023-10-01, when the check-in history begins.
    sp.snapshot_date - COALESCE(lv.last_visit_date, GREATEST(sp.membership_start, DATE '2023-10-01')) AS days_since_last_visit,

    vp.avg_visit_days_prior_3_months,

    -- Last month compared with the member's usual level. Negative means they came in less than usual.
    vl.visit_days_last_month - vp.avg_visit_days_prior_3_months AS visit_change,

    -- TRUE for Oak Park members on snapshots whose visit look-back overlaps the
    -- 2025-04-07 to 2025-06-15 scanner gap, when about half of visits were not recorded
    sp.home_location_id = 5 AND sp.snapshot_date
        BETWEEN DATE '2025-05-01' AND DATE '2025-10-01' AS visit_data_unreliable,

    fp.had_failed_payment,

    -- TRUE if this month's fee is higher than 3 bills earlier (a price increase or an ended discount).
    -- FALSE when there are not yet 3 earlier bills to compare with.
    COALESCE(fh.net_fee_paid > fh.fee_3_bills_earlier, FALSE) AS had_price_increase

FROM spine AS sp
LEFT JOIN visits_last_month AS vl
    ON vl.member_id = sp.member_id
   AND vl.snapshot_date = sp.snapshot_date
LEFT JOIN last_visit AS lv
    ON lv.member_id = sp.member_id
   AND lv.snapshot_date = sp.snapshot_date
LEFT JOIN visits_prior_3_months AS vp
    ON vp.member_id = sp.member_id
   AND vp.snapshot_date = sp.snapshot_date
LEFT JOIN failed_payments AS fp
    ON fp.member_id = sp.member_id
    AND fp.snapshot_date = sp.snapshot_date
LEFT JOIN fee_history AS fh
    ON fh.member_id = sp.member_id
   AND fh.billing_month = sp.snapshot_date;
