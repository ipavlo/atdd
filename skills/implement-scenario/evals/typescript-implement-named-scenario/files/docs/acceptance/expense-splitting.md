# Expense splitting: acceptance analysis

> Source: product brief "Split bills with friends" (v2)
> Status: draft, 2 open questions

## Summary
People in a group record shared expenses. Each expense is paid by one member and split between some or all members of the group. The app shows who owes whom and lets members record settlements.

## Actors and channels
| Actor | Goal(s) | Channel(s) |
|---|---|---|
| Member | Create groups, add expenses, see balances, settle up | Web app, REST API (for the mobile team) |

## Glossary
| Term | Meaning | Notes / synonyms to avoid |
|---|---|---|
| Group | A set of members who share expenses | not "team" |
| Expense | An amount paid by one member, split between participants | not "bill" |
| Participant | A member included in an expense's split | |
| Balance | Net amount a member is owed (+) or owes (−) within a group | |
| Settlement | A recorded payment from one member to another that reduces debt | not "repayment" |

## Capabilities

### C1. Member records a shared expense

**R1. An expense is split equally between its participants by default**
- **R1.E1 Equal split between three**
  Given a group with Alice, Bob and Carol
  When Alice adds an expense "Dinner" of 90.00 split between all three
  Then Alice's balance is +60.00, Bob's is −30.00 and Carol's is −30.00

- **R1.E2 Split with a subset of the group**
  Given a group with Alice, Bob and Carol
  When Bob adds an expense "Taxi" of 20.00 split between Bob and Carol
  Then Bob's balance is +10.00, Carol's is −10.00 and Alice's is 0.00

**R2. Cents that cannot be split evenly go to the payer's share**
- **R2.E1 Uneven cents**
  Given a group with Alice, Bob and Carol
  When Alice adds an expense of 10.00 split between all three
  Then Bob owes 3.33, Carol owes 3.33, and Alice's balance is +6.66

**R3. An expense must have a positive amount and at least one participant**
- **R3.E1 Zero amount is rejected**
  Given a group with Alice and Bob
  When Alice tries to add an expense of 0.00
  Then the expense is rejected because the amount must be positive
- **R3.E2 Participant from outside the group is rejected**
  Given a group with Alice and Bob, and Dave who is not in the group
  When Alice tries to add an expense split between Alice and Dave
  Then the expense is rejected because Dave is not a member

### C2. Member sees who owes whom

**R4. Debts are simplified to the fewest payments**
- **R4.E1 Chain of debts is simplified**
  Given a group with Alice, Bob and Carol
  And Bob owes Alice 10.00 and Carol owes Bob 10.00
  When anyone views the suggested payments
  Then the only suggested payment is Carol pays Alice 10.00

### C3. Member settles up

**R5. A settlement reduces the debt between two members**
- **R5.E1 Full settlement clears the balance**
  Given Bob owes Alice 30.00 in a group
  When Bob records a settlement of 30.00 to Alice
  Then Alice's and Bob's balances are 0.00
- **R5.E2 Overpaying is rejected** ⚠ Assumption A1
  Given Bob owes Alice 30.00 in a group
  When Bob tries to record a settlement of 40.00 to Alice
  Then the settlement is rejected because it exceeds what Bob owes

## Out of scope
- Multiple currencies
- Unequal splits by percentage or shares (next iteration)

## Candidate DSL vocabulary

### `groups`
| Call | Kind | Parameters (default) | Meaning | Used in |
|---|---|---|---|---|
| `createGroup(group, members)` | action | group alias, member aliases | Group exists with these members; members are registered if new | all |
| `registerMember(member)` | action | alias | A user who may not be in the group | R3.E2 |

### `expenses`
| Call | Kind | Parameters (default) | Meaning | Used in |
|---|---|---|---|---|
| `addExpense(group, paidBy, amount, splitBetween?=all members, description?="Expense")` | action | | | R1, R2, R4, R5 |
| `attemptAddExpense(...)` | action | same as addExpense | Records outcome for a rejection check | R3 |
| `confirmExpenseRejected(reason)` | check | reason ∈ {amountNotPositive, notAMember} | | R3 |

### `balances`
| Call | Kind | Parameters (default) | Meaning | Used in |
|---|---|---|---|---|
| `confirmBalance(group, member, amount)` | check | signed amount | | R1, R2, R5 |
| `confirmSuggestedPayments(group, payments)` | check | list of (from, to, amount) | | R4 |
| `recordSettlement(group, from, to, amount)` | action | | | R5 |
| `attemptRecordSettlement(...)` | action | | | R5.E2 |
| `confirmSettlementRejected(reason)` | check | reason ∈ {exceedsDebt} | | R5.E2 |

## Open questions and assumptions
| ID | Question | Assumption used meanwhile | Affects |
|---|---|---|---|
| A1 | Can a member overpay, creating a reverse debt? | No, overpaying is rejected | R5.E2 |
| Q2 | Can expenses be edited or deleted after being added? | Not in this iteration | — |
