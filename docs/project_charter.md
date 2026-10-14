# Project Charter: Membership Churn & Revenue Risk

Client: Hudson Ridge Fitness (fictional)
Prepared by: Hugo Ortega-Morales
Date: October 2026
Status: Approved at kickoff

Note: Hudson Ridge Fitness is a fictional company. All data in this project
is synthetic, generated to resemble a real gym membership system export.
Prices and benchmarks used to calibrate it come from cited public sources.

## 1. Client and stakeholders

Hudson Ridge Fitness is a mid-range, full-service gym chain with about six
suburban locations. Memberships are month-to-month with 30-day notice and
cost about $40–100 a month. Locations offer different amenities (sauna,
cycling studio, courts), and all offer classes and personal training.

| Role | What they decide | What they need from this project |
|---|---|---|
| Owner | Final approval on spending and direction | Evidence that a program makes or saves money |
| CFO | Checks costs and every number before it reaches the owner | Believable numbers, clear costs, no inflated promises |
| Director of Member Experience (main contact) | Runs retention across all locations; manages front desk leads | A plan they can take to the owner and staff will use |
| Location managers | Run each gym day to day; make local save offers | A process that fits current operations without extra work |
| Front desk staff (end users; many are also trainers) | Contact members each month | A short list: who to contact and what to offer |

## 2. Business problem

The chain raised prices last year, but revenue has stayed about flat,
which suggests more members are cancelling. Many January sign-ups are
gone by spring. Today there is no consistent retention process: save
offers depend on each manager, an automated "we miss you" email goes out
after 30 days without a visit, and nobody knows whether any of it works.

Front desk teams have about 5 hours a week per location for outreach, so
they cannot contact everyone. The chain needs to know how much revenue it
loses to cancellations, which members are worth contacting, which are not,
and whether outreach pays for itself. The owner wants a plan in place
before next January and needs a stable member base before opening another
location.

## 3. Decisions this work supports

- Monthly: on the 1st of each month, which members each location should
  contact, and with which action (no contact, text, free personal
  training session, freeze reminder).
- Strategic: whether to fund a retention program, at what size, and
  whether it should replace the current 21-days-without-a-visit rule.
- Secondary: how to handle future price increases for existing members.

## 4. Questions to answer

1. How much monthly revenue is lost to voluntary cancellations, and how
   does that differ by location, plan, membership length and sign-up month?
2. Which behaviors and member traits are associated with cancelling in
   the next 30 days (for example falling visits, days since last visit,
   failed payments, joining on a promotion)?
3. Did last spring's text pilot reduce cancellations among texted members
   compared with the randomly chosen members who were not texted? The
   pilot was not followed fully at every location, so the analysis must
   account for that.
4. Given front desk time, which members should be contacted each month,
   which should be left alone, and does this ranking beat the current
   21-day rule?
5. Does a retention program pay for itself after the cost of staff time
   and offers, and how much does that answer depend on the save rate?
6. (Secondary) Did existing members who got a price increase cancel more,
   and did the extra revenue outweigh the members lost?

## 5. Data

Source: export from the gym's membership software, about 3 years.

| Data | Contents |
|---|---|
| Members | Sign-up date, plan, home location, acquisition channel, sign-up promotion |
| Monthly billing | Fee actually paid (can differ from the current list price), discounts, failed payments, freezes |
| Plan prices | List price history by plan, including price increases |
| Check-ins | One row per key-fob scan |
| Class bookings | Bookings and attendance from the app |
| Personal training | Sessions and packages |
| Cancellations | Request date, effective date, reason (often blank) |
| Contact log | Last spring's pilot texts and other outreach |

Known issues to check during validation:
- Acquisition channel often defaults to "walk-in" or is blank.
- One location replaced its check-in scanners about 18 months ago, and
  its visit counts look wrong for a period.
- Cancellation reasons are often skipped at the front desk.
- One location did not complete its pilot list.

Privacy: the analysis uses member ID numbers only. No names or contact
details. Front desk staff match IDs to members on their side.

## 6. Definition of churn

- Churn means voluntary cancellation: the member asks to cancel, online
  or at the front desk.
- The event is the date of the cancellation request, not the date the
  membership ends. With 30-day notice, the end date comes too late to act.
- Prediction target: on each monthly snapshot date (the 1st of the month),
  did an active member submit a cancellation request in the next 30 days?
- Not included in a snapshot: members already serving their notice
  period, and members with a frozen membership.
- Cancellations caused by failed payments (involuntary churn) are measured
  and reported separately. They need a different fix (payment retries and
  reminders), not outreach.
- Only information available before each snapshot date can be used to
  predict churn.

## 7. Success criteria

| Stakeholder | Success looks like |
|---|---|
| Director | A monthly prioritized contact list per location, plus a clear figure for revenue lost to cancellations and where it is lost |
| Front desk staff | A list short enough to finish in about 5 hours a week, with a suggested action per member |
| CFO | Revenue and ROI estimates with ranges and stated assumptions, compared against the current 21-day rule |
| Owner | An honest answer on whether outreach is worth funding, and a small pilot proposal that shows results within about 3 months |

The project also succeeds if the honest answer is "outreach does not pay
for most members." That saves the chain money too.

## 8. Constraints and assumptions

- No new software or new staff. Outputs must work with current tools.
- No blanket discounts. The owner does not want members to learn that
  threatening to cancel gets a cheaper rate.
- Outreach capacity: about 5 hours a week per location, shared by the
  front desk team. One front desk lead per location owns the monthly list.
  Results will also be shown at 3 and 10 hours a week.
- Time per contact (assumption, not measured): about 5 minutes, with a
  range of 3 to 10. At 5 minutes, that is about 260 contacts per location
  per month. A real engagement would time 10 contacts to replace this guess.
- Allowed offers: a reminder that freezing is an option (a member who
  freezes stays a member), a half-price month, or a free personal training
  session. The free session costs a trainer's hour but can also become a
  personal training lead for that trainer.

## 9. Out of scope

- Forecasting new sign-ups or overall business growth.
- Marketing spend and acquisition channel budgeting (a possible later project).
- Personal training sales and upselling to members who are not at risk.
- A live, automated scoring system. This project delivers an analysis, a
  monthly list method and a pilot design, not production software.
