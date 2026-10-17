# Validation Checklist

Written before looking at the data.

For every check I write down how many rows fail, and then decide: fix it
in staging, flag it, or leave it and note it as a limitation. The raw data
is never edited.

## Completeness

1. Count the nulls in every column of every table. Some nulls are expected
   (cancellation reason, previous_member_id for members who never left,
   acquisition channel). The question is whether the nulls I find are the
   ones I expect.
2. Check whether nulls follow a pattern, for example blanks mostly at one
   location or in one time period.

## Uniqueness

3. Every ID is unique in its own table (member_id in members, checkin_id
   in checkins, and so on).
4. No duplicate events with different IDs, for example the same member
   checking in twice within a minute or two.
5. No member has two active memberships at the same time. A former member
   who rejoins should be linked through previous_member_id.

## Valid values

6. No negative fees, prices or discounts, and no discount larger than the fee.
7. No unknown plan names, access tiers, locations or category values
   (payment status, cancel type, scan method, distance band).

## Dates

8. No dates after the export date (2026-09-30).
9. No cancellation request before sign-up, and no effective date before
   the request date. The effective date should be about 30 days after
   the request.
10. No check-ins before a member signed up, and no check-ins at a location
    before it opened, unless they are clearly test check-ins.

## Links between tables

11. Every ID that points to another table exists there: every member_id in
    checkins, billing, bookings, PT, cancellations, contacts and the pilot
    list exists in members; every location_id exists in locations; every
    plan_id exists in plans.

## Business rules

12. No check-ins after a membership's effective cancellation date.
    Check-ins during the 30-day notice period are normal.
13. No billing after the effective cancellation date.
14. No class bookings by members with Base access. Personal training is
    open to everyone, so PT sessions for Base members are fine.

## Reconciliation

15. Billing matches membership status: active members have a billing row
    every month, cancelled members stop being billed.
16. Fees match the plan's list price for that period, allowing for legacy
    prices, grandfathering and discounts.
17. Frozen members are not billed the normal fee.
18. The pilot list matches the contact log: members in the text group have
    a pilot text, members in the no-text group do not.

## Volume over time

19. Row counts per month and per location stay steady, with no sudden
    drops, spikes or empty months that the business does not explain
    (January sign-ups are expected to spike).
