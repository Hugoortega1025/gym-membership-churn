# Membership Churn and Revenue Risk

Which members should a gym chain's front desks contact each month to protect
the most recurring revenue with the staff time they have, and does that beat
the rule the gym uses today?

This project answers that question for Hudson Ridge Fitness, a fictional
chain of six mid-range gyms in suburban New York, using a synthetic membership
system export (October 2023 to September 2026). Status: in progress. The data
is validated, the SQL pipeline is built and tested, and the exploratory
analysis and the models are done. The dollar value of outreach and the pilot
analysis are next.

Live app: [gym-membership-churn.streamlit.app](https://gym-membership-churn.streamlit.app). Pick a location and
month to see the model's call list next to the gym's current rule.

## The problem

Hudson Ridge sells month-to-month memberships with 30 days' notice. It raised
prices in 2025, revenue did not grow the way the owner expected, and nobody
knows whether its retention efforts work. Today the only rule is to reach out
to members who have not visited in 21 days. Each front desk has about 5 hours a
week for outreach, roughly 260 contacts a month per location (an assumption,
explained in the charter), so it cannot contact everyone.

The main stakeholder is the Director of Member Experience. The decisions this
work supports:

- Every month: which members each location should contact, and with which
  offer (a text, a free personal training session, a freeze reminder), and
  which members to leave alone.
- Once: whether to fund a retention program, and whether a ranked list should
  replace the 21-day rule.

Full framing: [docs/project_charter.md](docs/project_charter.md).

## Why I chose it

I wanted a project that starts from a business decision instead of a dataset.
Churn and recurring revenue matter to any subscription business, and gyms are
a domain I know as a member: I have watched my own gym's prices go up and seen
how it handles cancellations. The question is also realistic in a way that
forces the right methods: the gym can only contact a few hundred people a
month, so a model is only useful if it beats the current rule at that same
capacity.

## Data

The data is synthetic. No real gym data was available, so I designed a data
specification ([docs/data_spec.md](docs/data_spec.md)): the tables, the
fields, the prices, the drivers of cancelling, and the data quality problems a
real export would have. A generator then produced an export that follows it.
Overall rates were calibrated to public sources cited in part 5 of the spec
(an HFA 2025 benchmarking report and IHRSA retention studies, among others);
where no reliable source existed, the spec says so and uses an assumption.

The generator's code contains the true effects and the planted data problems,
so it is held back until the end of the project. That way the analysis has to
find them, and the final write-up can compare what the analysis found with
what was built in. The generator will be released after the course, with that
comparison. More: [data_generator/README.md](data_generator/README.md).

The finished analysis table is included in the repository
([data/sample/mart_member_month.parquet](data/sample/mart_member_month.parquet),
3 MB), so notebook 04 and most of notebook 03 run without the raw files.

The export has 12 tables covering 36 months. After cleaning:

| Table | Rows |
|---|---|
| Check-ins (one per door scan) | 2,930,844 |
| Monthly billing | 411,091 |
| Class bookings | 402,556 |
| Personal training sessions | 47,351 |
| Members | 23,327 |
| Contacts (emails and texts) | 14,199 |
| Cancellations | 11,445 |

## How it works

```
data/raw/ (12 CSVs, never edited)
  → notebooks 01–02: validation (pandas)
  → sql/staging/: 12 cleaned tables (DuckDB)
  → sql/marts/mart_member_month.sql: the analysis table
  → notebook 03: exploratory analysis
  → notebook 04: models vs the 21-day rule
  → (next) economics, pilot analysis
```

The analysis table, mart_member_month, has one row per active member per
month: a snapshot taken on the 1st of each month from January 2024 to
September 2026 (33 snapshots, 351,671 rows, 26 columns). Each row holds what
the gym knew about the member before that morning (visits, payments, price
changes, classes, personal training, membership length) and whether they
asked to cancel during the month that followed. Design decisions are in
[docs/member_month_design.md](docs/member_month_design.md), and six SQL tests
check the table after every build.

Churn here means a voluntary cancellation request, dated by when the member
asked, not when the membership ended, because with 30 days' notice the end
date is too late to act. Memberships that ended because payments failed are
counted separately, since the fix for those is different (payment reminders,
not a phone call).

## Technologies

- Python: pandas, matplotlib, seaborn; scikit-learn for the models
  (logistic regression, random forest, gradient boosting)
- SQL in DuckDB (command line and Python), organized in staging and mart
  layers

## How to run it

Quick start (notebooks 03 and 04 only): install the packages (step 1) and run
the notebooks. Without a built database they read the included analysis table
from `data/sample/`. Notebook 03's section 7 (revenue over time) needs the full
database, since it reads the billing and member tables.

Interactive app: online at [gym-membership-churn.streamlit.app](https://gym-membership-churn.streamlit.app), or locally with
`streamlit run streamlit_app.py` (after step 1). It trains
the final model on the included table in about a second and shows each
location's monthly call list, the comparison with the 21-day rule, and who is
on each list. The model code is in [src/churn_model.py](src/churn_model.py),
separate from the app.

Full pipeline:

1. Create a virtual environment and install the packages:
   ```
   python3 -m venv ~/.virtualenvs/gym-churn
   source ~/.virtualenvs/gym-churn/bin/activate
   pip install -r requirements.txt
   ```
2. Put the 12 CSV files in `data/raw/`. They are not committed (about 180 MB);
   the generator that produces them will be released after the course.
3. From the repository root, build the database with the DuckDB command line:
   ```
   duckdb data/processed/gym.duckdb
   .read sql/run_staging.sql
   .read sql/marts/mart_member_month.sql
   .read sql/tests/test_mart_member_month.sql
   ```
   Every test should report 0 failures. Quit DuckDB (`.quit`) before opening
   the notebooks, since only one program can open the database file at a time.
4. Run the notebooks in order: 01 and 02 (validation), 03 (exploration), then
   04 (modeling).

## Results so far

In progress. What is done:

Data quality ([docs/data_quality_report.md](docs/data_quality_report.md)):

- 45 bills were sent for a month after a membership had ended; 33 were paid,
  $1,978.67 the gym likely owes back.
- 772 joining fees (3.3%) were waived with no promotion recorded, up to
  $115,028 not collected.
- One location's new check-in scanners missed about half of all visits for 10
  weeks (April 7 to June 15, 2025). Those rows are flagged so those members do
  not look like they stopped coming.
- One location texted only 58 of the 131 members assigned to its text group
  in the spring 2026 pilot, so the pilot will be analyzed by assigned group.
- How members heard about the gym is unreliable at two locations, which record
  most sign-ups as walk-ins.

What the exploration found (notebook 03):

- Membership length is the clearest sign of who will cancel. Members in their
  first year are 29.5% of members but 46.6% of the revenue lost to
  cancellations.
- The 21-day rule catches few of the members who cancel: 13.5% of them, and
  its list holds 3.17% cancellers against 2.32% for all members. At the
  largest location its list is longer than the front desk can call.
- Churn did not rise after the 2025 price changes; it stayed between 1.66% and
  2.89% a month, highest every January. Revenue at the five older locations
  grew about 7–10% a year, in steps each January, which is likely why it
  looked flat during the year.

What the models found (notebook 04, tested on January to September 2026):

- Given the same number of calls the 21-day rule makes (8,622 over 9 months),
  a logistic regression ranking reaches 414 members who go on to cancel,
  against 282 for the rule, about 47% more for the same front desk time.
- The gain is not luck: resampling the monthly lists puts it at 95 to 170 more
  members (95% interval).
- Gradient boosting did the same, so the simpler logistic regression is the
  recommendation.
- The two lists hold different people. The rule calls long-time members who
  already stopped coming (35 months as members, 49 days since the last visit,
  on average). The model calls new members who have not settled in (76% in
  their first year, last visit 15 days ago). Outreach for them looks like
  onboarding, not "we miss you."

Method detail, tuning and figures: [cs676/README.md](cs676/README.md).

Next:

1. Economics: what the extra members reached are worth, what outreach costs,
   and the share of contacted members who must stay for it to pay.
2. The spring 2026 pilot: whether contacting members changed who stayed.
3. A Tableau dashboard, a dbt version of the SQL layer, and a short
   consulting-style deck for the Director.

## CS676 Project 3 proposal

The course write-up, with what to read and the results, is in
[cs676/README.md](cs676/README.md). The proposal below is kept as submitted on
December 4, with status notes added.

### Title and description

Membership Churn and Revenue Risk: ranking which gym members to contact each
month, compared against the gym's current rule.

I started this project in October 2026 as a personal portfolio project to accompany
what I was going to learn from the course. 
The CS676 portion is the analysis that runs on the finished table: the exploratory
analysis, the models and their evaluation.

### Objectives and goals

- Find which member traits and behaviors are associated with cancelling in
  the next month, and where most of the lost revenue comes from.
- Train and evaluate models that rank members by risk, and compare them with
  the gym's current "no visit in 21 days" rule at the same number of contacts
  (about 260 per location per month).
- Estimate whether outreach pays for itself after staff time and offer costs,
  and how much that answer depends on the assumptions. (Status: not part of
  the final course submission; moved to the next phase.)

### Planned approach and methods

| Method | Course session | How it is used here |
|---|---|---|
| Logistic regression with regularization (ridge, lasso) | Sessions 04, 06 | First model: easy to explain to the Director, and regularization keeps about 25 features from overfitting |
| Tree-based models (random forest or gradient boosting) | Session 08 | Compared with logistic regression, to see whether the extra complexity pays off |
| Time-based validation instead of shuffled k-fold | Session 05, HW3 | Train on earlier snapshots and test on later ones. Shuffled folds would put a member's later months in training while testing on their earlier months, which leaks the future |
| Classification metrics at real capacity: precision, recall, lift, ROC and PR AUC | Session 12 | Only about 2.3% of rows are cancellations, so accuracy is useless. The main measure is how many real cancellers are in each location's top 260 |
| Bootstrap intervals | Session 05 | Ranges on model results, the pilot effect and the return on investment, instead of single numbers |



Technologies: Python (pandas, scikit-learn, statsmodels, scipy, matplotlib,
seaborn), SQL in DuckDB.

### Scope

By December 18: the exploratory analysis, the models trained and evaluated
against the 21-day rule, and this README with final results.



### Expected outcomes

- A ranked monthly contact list method per location, with its results against
  the 21-day rule at the same capacity.
- An estimate of revenue protected, the cost of outreach, and the save rate
  needed to break even, with ranges. (Status: moved to the next phase.)
- An honest answer on whether a model is worth using here. If it does not beat
  the simple rule, or outreach does not pay, that is a valid result and saves
  the gym money too.

### Initial work showing progress

- Business framing and charter: [docs/project_charter.md](docs/project_charter.md)
- Data specification and calibration sources: [docs/data_spec.md](docs/data_spec.md)
- Validation notebooks and data quality report:
  [notebooks/01_data_validation.ipynb](notebooks/01_data_validation.ipynb),
  [notebooks/02_cross_table_validation.ipynb](notebooks/02_cross_table_validation.ipynb),
  [docs/data_quality_report.md](docs/data_quality_report.md)
- SQL staging layer (12 tables) and the tested analysis table:
  [sql/](sql/)
- Exploratory analysis started:
  [notebooks/03_exploratory_analysis.ipynb](notebooks/03_exploratory_analysis.ipynb)
  

## AI assistance

The project data generator was built with AI assistance, from a specification I
designed.

## Repository layout

```
docs/                project charter, data spec, validation checklist,
                     data quality report, analysis table design
data_generator/      what the synthetic data is and how it was calibrated
notebooks/           01–02 validation, 03 exploratory analysis, 04 modeling
cs676/               CS676 course write-up and reflection
reports/figures/     charts saved by notebook 04
data/sample/         the analysis table, so notebooks 03–04 and the app run without raw data
src/churn_model.py   the final model (same steps as notebook 04), used by the app
streamlit_app.py     the monthly call list app
sql/staging/         one cleaned table per source file
sql/marts/           mart_member_month, the analysis table
sql/tests/           tests for the analysis table
```
