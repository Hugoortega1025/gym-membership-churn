# Membership Churn: Who Should the Front Desk Call?

A six-location gym chain can only make about 260 retention calls per location
each month. Today it calls members who haven't visited in 21 days. This project
shows that a ranked list reaches 47% more of the members who are about to
cancel, with the same calls, and that those members need onboarding, not a
"we miss you" message.

Live app: [gym-membership-churn.streamlit.app](https://gym-membership-churn.streamlit.app).
Pick a location and month to see the model's call list next to the gym's
current rule.

Status: the data pipeline, analysis and model are done. Next: whether the
outreach pays for itself, and what the spring 2026 pilot shows.

## The situation

Hudson Ridge Fitness (fictional) runs six mid-range gyms in suburban New York.
Memberships are month to month with 30 days' notice. The chain raised prices in
2025, revenue did not grow the way the owner expected, and nobody knows whether
its retention efforts work.

The Director of Member Experience needs to decide, every month, which members
each front desk should contact and with what offer, and once, whether a ranked
list should replace the 21-day rule. Each front desk has about 5 hours a week
for outreach, about 260 contacts a month (an assumption from the
[charter](docs/project_charter.md)), so it cannot call everyone.

## What I found

### 1. Where cancellations come from

- About 2.3% of members ask to cancel each month. The rate did not rise after
  the 2025 price changes; it is seasonal, highest every January.
- Membership length is the clearest warning sign. Members in their first year
  are 29.5% of members but 46.6% of the revenue lost to cancellations.
- Revenue at the five older locations grew about 7–10% a year, in steps each
  January, which is likely why it looked flat during the year. It is a pricing
  and sign-up story, not a churn story.

### 2. The current rule misses most of them

The 21-day rule catches only 13.5% of the members who go on to cancel. Its list
holds 3.17% cancellers against 2.32% for all members, and at the largest
location the list is longer than the front desk can call.

### 3. A ranked list reaches 47% more, with the same calls

A model trained on 2024–2025 ranked members by their chance of cancelling, and
was tested on January to September 2026, months it never saw. Given exactly the
same number of calls as the rule (8,622 over 9 months), its lists held 414
members who went on to cancel, against 282 for the rule. Resampling the monthly
lists puts the gain at 95 to 170 more members (95% interval), so it is not luck.
It beat the rule at every location, including one that opened in 2026.

![Cancellers on the list by method](reports/figures/capacity_comparison.png)

### 4. The two lists call different people

| Average on the list | 21-day rule | Model |
|---|---|---|
| In first year | 27% | 76% |
| Months as member | 35 | 9 |
| Days since last visit | 49 | 15 |
| Lives over 30 minutes' drive away | 7% | 29% |
| Joined on a discount | 22% | 46% |

The rule mostly reaches long-time members who have already stopped coming. The
members most likely to cancel next are new members who still come in a little
and have not settled in.

## Recommendations

1. Replace the 21-day rule with the ranked list, at the same number of calls.
2. Make the call an onboarding offer for first-year members: a free class or
   personal training session of their choice, with no obligation to buy, and
   help setting goals.
3. Run it first as a pilot with a comparison group, to measure how many members
   a call actually keeps before rolling it out.
4. Fix two billing gaps found while checking the data: 772 joining fees (3.3%)
   were waived with no promotion recorded (up to $115,028 not collected), and
   33 members paid for a month after their membership ended ($1,978.67 likely
   owed back).

## How it was built

```
data/raw/ (12 tables, never edited)
  → notebooks 01–02: data validation (pandas)
  → sql/staging/: 12 cleaned tables (DuckDB)
  → sql/marts/: one row per member per month, tested (351,671 rows)
  → notebook 03: exploratory analysis
  → notebook 04: models vs the 21-day rule
  → streamlit_app.py: the monthly call list
```

- Data: a synthetic membership export I designed to mirror a real gym's system
  (23,327 members, 2.9 million check-ins, October 2023 to September 2026),
  calibrated to public industry figures where a source existed
  ([data spec](docs/data_spec.md)). No real gym data was available. The
  generator will be released later with a comparison of what was built in and
  what the analysis found.
- Each monthly row holds only what the gym knew on the 1st of the month, so the
  model never uses the future. Churn is dated by the cancellation request, not
  the end of the membership, because with 30 days' notice the end date is too
  late to act.
- Models: logistic regression, random forest and gradient boosting, validated by
  time. Logistic regression and gradient boosting tied; logistic regression was
  kept because it is simpler to run and explain. Full methods, tuning and
  validation: [cs676/README.md](cs676/README.md).
- Tools: Python (pandas, scikit-learn, matplotlib, seaborn), SQL in DuckDB,
  Streamlit.

## Limits

- The data is synthetic, so the results show the method, not real gym behavior.
- The model ranks who is likely to cancel, not who a call would keep. That is
  what the pilot in recommendation 3 would measure.
- 260 contacts per location per month is an assumption.

## Next

1. Economics: what the extra members reached are worth, what outreach costs,
   and the share of contacted members who must stay for it to pay.
2. The spring 2026 pilot: whether contacting members changed who stayed.

## Run it

1. Install the packages:
   ```
   python3 -m venv ~/.virtualenvs/gym-churn
   source ~/.virtualenvs/gym-churn/bin/activate
   pip install -r requirements.txt
   ```
2. Run the app (`streamlit run streamlit_app.py`) or notebooks 03 and 04. They
   read the included analysis table
   ([data/sample/mart_member_month.parquet](data/sample/mart_member_month.parquet)),
   so no database build is needed. Notebook 03's section 7 needs the full
   database.
3. Full pipeline: put the 12 raw CSV files in `data/raw/` (not committed), then
   from the repository root:
   ```
   duckdb data/processed/gym.duckdb
   .read sql/run_staging.sql
   .read sql/marts/mart_member_month.sql
   .read sql/tests/test_mart_member_month.sql
   ```
   Every test should report 0 failures. Quit DuckDB before opening the
   notebooks.

## Repository layout

```
notebooks/           01–02 validation, 03 exploratory analysis, 04 modeling
sql/                 staging tables, the member-month table, and its tests
src/churn_model.py   the final model, used by the app
streamlit_app.py     the monthly call list app
data/sample/         the analysis table
reports/figures/     charts saved by notebook 04
docs/                charter, data spec, data quality report, table design
data_generator/      what the synthetic data is and how it was calibrated
cs676/               course write-up (CS676, Pace University) and reflection
```

## AI assistance

The project data generator was built with AI assistance, from a specification I
designed.
