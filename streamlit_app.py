"""
Monthly retention call list: Streamlit front end.

The model logic lives in src/churn_model.py; this file only builds the screens.
It scores past months (January to September 2026) with the model trained on
2024-2025, so each list can be checked against who actually cancelled.

    streamlit run streamlit_app.py
"""

import altair as alt
import pandas as pd
import streamlit as st

from src.churn_model import (
    DEFAULT_CALLS,
    LOCATION_NAMES,
    RULE_DAYS,
    TARGET_COL,
    compare_lists,
    load_member_months,
    train_and_score,
)

MODEL_COLOR = "#2a6f97"
RULE_COLOR = "#b8c4cc"
REPO_URL = "https://github.com/Hugoortega1025/gym-membership-churn"

st.set_page_config(page_title="Retention Call List", page_icon="📋", layout="wide")


# Data and model: trained once per session, then reused by every screen
@st.cache_resource(show_spinner="Training the model on 2024-2025 data...")
def get_scored_members():
    member_months = load_member_months()
    model, scored = train_and_score(member_months)
    return scored


@st.cache_data
def get_list_comparison(calls):
    return compare_lists(get_scored_members(), calls)


@st.cache_data
def bootstrap_gap(calls, rounds=2000):
    # Resample whole location-month lists with replacement, as in notebook 04 section 7
    lists = get_list_comparison(calls)
    gaps = []
    for i in range(rounds):
        sample = lists.sample(frac=1, replace=True, random_state=i)
        gaps.append(sample["model_caught"].sum() - sample["rule_caught"].sum())
    gaps = pd.Series(gaps)
    return gaps.quantile(0.025), gaps.quantile(0.975)


def member_traits(row):
    # Plain-language traits shown next to each member (descriptive, not the model's internal weights)
    traits = []
    if row["months_as_member"] <= 12:
        traits.append("First year")
    if row["distance_band"] == "over 30":
        traits.append("30+ min drive")
    if row["visit_days_last_month"] == 0:
        traits.append("No visits last month")
    elif not row["usual_level_unknown"] and row["visit_change"] < 0:
        traits.append("Visiting less than usual")
    if row["is_discounted_signup"]:
        traits.append("Discounted sign-up")
    if row["joined_in_january"]:
        traits.append("Joined in January")
    if row["got_we_miss_you_email"]:
        traits.append("Got 'we miss you' email")
    return ", ".join(traits)


scored = get_scored_members()

# Sidebar: what the front desk lead picks each month
with st.sidebar:
    st.header("Settings")
    location_id = st.selectbox(
        "Location",
        options=sorted(scored["home_location_id"].unique()),
        format_func=lambda i: LOCATION_NAMES[i],
        index=3,
    )
    months = sorted(scored.loc[scored["home_location_id"] == location_id, "snapshot_date"].unique())
    month = st.selectbox("Month", options=months, format_func=lambda d: pd.Timestamp(d).strftime("%B %Y"))
    calls = st.slider("Calls the front desk can make", min_value=50, max_value=400,
                      value=DEFAULT_CALLS, step=10)
    st.divider()
    st.caption(
        "Simulated data for Hudson Ridge Fitness, a fictional gym chain. The model was trained on "
        "January 2024 to December 2025 and scores January to September 2026, so every list can be "
        "checked against who actually cancelled that month."
    )
    st.caption(f"[Project repository]({REPO_URL})")

st.title("Monthly Retention Call List")
st.markdown(
    "Which members should the front desk call this month? A logistic regression ranks every member "
    f"by their chance of cancelling, compared with the gym's current rule: call anyone with no visit "
    f"in {RULE_DAYS} days or more."
)

tab_list, tab_compare, tab_who, tab_about = st.tabs(
    ["This month's list", "Model vs rule", "Who is on each list", "About the model"]
)

# One location, one month
members = scored[(scored["home_location_id"] == location_id) & (scored["snapshot_date"] == month)].copy()
rule_size = int(min(members["rule_flag"].sum(), calls))
rule_list = members[members["rule_rank"] <= rule_size]
model_same = members[members["model_rank"] <= rule_size]
model_full = members[members["model_rank"] <= calls].sort_values("model_rank")

with tab_list:
    st.subheader(f"{LOCATION_NAMES[location_id]}, {pd.Timestamp(month).strftime('%B %Y')}")

    k1, k2, k3, k4 = st.columns(4)
    k1.metric("Members this month", f"{len(members):,}")
    k2.metric(f"On the {RULE_DAYS}-day rule's list", f"{rule_size:,}",
              help=f"Members with no visit in {RULE_DAYS}+ days, longest absence first, up to the number of calls.")
    k3.metric("Cancellers reached, same calls",
              f"{int(model_same[TARGET_COL].sum())} vs {int(rule_list[TARGET_COL].sum())}",
              delta=int(model_same[TARGET_COL].sum() - rule_list[TARGET_COL].sum()),
              help="Members who cancelled that month: the model's top list vs the rule's list, same number of calls.")
    k4.metric(f"Cancellers reached, all {len(model_full)} calls", f"{int(model_full[TARGET_COL].sum())}",
              help="The rule runs out of names; the model can always name the next riskiest member.")

    table = pd.DataFrame({
        "Call order": model_full["model_rank"].astype(int),
        "Member ID": model_full["member_id"].astype(str),
        "Risk": model_full["risk"] * 100,
        "Months as member": model_full["months_as_member"],
        "Days since last visit": model_full["days_since_last_visit"],
        "Visits last month": model_full["visit_days_last_month"],
        "Cancelled that month": model_full[TARGET_COL],
        "Traits": model_full.apply(member_traits, axis=1),
    })
    st.dataframe(
        table,
        hide_index=True,
        width="stretch",
        height=420,
        column_config={
            "Call order": st.column_config.NumberColumn("#", width="small"),
            "Member ID": st.column_config.TextColumn("Member"),
            "Risk": st.column_config.ProgressColumn(
                "Risk", format="%.1f%%", min_value=0,
                max_value=float(scored["risk"].max() * 100), width="small"),
            "Months as member": st.column_config.NumberColumn("Tenure (months)"),
            "Days since last visit": st.column_config.NumberColumn("Days since visit"),
            "Visits last month": st.column_config.NumberColumn("Visits last month"),
            "Traits": st.column_config.TextColumn(width="large"),
            "Cancelled that month": st.column_config.CheckboxColumn("Cancelled", width="small"),
        },
    )
    st.caption(
        "Risk is the model's predicted chance the member asks to cancel this month. Even the riskiest "
        "members usually stay, so the list improves the odds; it does not name certain leavers. "
        "'Cancelled that month' is shown because these months are history."
    )
    st.download_button("Download this list (CSV)", table.to_csv(index=False),
                       file_name=f"call_list_{LOCATION_NAMES[location_id]}_{pd.Timestamp(month):%Y_%m}.csv")

with tab_compare:
    lists = get_list_comparison(calls)
    total_calls = int(lists["calls"].sum())
    rule_total = int(lists["rule_caught"].sum())
    model_total = int(lists["model_caught"].sum())
    low, high = bootstrap_gap(calls)

    st.subheader("All locations, January to September 2026")
    st.markdown(
        f"Each month, at every location, the model gets exactly as many calls as the rule makes "
        f"(members at {RULE_DAYS}+ days, at most {calls})."
    )
    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Calls", f"{total_calls:,}")
    c2.metric("Cancellers reached by the rule", f"{rule_total}")
    c3.metric("Cancellers reached by the model", f"{model_total}",
              delta=f"{(model_total / rule_total - 1) * 100:.0f}% more")
    c4.metric("Extra reached, 95% interval", f"+{low:.0f} to +{high:.0f}",
              help="Bootstrap: the 53 location-month lists resampled 2,000 times.")

    by_month = lists.groupby("snapshot_date")[["rule_caught", "model_caught"]].sum().reset_index()
    by_month = by_month.melt("snapshot_date", var_name="method", value_name="cancellers")
    by_month["method"] = by_month["method"].map({"rule_caught": f"{RULE_DAYS}-day rule",
                                                 "model_caught": "Model"})
    chart = (
        alt.Chart(by_month)
        .mark_bar()
        .encode(
            x=alt.X("yearmonth(snapshot_date):O", title=None),
            xOffset="method:N",
            y=alt.Y("cancellers:Q", title="Cancellers on the list"),
            color=alt.Color("method:N", title=None,
                            scale=alt.Scale(domain=[f"{RULE_DAYS}-day rule", "Model"],
                                            range=[RULE_COLOR, MODEL_COLOR])),
            tooltip=["method", "cancellers"],
        )
        .properties(height=320, title="Cancellers on the list each month, same calls")
    )
    st.altair_chart(chart, width="stretch")

    by_location = lists.groupby(["home_location_id", "location"])[["calls", "rule_caught", "model_caught"]].sum()
    by_location = by_location.reset_index(level=0, drop=True)
    by_location["extra"] = by_location["model_caught"] - by_location["rule_caught"]
    by_location.index.name = "Location"
    st.markdown("**By location, January to September 2026**")
    st.dataframe(
        by_location.rename(columns={"calls": "Calls", "rule_caught": "Cancellers, rule",
                                    "model_caught": "Cancellers, model", "extra": "Extra reached"}),
        width="stretch",
    )
    st.caption("North Ridge opened in January 2026, so the model never saw it in training.")

with tab_who:
    st.subheader("The two lists hold different members")
    st.markdown(
        f"{LOCATION_NAMES[location_id]}, {pd.Timestamp(month).strftime('%B %Y')}, "
        f"same {rule_size} calls for both lists."
    )
    profile = pd.DataFrame({
        f"{RULE_DAYS}-day rule's list": [
            (rule_list["months_as_member"] <= 12).mean() * 100,
            rule_list["months_as_member"].mean(),
            rule_list["days_since_last_visit"].mean(),
            (rule_list["distance_band"] == "over 30").mean() * 100,
            rule_list["is_discounted_signup"].mean() * 100,
            rule_list["joined_in_january"].mean() * 100,
        ],
        "Model's list": [
            (model_same["months_as_member"] <= 12).mean() * 100,
            model_same["months_as_member"].mean(),
            model_same["days_since_last_visit"].mean(),
            (model_same["distance_band"] == "over 30").mean() * 100,
            model_same["is_discounted_signup"].mean() * 100,
            model_same["joined_in_january"].mean() * 100,
        ],
    }, index=["In first year (%)", "Months as member (average)", "Days since last visit (average)",
              "Live 30+ min drive away (%)", "Discounted sign-up (%)", "Joined in January (%)"]).round(1)
    st.dataframe(profile, width="stretch")
    st.info(
        "The rule mostly reaches long-time members who have already stopped coming. The model's list is "
        "mostly newer members who still come in a little: outreach for them looks like onboarding "
        "(a class, a personal training session, checking how it is going), not \"we miss you.\""
    )

with tab_about:
    st.subheader("How the model was built")
    st.markdown(
        f"""
- **Data:** one row per active member per month (351,671 rows), holding only what the gym knew on
  the 1st of the month. Target: the member asked to cancel during that month (about 2.3% of rows).
- **Validation by time:** trained on January 2024 to June 2025, settings chosen on July to December
  2025, then refit on both and tested once on January to September 2026. A random split would let
  the model learn from a member's later months.
- **Models compared:** logistic regression, random forest and gradient boosting. Logistic regression
  and gradient boosting tied; logistic regression was kept because it is simpler and easier to explain.
- **Result on the test months:** with the same 8,622 calls as the {RULE_DAYS}-day rule, the model's
  lists held 414 members who went on to cancel against 282 (about 47% more; 95% interval +95 to +170).
- **Limits:** the data is simulated; the model ranks who is likely to cancel, not who a call would
  keep; 260 calls per location per month is an assumption.

Full write-up: [course README]({REPO_URL}/blob/main/cs676/README.md) ·
notebook: [04_modeling.ipynb]({REPO_URL}/blob/main/notebooks/04_modeling.ipynb)
"""
    )
