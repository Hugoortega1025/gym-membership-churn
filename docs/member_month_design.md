# member_month: Design

Status: agreed 2026-11-26, before any SQL was written.
Built in: `sql/marts/mart_member_month.sql` (DuckDB), from the staging tables.

## 1. Purpose: the decision this table supports

On the 1st of every month, each Hudson Ridge front desk has about 5 hours a
week for outreach, roughly 260 contacts per location per month (assumption:
5 minutes per contact, see the charter). They cannot contact everyone, so
the question every month is: which members do we contact, and which do we
leave alone?

Today the answer is the "no visit in 21 days" rule. This table is what lets
us test whether a better list exists, and whether contacting anyone pays
for itself. Every later step reads from it:

| Later step | What it takes from member_month |
|---|---|
| Revenue lost (charter question 1) | Monthly fee and the target, by location, plan, membership length and sign-up month |
| What is associated with cancelling (question 2) | The features vs the target |
| The model vs the 21-day rule (question 4) | Both rank the same members on the same snapshot; compare who cancels among the top 260 per location |
| Does outreach pay (question 5) | Fee at risk per member, for the members each list would contact |

If a column does not help one of these, it does not belong here.

## 2. Grain

One row per active member per snapshot date. Key: member_id + snapshot_date.

Think of each snapshot as a photo of the gym taken on the morning of the
1st: everyone who is a member that morning, what we knew about them up to
then (features), and what they did in the following month (target).

## 3. Snapshot dates

The 1st of every month from 2024-01-01 to 2026-09-01: 33 snapshots.

- Snapshots fall on the 1st because members are billed on the 1st, and the
  front desk list is made at the start of the month.
- The first snapshot is 2024-01-01, not 2023-10-01. The export's history
  starts in October 2023, so an earlier photo would show 0 visits for the
  months before it. Those visits are unknown, not zero, and a model would
  read them as members who stopped coming. Starting in January gives every
  photo 3 full months of history.
- The last snapshot is 2026-09-01. Its target month (September) ends on the
  export date. A 2026-10-01 photo would show nobody cancelling, only because
  October is not in the data (censoring).

## 4. Who is in each photo

A member is in the snapshot if, on the morning of the 1st:

1. Their membership has started: they signed up before the snapshot date.
   For North Ridge pre-sale members, the membership starts on opening day,
   2026-01-05, since nobody could use the gym before then. Their first photo
   is 2026-02-01.
2. They have not asked to cancel. Members serving their 30-day notice are
   out: they already decided, and the list is for reaching people before
   they ask.
3. Their membership has not ended.
4. Their membership is not frozen that month.

Being in the photo does not depend on visiting. Dropping members who
stopped coming would drop the members most at risk.

Worked cases for the 2025-06-01 snapshot:

| Member | In or out | Why |
|---|---|---|
| Joined 2025-05-20 | In | Already a member on June 1 |
| Joined 2025-06-03 | Out | Not a member yet; first photo is July 1 |
| Asked to cancel 2025-05-25, ends 2025-06-24 | Out | Serving notice; already decided |
| Frozen for June 2025 | Out | Paused, not choosing to stay or leave |
| Cancellation effective 2025-04-30 | Out | Already gone |
| Payment failed in May, still a member | In | Still a member; the failed payment is a feature |

## 5. Targets

| Column | TRUE when |
|---|---|
| voluntary_cancel_next_month | The member submits a voluntary cancellation request on or after the snapshot date and before the next snapshot |
| involuntary_cancel_next_month | A membership ending from failed payments starts in that same month (reported separately; not what the list predicts) |

- We use the request date, not the effective date. The request is when the
  member decides; by the effective date it is too late to do anything.
- The window is the calendar month (`>= snapshot_date` and `< snapshot_date
  + 1 month`), not exactly 30 days. With 30 days, a request on the 31st of a
  31-day month would fall into no window and never be counted. The charter
  says "next 30 days"; this is what that means in practice.

## 6. Features

All features use only data from before the snapshot date. Windows are
calendar months: "last month" for the 2025-06-01 photo is May 2025.

| Group | Column | Window | Why it might be associated with cancelling |
|---|---|---|---|
| Visits | visit_days_last_month | Last month | Members who stop coming are the obvious risk |
| Visits | avg_visit_days_prior_3_months | The 3 months before last month | The member's usual level |
| Visits | visit_change | Last month minus usual | A drop from their own normal, not from everyone's |
| Visits | days_since_last_visit | Up to the snapshot | What the 21-day rule uses |
| Money | monthly_fee | Last bill (net of refunds) | Higher fee, more reason to shop around; also the revenue at risk |
| Money | had_failed_payment | Last 3 months | Money trouble or a card about to expire |
| Money | had_price_increase | Fee on this month's bill vs 3 normal bills earlier (frozen and refunded months skipped) | Price changes were one of my churn drivers. Uses the fee charged, not list_price: list_price is the catalog price, which rose in February 2025 while existing Base and Premium members kept their old fee |
| Money | got_price_notice_email | Any time before the snapshot | The 2025 price notice emails |
| Money | plan_id, access_tier | Last bill | Legacy members pay old prices |
| Classes and PT | classes_attended_last_3_months | Last 3 months (attended, not just booked) | A member who only uses equipment can get that cheaper elsewhere; classes are something they would lose by leaving |
| Classes and PT | has_active_pt_package | On the snapshot | Paying for PT shows commitment |
| Membership | months_as_member | Calendar months from start to snapshot (DATE_DIFF counts month boundaries, so a member who joined May 20 is at 1 on June 1) | New members leave more often |
| Membership | joined_in_january | At sign-up | Many January sign-ups are gone by spring (charter) |
| Membership | is_discounted_signup | At sign-up | Joined on a promotion or waived fee |
| Membership | referred_by_member | At sign-up | A friend at the gym |
| Profile | age_band, distance_band | At sign-up | Age and how far they drive |
| Profile | home_location_id | Current | Locations differ in size, amenities and crowding |
| Contacts | got_we_miss_you_email | Last month | The gym's automated email already flagged them |

Rules for the features:

- Unknown is not zero. A member with less than 4 months of membership has
  no full "usual level", so avg_visit_days_prior_3_months and visit_change
  are blank (NULL) for them, not 0. Missing age_band stays blank.
- avg_visit_days_prior_3_months is also blank on the 2024-01-01 snapshot:
  its window (September to November 2023) starts before the check-in
  history. Months a member was frozen count as 0 visits in the window, which
  can lower their usual level (small; noted, not fixed).
- monthly_fee, plan_id and access_tier come from the bill for the snapshot
  month, not last month's. The price for the coming month is set before the
  1st, so it is known that morning, and it is the revenue lost if the member
  cancels. Last month's bill was the first plan, but 3,007 rows had a frozen
  month before the snapshot, billed at the $9.99 freeze fee, which would
  have hidden their real price. What happens to the snapshot month's bill
  (paid, failed, refunded) is the future and is not used. 24 rows whose
  snapshot-month bill was refunded get a blank fee, because staging keeps
  only the total after the refund.
- Visits are counted as visit days (one per member per day), so double
  scans never count twice.
- A member with no visit in the data gets days_since_last_visit counted
  from the start of their membership, since that is how long the gym has
  gone without seeing them, or from 2023-10-01 if they joined earlier,
  because the check-in history starts then and older visits are unknown.
  (First build: 1,187 rows are long-time members with no visit since
  2023-10-01; counting from their sign-up would have given up to 3,835 days.)
- Nothing from the future: no cancellation reason, no totals computed over
  all the data, no pilot information on photos taken before the pilot.

## 7. Rules from validation

| Finding (data quality report) | How member_month handles it |
|---|---|
| Oak Park's scanners missed about half of all visits from 2025-04-07 to 2025-06-15 | Rows for Oak Park members on the 2025-05-01 to 2025-10-01 photos get visit_data_unreliable = TRUE (their 4-month look-back overlaps the gap; corrected from 2025-09-01 once the usual level was defined as months 2 to 4 before the snapshot). They stay in the table for churn rates and revenue, because cancellations and billing were not affected. They are left out when training the model and when comparing it with the 21-day rule, which would wrongly flag them. |
| 45 bills dated after a membership ended (33 paid, $1,978.67) | Not counted as revenue; most likely charges the gym owes back, flagged for the Director. They fall after the member left, so they are in no photo. |
| Double scans | Visits counted as visit days |
| North Ridge pre-sale sign-ups | Membership starts on opening day (section 4) |
| Activity after the effective date | Not used: the member is in no photo after they leave |

## 8. Tests (run after every build)

All of these are in `sql/tests/test_mart_member_month.sql`; each query returns
0 failures. First full build (2026-11-30): 351,671 rows, 26 columns, all tests pass.

- member_id + snapshot_date is unique.
- No row for a member who was serving notice, frozen or gone on the
  snapshot date.
- Every TRUE in voluntary_cancel_next_month matches a voluntary request in
  stg_cancellations inside that month.
- Row counts per snapshot are plausible: compare with the about 12,500
  active members at export (data_generator/README.md).
- voluntary_cancel_next_month and involuntary_cancel_next_month are never
  both TRUE on the same row.
- Reconciliation: every voluntary request since 2024-01-01 in
  stg_cancellations is either a TRUE in the mart or explained by the photo
  rules. First build: 8,604 requests, 8,155 TRUE; the other 449 were members
  who joined and asked to cancel in the same month (390, never in a photo
  before asking) or were frozen at the start of that month (59).

## 9. Parked for later

- Did North Ridge pull members away from the older locations? A separate
  question, not part of this table.
- Oak Park visits by members whose home is another location are also
  affected by the scanner gap; the flag only covers Oak Park home members.
  Small, and noted here so it is not forgotten.
