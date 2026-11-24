# Data Quality Report

Client: Hudson Ridge Fitness (fictional; all data is synthetic)
Data: membership system export, October 2023 – September 2026
Prepared by: Hugo Ortega-Morales
Date: November 2026
Detail: notebooks/01_data_validation.ipynb (each table on its own) and
notebooks/02_cross_table_validation.ipynb (tables checked against each other)

## Summary (written after the checks)

The export is usable for the retention analysis once the fixes below are
applied. No problem is large enough to block the work, but two of them change
how the analysis is done, and three are business problems the gym should know
about regardless of this project.

Business problems found in the data:

1. Former members were billed after they left. 45 bills were issued for a
   month after the member's cancellation took effect; 33 were paid, a total of
   $1,978.67 the gym likely owes back.
2. Joining fees are waived without being recorded. 772 members (3.3%) joined
   for $0 outside any promotion, up to $115,028 in fees not collected.
3. How members heard about the gym is unreliable at two locations. At
   Lakeview and Oak Park, the front desk records most members as walk-ins,
   including over half of members who were referred by a friend.

Problems that change the analysis:

4. Oak Park's new scanners missed about half of all check-ins for 10 weeks
   (April 7 – June 15, 2025). Without a correction, Oak Park members would
   look like they stopped coming during that time.
5. Riverside sent texts to only 58 of the 131 members assigned to get one in
   the spring 2026 pilot. The pilot must be analyzed by assigned group.

## What was checked

All 12 tables, about 3.8 million rows. Each table was checked for missing
values, duplicates, values outside what the data spec allows, and impossible
dates (checklist: docs/validation_checklist.md). The tables were then checked
against each other: every record belongs to a real member, no activity after a
membership ended, the pilot was carried out as planned, and check-in volume is
steady over time.

## Issues and decisions

Decisions are applied in the SQL staging step. The raw files are never edited.

| Table | Issue | Rows affected | Decision |
|---|---|---|---|
| members | Duplicate rows | 25 exact copies | Keep one copy of each |
| members | Acquisition channel blank | 1,704 (7.3%), similar at every location | Label as "unknown" |
| members | Channel defaults to walk-in at Lakeview and Oak Park | 52.0% and 53.9% of referred members there recorded as walk-ins (0% elsewhere) | Treat channel as unreliable at those two locations; use referred_by_member for referrals |
| members | Joining fee waived with no promotion recorded | 772 (3.3%), up to $115,028 | Define discounted sign-ups by fee paid, not promotion code |
| members | Age band recorded as "Unknown" | 663 (2.8%) | Treat as missing |
| billing_monthly | Refunds recorded as a second, negative row | 30 member-months, all full refunds | One row per member-month with the net amount, plus a refund flag |
| billing_monthly | Billed for a month after the cancellation took effect | 45 bills: 33 paid ($1,978.67), 12 failed | Exclude from revenue; raise with the Director |
| checkins | Dates in the year 2062 | 6 | Exclude |
| checkins | Staff test scans at North Ridge before it opened (IDs not in members) | 40 | Exclude |
| checkins | Double scans (same member within 60 seconds) | 35,274, with a burst at Oak Park in June–July 2025 | Count visits as visit days (one per member per day) |
| checkins | Oak Park missed check-ins after its scanner change | 10 weeks (April 7 – June 15, 2025), about 48% of normal visits recorded | Mark the period; keep it from making Oak Park members look inactive |
| pt_sessions | Free intro sessions after the cancellation took effect | 19 | Ignore activity after the effective date |
| cancellations | Cancellation reason blank | 4,624 (40.4%); 64.7% at the front desk | Keep; always report how many reasons are blank |
| pilot_assignments | Riverside texted only part of its text group | 58 of 131 texted | Compare groups as assigned; also check without Riverside |
| class_bookings | Classes booked by Base members (classes are a Premium benefit) | 1,072 of 402,556 (0.3%) | Keep |

## Looked wrong, but normal business

- 348 members signed up before North Ridge opened: a pre-sale from December 1,
  2025 to January 4, 2026. Their membership is treated as starting on opening
  day, January 5, 2026.
- 303 cancellations take effect after the export date: members who asked to
  cancel in September 2026 and were still serving their 30-day notice.
- Billing does not lag: members are billed in the month they join, so a bill
  dated the 1st pays for that month.

## Open questions for the Director

1. Are staff allowed to waive joining fees, and is it tracked anywhere?
2. At Lakeview and Oak Park, is walk-in a default setting at the front desk,
   or do staff record how members signed up instead of how they heard about
   the gym?
3. Do blank acquisition channels come from the front desk or the online form?
4. Does the gym only sign up adults, or are teens on a parent's membership?
5. Did pre-sale members at North Ridge get a special offer?
6. Are Base members allowed to try classes?
7. Is the gym aware of the bills sent after cancellation, and were they refunded?

## Limitations for the analysis

- Acquisition channel can't be compared fairly across locations, because of
  Lakeview and Oak Park.
- Reasons for cancelling are blank 40% of the time, so they show part of the
  picture only.
- Oak Park visit counts for 10 weeks in spring 2025 are too low.
- The pilot is small (about 800 members per group), and one location followed
  it only partly, so its results will be uncertain.
