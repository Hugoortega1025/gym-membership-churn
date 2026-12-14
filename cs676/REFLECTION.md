# Reflection

CS676 Project 3. Back to the [course write-up](README.md).

## What I learned

The biggest thing I learned was starting from a business problem and working
back to the methods of the course, instead of starting from a model. Deciding
who a front desk should call each month is what made the course concepts
concrete for me: it decided the target, why accuracy was useless, why the split
had to be by time, and why the models were judged at a fixed number of calls.

The project also showed me how machine learning applies in a domain I am
familiar with and that is personal to me. I go to a mid-sized gym, so I had a
sense of what members do before they cancel and what gyms offer to keep them.
The analysis confirmed some of that and changed some of it: the members most at
risk were not the ones who had stopped coming, but new members who had not
settled in yet. My guess, which the data cannot test, is that new members are
not yet part of the gym's community, where faces are familiar, and have not
tried what the gym offers, such as a personal training session or a class they
could try without committing to pay.

The course concept that made the most sense on this data was the bootstrap. The
test showed a gain over the 21-day rule, and the bootstrap showed that the gain
stayed above zero when the test lists were resampled, so it was not luck. It
also showed that the difference between logistic regression and gradient
boosting was noise rather than a real gain, which is what made the choice
between them a question of simplicity.

## Challenges

The hardest part for me was the regularization setting, C. At first I expected
it to matter, and it did not: every value from 0.01 to 10 gave the same result.
It made sense once I saw why. With about 124 cancellations behind each model
column, no feature was resting on luck, so there was nothing for the penalty to
hold back.

The second challenge was translating overfitting into business terms. An
overfit model looks excellent on past months and does worse on new ones, so the
front desk would call the wrong people while everyone believed the list was
good. The deep random forest did exactly that. Judging every model only on
months it never saw is what made the final list one the front desk can trust.

## What I would do differently

I would plan for "does a call help?" from the start. The model ranks who is
likely to cancel, which is different from whether a call would keep that
member. I would use a randomized pilot to learn that.
