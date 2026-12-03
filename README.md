# Membership Churn and Revenue Risk

Which members should a gym chain's front desks contact each month to protect
the most recurring revenue with the staff time they have, and does that beat
the rule the gym uses today?

This project answers that question for Hudson Ridge Fitness, a fictional
chain of six mid-range gyms in suburban New York, using a synthetic membership
system export (October 2023 to September 2026). Status: in progress. The data
is validated, the SQL pipeline is built and tested, and exploratory analysis
has started.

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
what was built in. The generator (or a data sample) will be released with the
final submission. More: [data_generator/README.md](data_generator/README.md).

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
  → (next) pilot analysis, models, economics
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

- Python 3.14: pandas, matplotlib, seaborn; scikit-learn, statsmodels and
  scipy for the modeling and statistics still to come
- SQL in DuckDB (command line and Python), organized in staging and mart
  layers
- Jupyter notebooks in VS Code
- git and GitHub

## How to run it

1. Create a virtual environment and install the packages:
   ```
   python3 -m venv ~/.virtualenvs/gym-churn
   source ~/.virtualenvs/gym-churn/bin/activate
   pip install -r requirements.txt
   ```
2. Put the 12 CSV files in `data/raw/`. They are not committed (about 180 MB);
   see the Data section for when the generator or a sample will be available.
3. From the repository root, build the database with the DuckDB command line:
   ```
   duckdb data/processed/gym.duckdb
   .read sql/run_staging.sql
   .read sql/marts/mart_member_month.sql
   .read sql/tests/test_mart_member_month.sql
   ```
   Every test should report 0 failures. Quit DuckDB (`.quit`) before opening
   the notebooks, since only one program can open the database file at a time.
4. Run the notebooks in order: 01 and 02 (validation), then 03 (exploration).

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

Early exploration (notebook 03, sections 1–3):

- In an average month, 2.32% of members ask to cancel. The monthly rate stayed
  between 1.66% and 2.89% with no upward trend, including after the 2025 price
  changes. It is seasonal: lowest from October to December and highest every
  January (2.64%, 2.69%, 2.64%).
- Voluntary cancellations remove about $15,400 of monthly revenue each month
  on average. In dollars this was higher in 2026, but as a share of revenue it
  stayed between 2.35% and 2.50% a year: the dollars grew because there are
  more members and the average fee is higher, not because more members leave.
- Monthly fees billed to members in the snapshots were not flat: they rose
  from about $534,000 a month in January 2024 to about $772,000 in September
  2026.
- Station Square has the lowest churn (1.83% a month) but loses the most
  revenue, about $4,200 a month, because it has about twice as many members as
  any other location.

Next: member traits and behaviors, the 21-day rule against front desk
capacity, the pilot, the models, and the economics (see the proposal below).

## CS676 Project 3 proposal

### Title and description

Membership Churn and Revenue Risk: ranking which gym members to contact each
month, compared against the gym's current rule.

I started this project in October 2026 as a personal portfolio project. The
framing, data design, validation and SQL pipeline (everything above under
"Results so far" and "How it works") were done before the course project. The
CS676 portion is the analysis that runs on the finished table: the exploratory
analysis, the models, their evaluation, and the economics.

### Objectives and goals

- Find which member traits and behaviors are associated with cancelling in
  the next month, and where most of the lost revenue comes from.
- Train and evaluate models that rank members by risk, and compare them with
  the gym's current "no visit in 21 days" rule at the same number of contacts
  (about 260 per location per month).
- Estimate whether outreach pays for itself after staff time and offer costs,
  and how much that answer depends on the assumptions.

### Planned approach and methods

| Method | Course session | How it is used here |
|---|---|---|
| Logistic regression with regularization (ridge, lasso) | Sessions 04, 06 | First model: easy to explain to the Director, and regularization keeps about 25 features from overfitting |
| Tree-based models (random forest or gradient boosting) | Session 08 | Compared with logistic regression, to see whether the extra complexity pays off |
| Time-based validation instead of shuffled k-fold | Session 05, HW3 | Train on earlier snapshots and test on later ones. Shuffled folds would put a member's later months in training while testing on their earlier months, which leaks the future |
| Classification metrics at real capacity: precision, recall, lift, ROC and PR AUC | Session 12 | Only about 2.3% of rows are cancellations, so accuracy is useless. The main measure is how many real cancellers are in each location's top 260 |
| Bootstrap intervals | Session 05 | Ranges on model results, the pilot effect and the return on investment, instead of single numbers |
| k-means segmentation (optional) | Session 11, HW5 | Member segments for the exploratory analysis, if time allows |

Not used: support vector machines and deep learning. The data is a table of
about 25 columns, where they rarely do better than the methods above, and the
Director needs to understand why a member is on the list. Logistic regression
and tree models can be explained; these cannot, as easily.

Technologies: Python (pandas, scikit-learn, statsmodels, scipy, matplotlib,
seaborn), SQL in DuckDB, Jupyter, git.

### Scope

By December 18: the exploratory analysis, the models trained and evaluated
against the 21-day rule, the economics, and this README with final results.
The pilot analysis (did last spring's texts reduce cancellations?) is included
if time allows.

After the course: a dashboard, a decision memo for the Director, and a dbt
version of the SQL pipeline.

### Expected outcomes

- A ranked monthly contact list method per location, with its results against
  the 21-day rule at the same capacity.
- An estimate of revenue protected, the cost of outreach, and the save rate
  needed to break even, with ranges.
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
  (sections 1–3 done)

## AI assistance

I used Claude (Anthropic) as an assistant throughout. The project structure
and the data generator were built with AI assistance, from a specification I
designed. AI also drafted some repetitive code (later validation sections,
simple staging files, some of the mart's features) and first drafts of
documentation, which I reviewed and edited. The business framing and the
analytical decisions are mine.

## Repository layout

```
docs/                project charter, data spec, validation checklist,
                     data quality report, analysis table design
data_generator/      what the synthetic data is and how it was calibrated
notebooks/           01–02 validation, 03 exploratory analysis
sql/staging/         one cleaned table per source file
sql/marts/           mart_member_month, the analysis table
sql/tests/           tests for the analysis table
```
