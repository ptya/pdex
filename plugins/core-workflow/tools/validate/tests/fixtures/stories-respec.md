# F-002 Scheduled transactions — user stories

## Goal

Set up a transaction once, say how often it repeats, and see the next one ahead of time in the
register.

## Non-goals

- Emails or push alerts when something is due

## Interview record

- A1 — Q: Can a recurrence be paused?
  A: no. pause does not exist. it runs until i remove it
- A2 — Q: Does a recurrence have an end date?
  A: no end date. when i want it to stop i delete it
- A3 — Q: Does a future row count in the balance?
  A: no, only when the day comes. then it counts, even before i approve it
- A4 — Q: What does rejecting an occurrence do?
  A: it removes that one row. the series carries on
- A5 — Q: Where is a series edited?
  A: from the row in the register. i do not want a separate page for it
- A6 — Q: Do approve and reject ask for confirmation?
  A: no confirmation, they just happen
- A7 — Q: Is catch-up after a long absence capped?
  A: no cap. it lands everything that is due and a toast tells me how many

## Decision log

- **D1** (from A1): A recurrence has no pause. It runs until it is removed.
- **D2** (from A2): A recurrence has no end date. It ends when it is removed.
- **D3** (from A3): A future row counts in no balance; once its day arrives it counts, before approval.
- **D4** (from A4): Rejecting an occurrence removes that one row; the series carries on.
- **D5** (from A5): There is no manager page; a series is edited from its row in the register.
- **D6** (from A6): Approve and reject act at once, without a confirmation dialog.
- **D7** (from A7): Catch-up is uncapped; a toast says how many rows landed.

## Gap candidates

- G1: Whether the person is emailed when an occurrence lands.

## Dispositions

| Behavior | Disposition | Statements |
| -------- | ----------- | ---------- |
| A future row counts in no balance | re-affirmed | D3 |
| A recurrence can be paused and resumed | removed | D1 |
| Rejecting an occurrence ends the series | changed | D4 |
| A recurrence may carry an optional end date | re-affirmed | D2 |
| The manager page lists every series | changed | D5 |
| Approving a landed row needs no confirmation | re-affirmed | D6 |
| The landing toast | new | — |
| Backfill is capped at 90 days with a skipped notice | removed | D7 |
| Weekday is kept on monthly repeats | re-affirmed | D9 |
| Month-end clamp | kept | D2 |
| Multi-select approve without confirmation | re-affirmed | |
