"""
Churn model for the monthly retention call list.

Same steps as notebooks/04_modeling.ipynb: prepare the member-month table, split
by time, fit the final logistic regression on train + validation, and score the
test months (January to September 2026). Kept separate from the app, so the
model can be used without Streamlit.
"""

from pathlib import Path

import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

DATA_PATH = Path(__file__).resolve().parents[1] / "data" / "sample" / "mart_member_month.parquet"

LOCATION_NAMES = {
    1: "Hillcrest",
    2: "Riverside",
    3: "Lakeview",
    4: "Station Square",
    5: "Oak Park",
    6: "North Ridge",
}

# Front desk capacity per location per month (charter assumption)
DEFAULT_CALLS = 260

# The rule the gym uses today: contact members with no visit in 21 days or more
RULE_DAYS = 21

TARGET_COL = "voluntary_cancel_next_month"

# Feature lists, as decided in notebook 04 section 1
NUMERIC_COLS = [
    "monthly_fee",
    "visit_days_last_month",
    "days_since_last_visit",
    "visit_change",
    "classes_attended_last_3_months",
    "months_as_member",
]
CATEGORICAL_COLS = ["home_location_id", "plan_id", "age_band", "distance_band"]
BOOLEAN_COLS = [
    "visit_data_unreliable",
    "had_failed_payment",
    "had_price_increase",
    "got_price_notice_email",
    "has_active_pt_package",
    "joined_in_january",
    "is_discounted_signup",
    "referred_by_member",
    "got_we_miss_you_email",
    "usual_level_unknown",
]
FEATURE_COLS = NUMERIC_COLS + CATEGORICAL_COLS + BOOLEAN_COLS


def load_member_months(path=DATA_PATH):
    """Read the member-month table and apply the blank-value decisions from notebook 04."""
    df = pd.read_parquet(path)
    df["snapshot_date"] = pd.to_datetime(df["snapshot_date"])

    # Members with no usual visit level yet (recent joiners and the first snapshot)
    df["usual_level_unknown"] = df["avg_visit_days_prior_3_months"].isna()

    # 24 refunded months have no fee; none of them cancelled
    df = df.dropna(subset=["monthly_fee"]).copy()

    # Missing age is its own category
    df["age_band"] = df["age_band"].fillna("unknown")
    return df


def split_by_time(df):
    """Split by snapshot date: train + validation (2024-01 to 2025-12) and test (2026-01 to 2026-09)."""
    train = df[df["snapshot_date"].between("2024-01-01", "2025-06-01")].copy()
    train_valid = df[df["snapshot_date"].between("2024-01-01", "2025-12-01")].copy()
    test = df[df["snapshot_date"].between("2026-01-01", "2026-09-01")].copy()

    # Blank visit_change is filled with the training median, from training rows only
    median = train["visit_change"].median()
    train_valid["visit_change"] = train_valid["visit_change"].fillna(median)
    test["visit_change"] = test["visit_change"].fillna(median)
    return train_valid, test


def build_model(C=1.0):
    """Scale numbers, one-hot encode categories, keep yes/no columns, then logistic regression."""
    prep = ColumnTransformer([
        ("num", StandardScaler(), NUMERIC_COLS),
        ("cat", OneHotEncoder(handle_unknown="ignore"), CATEGORICAL_COLS),
        ("yes_no", "passthrough", BOOLEAN_COLS),
    ])
    return Pipeline([("prep", prep), ("logreg", LogisticRegression(C=C, max_iter=1000))])


def train_and_score(df):
    """Fit the final model on train + validation and return the test months with a risk score."""
    train_valid, test = split_by_time(df)
    model = build_model()
    model.fit(train_valid[FEATURE_COLS], train_valid[TARGET_COL])

    test["risk"] = model.predict_proba(test[FEATURE_COLS])[:, 1]
    test["location"] = test["home_location_id"].map(LOCATION_NAMES)

    # Position on each list within its location and month (1 = call first)
    group = ["snapshot_date", "home_location_id"]
    test["model_rank"] = test.groupby(group)["risk"].rank(ascending=False, method="first")
    test["rule_rank"] = test.groupby(group)["days_since_last_visit"].rank(ascending=False, method="first")
    test["rule_flag"] = test["days_since_last_visit"] >= RULE_DAYS
    return model, test


def compare_lists(test, calls):
    """
    Cancellers reached per location and month, for the rule and the model.

    The rule's list is every member at 21+ days without a visit (longest absence
    first), cut at the number of calls. The model gets exactly the same number of
    calls in each location and month, filled with its highest-risk members.
    """
    group = ["snapshot_date", "home_location_id"]
    rule_size = test.groupby(group)["rule_flag"].transform("sum").clip(upper=calls)

    on_rule_list = test["rule_rank"] <= rule_size
    on_model_list = test["model_rank"] <= rule_size

    lists = pd.DataFrame({
        "calls": on_rule_list.groupby([test[c] for c in group]).sum(),
        "rule_caught": (on_rule_list & test[TARGET_COL]).groupby([test[c] for c in group]).sum(),
        "model_caught": (on_model_list & test[TARGET_COL]).groupby([test[c] for c in group]).sum(),
    }).reset_index()
    lists["location"] = lists["home_location_id"].map(LOCATION_NAMES)
    return lists


if __name__ == "__main__":
    # Check against notebook 04: same calls as the rule, 414 (model) vs 282 (rule)
    member_months = load_member_months()
    _, scored = train_and_score(member_months)
    totals = compare_lists(scored, DEFAULT_CALLS)[["calls", "rule_caught", "model_caught"]].sum()
    print(totals.to_dict())
