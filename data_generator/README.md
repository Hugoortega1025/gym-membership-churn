# Data generator

This folder stands in for Hudson Ridge Fitness's membership system. Its
output, the CSV files in `data/raw/`, is treated as the export the gym sent.
Everything after that (validation, SQL, analysis) is written as if the data
were real.

## Why the code is not here yet

The generator's code contains the true effect sizes and the planted data
issues. Publishing it before the analysis would reveal the answers. The code
is kept outside the repo until the end of the project. Then it is added here
together with a comparison of what the analysis found against what was built in.

## How it works (high level)

- It simulates the gym month by month from October 2023 to September 2026:
  sign-ups, monthly billing, outreach, cancellations, freezes, visits,
  classes and personal training.
- Members who were already active in October 2023 are created first, with
  sign-up dates going back to when each location opened.
- Each member has a usual visit rate that changes over time. Cancellation
  risk each month depends on member traits, recent behavior, location,
  price, season and outreach, plus randomness for things the gym cannot see.
- Data issues are added after the simulation, the way a real export picks
  them up.
- A fixed random seed (2026) means the same command always produces exactly
  the same files.

## Calibration

The overall numbers were checked against the ranges in `docs/data_spec.md`
part 5:

| Measure | Target | Generated |
|---|---|---|
| Total monthly cancellation rate | 2.5–3.5% | 2.78% |
| Share of cancellations from failed payments | 15–25% | 19.7% |
| Visits per member per week | mostly 1–3 | 1.65 on average |
| Active members at export | about 12,000 | 12,534 |

## Output

| File | Rows (seed 2026) |
|---|---|
| locations.csv | 6 |
| plans.csv | 4 |
| plan_prices.csv | 6 |
| members.csv | 23,352 |
| billing_monthly.csv | 411,121 |
| checkins.csv | 2,930,890 |
| class_bookings.csv | 402,556 |
| pt_packages.csv | 1,566 |
| pt_sessions.csv | 47,351 |
| cancellations.csv | 11,445 |
| contacts.csv | 14,199 |
| pilot_assignments.csv | 1,577 |

The data files are not committed to git (about 180 MB).
