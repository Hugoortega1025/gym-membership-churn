<h1 align="center">CS676 Project 3</h1>
<h2 align="center">Predicting Membership Churn to Prioritize Retention Outreach</h2>

Using ML methods to rank which gym members to contact each month, compared against the gym's
current standard rule.

The full project (data specification, SQL pipeline, data validation)
is described in the [main README](../README.md). This page covers purely the data
science algorithmic scope for the course project: exploratory analysis, model choice,
validation, tuning, evaluation at real capacity, uncertainty and
interpretation.

## Executive summary

**Business Problem**: which gym members should each location contact each
month (about 260 calls per location), and does a model's ranking beat the gym's
current rule of calling members with no visit in 21 days?

I compared logistic regression with regularization, a random forest and
gradient boosting against the 21-day rule. Instead of a random split (such as
80/20), the data was split by time, the way the model would be used: models
were fit on 18 monthly snapshots (January 2024 to June 2025), settings were
chosen on the next 6 (July to December 2025) by PR AUC, since accuracy is
meaningless when about 2% of members cancel, and the final models were refit on
both and tested once on the last 9 (January to September 2026). A random split
would let a model learn from a member's later months while being tested on
earlier ones.

Over the 9 test months, the 21-day rule's lists added up to 8,622 calls
(everyone at 21+ days without a visit, at most 260 per location per month).
Each model was given exactly the same number of calls at each location and
month, filled with its own highest-risk members. Logistic regression's lists
held 414 members who went on to cancel, against 282 for the rule (precision
4.80% vs 3.27%). A bootstrap over the 53 location-month lists puts the gain at
[+95, +170] cancellers (95% interval), which excludes zero, so the gain is
statistically significant at the 5% level. Gradient boosting matched it: the
difference from logistic regression is [−19, +32] cancellers, which includes
zero. The random forest overfit as its trees grew deeper. Logistic regression
was chosen: same results as boosting, one stable setting, no overfitting, and
easy to explain.

The model does not stop churn; it gives the front desk a better list of who to
call. Membership length drives the ranking most: 76% of the model's list are
first-year members who last visited 15 days ago on average, while the rule's
list is mostly long-time members gone 49 days. In effect it is an onboarding
list.

Live app: [gym-membership-churn.streamlit.app](https://gym-membership-churn.streamlit.app) shows the final model's
monthly call list for any location and test month, next to the 21-day rule.

## Project Context

Hudson Ridge Fitness, a fictional chain of six gyms, contacts members who have
not visited in 21 days, hoping to keep them from cancelling. Each front desk can
make about 260 contacts a month (an assumption from the
[charter](../docs/project_charter.md): about 5 hours a week at about 5 minutes
per contact). The question: which members should each location contact each
month, and does a model's ranking beat the 21-day rule at the same number of
contacts?

The answer, from the test months (January to September 2026): with the same
number of calls the rule makes, a logistic regression ranking reaches 414
members who go on to cancel, against 282 for the rule, about 47% more. Using bootstrap
resampling on the test set, the 95% confidence interval showed the gain over the baseline rule
is +95 to +170 (+95, +170) cancelers. Because the interval excludes zero, the performance
gain is statistically significant at the 5% level and robust to sampling variation.

## Why I chose it

I wanted a project that starts from a business decision instead of a dataset.
Churn matters to any subscription business, and gyms are a domain I know as a
member. The question also forces the right methods: the gym can only contact a
few hundred people a month, so a model is only useful if it beats the current
rule at that same capacity, and accuracy is useless when about 2% of members
cancel in a month.

## What to read

| Notebooks | What it is |
|---|---|
| [notebooks/03_exploratory_analysis.ipynb](../notebooks/03_exploratory_analysis.ipynb) | Exploratory analysis: churn over time, revenue lost, member traits and behaviors, the 21-day rule against front desk capacity, revenue over time |
| [notebooks/04_modeling.ipynb](../notebooks/04_modeling.ipynb) | Modeling: pre-modeling checks, time-based split, the rule as a baseline, logistic regression, random forest and gradient boosting, comparison at capacity, bootstrap, feature drivers |

Outside the course scope but in the main page: the validation notebooks (01–02) and the SQL
staging layer. They produce the analysis table the notebooks read.

## Data

A synthetic membership export (October 2023 to September 2026), generated from
a specification I designed and calibrated to public industry figures where a
source existed ([data spec](../docs/data_spec.md)). The data is synthetic
because no real gym data was available.

The analysis table, mart_member_month, has one row per active member per month:
a snapshot on the 1st of each month from January 2024 to September 2026, 351,671
rows. Each row holds only what the gym knew before that morning (visits,
classes, personal training, payments, price changes, membership length, sign-up
details) and the target.

Target: voluntary_cancel_next_month, TRUE if the member asked to cancel during
the month after the snapshot. Cancellations are dated by the request, not the
end of the membership, because with 30 days' notice the end date is too late to
act. Memberships ended by failed payments are a separate outcome, left out of
the model, because the fix is a payment reminder, not a front desk call. The
base rate is 2.32% of member-months.

## Methods

### Course methods applied

| Method | Course session | Where |
|---|---|---|
| Logistic regression with regularization | Sessions 04, 06 | Notebook 04, section 4 |
| Random forest and gradient boosting | Session 08 | Notebook 04, section 5 |
| Time-based validation instead of shuffled k-fold | Session 05 | Notebook 04, section 2 |
| Precision, recall, lift, ROC and PR AUC | Session 12 | Notebook 04, sections 3 and 6 |
| Bootstrap intervals | Session 05 | Notebook 04, section 7 |


### Preparing the features (notebook 04, section 1)

- Columns were sorted into IDs, target, excluded, numeric, categorical and
  yes/no lists. involuntary_cancel_next_month was excluded because it happens
  after the snapshot.
- Blanks: a member's usual visit level needs three earlier months of check-ins,
  so it is blank for recent joiners and everyone on the first snapshot (51,079
  rows). Those rows cancelled at 3.15% against 2.18%, so dropping them would
  remove a higher-risk group. visit_change was filled with the training median
  and a flag column, usual_level_unknown, marks the filled rows. Missing age
  became the category "unknown". 24 refunded months with no fee were dropped.
- Overlap: monthly fee and months as member have a correlation of −0.77
  (long-time members are on older, cheaper plans). visit_change is exactly
  last month's visits minus the usual level, and access tier repeats plan, so
  the usual level and access_tier were dropped.
- In the model pipeline, numeric columns are standardized, categories are
  one-hot encoded (36 model columns in all), and every step is fitted on
  training rows only.

### Validation by time (section 2)

| Period | Snapshots | Rows | Cancellations | Base rate | Used for |
|---|---|---|---|---|---|
| Train | Jan 2024 – Jun 2025 | 187,895 | 4,461 | 2.37% | Fitting |
| Validation | Jul – Dec 2025 | 61,988 | 1,268 | 2.05% | Choosing settings |
| Test | Jan – Sep 2026 | 101,764 | 2,426 | 2.38% | Final grade, used once |

Shuffled k-fold would train on a member's later months and test on earlier
ones, which leaks the future. After settings were chosen on validation, each
final model was refit on train + validation and scored once on the test months.
The target is a one-month window fully known before the next snapshot, so no
gap between periods is needed.


### Leakage controls

- Every feature is computed only from data before the snapshot date; the target comes from the month after it.
- Scaling and the median fill are fitted on training rows only, inside a scikit-learn Pipeline, then applied unchanged to validation and test rows.
- The split is by time, and the test months were scored once, after all settings were chosen.


### Baseline: the 21-day rule (section 3)

On the test months the rule flags 12.57% of the members who cancel (recall),
and 3.19% of the members it flags cancel (precision), a lift of 1.34. Its list
is too long at the largest location (363 a month on average against the 260
contacts cap).

### Models and tuning (sections 4 and 5)

Settings were compared by PR AUC on the validation months. PR AUC rewards
putting cancellers at the top of the list; a random list scores about the base
rate (0.0205 on validation).

Accuracy is not used: a model that predicts no one cancels would be 97.62% accurate on the test months (1 − 0.0238), while catching no one. PR AUC and precision at a fixed number of calls measure what matters here.


Logistic regression (regularization strength C, where a smaller C is a
stronger penalty):

| C | 0.001 | 0.01 | 0.1 | 1 | 10 |
|---|---|---|---|---|---|
| Validation PR AUC | 0.0313 | 0.0317 | 0.0317 | 0.0317 | 0.0317 |

The penalty barely matters. Regularization holds back coefficients that rest on little evidence, and here there are about 124 training cancellations per model column (4,461 across 36 columns). Training and validation PR AUC are close once divided by each period's base rate (1.61x and 1.55x), thus, the model does not overfit. The default, C = 1, was kept.


Random forest (300 trees, tree depth varied):

| Depth | 4 | 6 | 8 | 10 | 12 | 16 |
|---|---|---|---|---|---|---|
| Training PR AUC | 0.0422 | 0.0646 | 0.1317 | 0.2904 | 0.5344 | 0.8979 |
| Validation PR AUC | 0.0308 | 0.0312 | 0.0310 | 0.0303 | 0.0291 | 0.0270 |

Deeper trees memorize the training rows: at depth 16 training PR AUC reaches
0.8979 while validation falls. The best forest, depth 6, does not beat
logistic regression, so it was not carried forward.

This is the bias–variance trade-off: shallow trees underfit, deep trees overfit, 
and the best depth sits in between.


Gradient boosting: the best setting was 3 leaves at a 0.05 learning rate,
validation PR AUC 0.0333, with larger trees doing steadily worse (0.0306 at 31
leaves). The learning rate made almost no difference. A 3-leaf tree can only ask two questions, so very small trees doing best means the signal is mostly simple effects that add up. 


Refit on train + validation, the average predicted risk on the test months is
2.45% for logistic regression and 2.36% for gradient boosting, against an
actual 2.38%.


## Results

### Comparison at front desk capacity (section 6)

Each month, each location's members are ranked by each model method, and the top of
the list is called. Comparison A gives the models exactly the number of calls
the rule makes (members at 21+ days, at most 260) in every location and month.
Comparison B lets the models fill all 260 calls; the rule has no more names to
add.

| Comparison | Method | Calls | Cancellers on the list | Precision | Recall | Lift |
|---|---|---|---|---|---|---|
| A: same calls | 21-day rule | 8,622 | 282 | 3.27% | 11.62% | 1.37 |
| A: same calls | Logistic regression | 8,622 | 414 | 4.80% | 17.07% | 2.01 |
| A: same calls | Gradient boosting | 8,622 | 408 | 4.73% | 16.82% | 1.98 |
| B: all 260 | Logistic regression | 13,780 | 614 | 4.46% | 25.31% | 1.87 |
| B: all 260 | Gradient boosting | 13,780 | 611 | 4.43% | 25.19% | 1.86 |

![Cancellers on the list by method](../reports/figures/capacity_comparison.png)

Over the whole ranked list (test months):

| Method | PR AUC | ROC AUC |
|---|---|---|
| 21-day rule (days since last visit) | 0.0259 | 0.528 |
| Logistic regression | 0.0358 | 0.616 |
| Gradient boosting | 0.0390 | 0.621 |

Logistic regression catches more cancellers than the rule at every location
with the same calls, from 10 to 34 more over the 9 months, including North
Ridge, a location that opened in 2026 and was never seen in training (35 vs
19).

### Uncertainty -- Bootstrapping (section 7)

The test months are 53 location-month lists (6 locations × 9 months, minus North Ridge's first month). Resampling those lists with replacement 2,000 times gives a range for each gap:

| Gap (same calls) | Observed | 95% bootstrap interval |
|---|---|---|
| Logistic regression minus rule | 132 | 95 to 170 |
| Logistic regression minus gradient boosting | 6 | −19 to 32 |

![Bootstrap distribution of the gap vs the rule](../reports/figures/bootstrap_gap_vs_rule.png)

The performance gain over the 21-day rule was not by luck. 
Additionally, the two ML models are statistically indistinguishable. The confidence
interval spans zero [-19, +32]. The data cannot prove that either model is genuinely better than the other. 

### What drives the ranking (section 8)

Permutation importance on the test months (how much PR AUC drops when one column
is shuffled): months as member matters most (about 8% of PR AUC), then visits
last month, home location, distance, discounted sign-up, referral, classes and
January sign-up. Age, price changes and failed payments barely matter.

Permutation importance was used instead of the model's coefficients. With every category one-hot encoded, a raw coefficient compares values within its own category, and coefficients of overlapping features are hard to read one by one.

![Permutation importance](../reports/figures/feature_importance.png)

The two lists hold different members:

| Average on the list | 21-day rule | Logistic regression |
|---|---|---|
| In first year | 27% | 76% |
| Months as member | 35 | 9 |
| Days since last visit | 49 | 15 |
| Lives over 30 minutes' drive away | 7% | 29% |
| Discounted sign-up | 22% | 46% |
| Joined in January | 15% | 35% |
| Referred by a member | 15% | 4% |

## Conclusions

1. A logistic regression ranking is the recommended way to build the monthly
   contact list. With the same front desk effort it reaches about 47% more
   members who go on to cancel (95% interval: 95 to 170 more over 9 months).
2. Gradient boosting performs the same. Logistic regression is kept because it
   is simpler to run, maintain and explain, not because it is better.
3. The 21-day rule mostly reaches long-time members who have already stopped coming.
   The members most likely to cancel next are newer members who still come in a
   little. Outreach for them should look like onboarding (a class, a personal
   training session, checking how it is going), not a "we miss you."

## Limitations

- The data is synthetic, so results show the method, not a current real gym behavior.
- The model ranks who is likely to cancel, not who would stay if contacted.
  Whether a call changes the outcome needs an experiment.
- 260 contacts per location per month is an assumption from the charter.

## Technologies

- Python: pandas, scikit-learn (Pipeline, ColumnTransformer, StandardScaler,
  OneHotEncoder, LogisticRegression, RandomForestClassifier,
  HistGradientBoostingClassifier, permutation_importance), matplotlib, seaborn
- SQL in DuckDB

## How to run it

1. Install the packages as described in
   [How to run it](../README.md#how-to-run-it) in the main README (step 1).
2. Run [notebooks/04_modeling.ipynb](../notebooks/04_modeling.ipynb) top to
   bottom. No database build is needed: the analysis table is included as
   [data/sample/mart_member_month.parquet](../data/sample/mart_member_month.parquet)
   (3 MB), and the notebook reads it when the database is not present. It runs
   in about a minute, reproduces every number on this page, and saves its three
   charts to reports/figures/.
3. [notebooks/03_exploratory_analysis.ipynb](../notebooks/03_exploratory_analysis.ipynb)
   runs the same way, except section 7 (revenue over time), which needs the full
   database built from the raw files.

## Reflection

What I learned, the challenges, and what I would do differently: [REFLECTION.md](REFLECTION.md).

## AI assistance

The project data generator was built with AI assistance, from a specification I
designed.
