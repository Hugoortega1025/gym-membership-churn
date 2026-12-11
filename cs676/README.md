# CS676 Project 3: Membership Churn and Revenue Risk

Status: in progress. Final submission due December 2026.

This folder is the course write-up for the CS676 part of a larger portfolio
project. The full project (data, SQL pipeline, validation) is described in the
[main README](../README.md). This page covers only what is needed to follow the
CS676 work.

## The question

Hudson Ridge Fitness, a fictional chain of six gyms, contacts members who have
not visited in 21 days, hoping to keep them from cancelling. Each front desk can
make about 260 contacts a month. Which members should each location contact each
month, and does a model's ranking beat the 21-day rule at the same number of
contacts?

## What to read

| Read | What it is |
|---|---|
| [notebooks/03_exploratory_analysis.ipynb](../notebooks/03_exploratory_analysis.ipynb) | Exploratory analysis: churn over time, revenue lost, member traits and behaviors, the 21-day rule against front desk capacity |
| [notebooks/04_modeling.ipynb](../notebooks/04_modeling.ipynb) | Modeling: pre-modeling checks, time-based split, the rule as a baseline, logistic regression, tree models, comparison at capacity |

Not needed for the course work: the validation notebooks (01–02) and the SQL
staging layer. They produce the analysis table the notebooks read.

## Data in two lines

A synthetic membership export (October 2023 to September 2026), built from a
specification I designed and calibrated to public industry figures. The
analysis table has one row per active member per month (351,671 rows), with
what the gym knew on the 1st of the month and whether the member asked to
cancel during that month. About 2.3% of rows are cancellations.

## Methods and course sessions

| Method | Course session | Where |
|---|---|---|
| Logistic regression with regularization | Sessions 04, 06 | Notebook 04, section 4 |
| Random forest and gradient boosting | Session 08 | Notebook 04, section 5 |
| Time-based validation instead of shuffled k-fold | Session 05, HW3 | Notebook 04, section 2 |
| Precision, recall, lift, ROC and PR AUC at real capacity | Session 12 | Notebook 04, section 6 |
| Bootstrap intervals | Session 05 | Notebook 04, section 7 |

Validation is by time: models are trained on January 2024 to June 2025, settings
are chosen on July to December 2025, and the final models are refit on both and
tested once on January to September 2026. Shuffled folds would train on a
member's later months and test on earlier ones.

## Results so far

On the test months, with the same 8,622 calls the 21-day rule would make:

| Method | Cancellers on the list | Precision | Recall | Lift |
|---|---|---|---|---|
| 21-day rule | 282 | 3.27% | 11.62% | 1.37 |
| Logistic regression | 414 | 4.80% | 17.07% | 2.01 |
| Gradient boosting | 408 | 4.73% | 16.82% | 1.98 |

- Both models reach about 47% more members who go on to cancel, with no extra
  front desk effort.
- The two models are essentially tied. Logistic regression is the
  recommendation, as it is simpler to run, maintain and explain.
- Using all 260 calls at every location, the models' lists contain 614 and 611
  cancellers (25% of all cancellers in the test months).

Still to add: bootstrap ranges on these differences, and what drives the
logistic regression ranking.

## Limitations

- The data is synthetic, so results show the method, not real gym behavior.
- The models rank who is likely to cancel, not who would stay if contacted.
  Whether outreach changes the outcome needs an experiment.
- 260 contacts per location per month is an assumption from the charter.

## How to run

See [How to run it](../README.md#how-to-run-it) in the main README, then run
notebooks 03 and 04.

## AI assistance

The project data generator was built with AI assistance, from a specification I
designed.
