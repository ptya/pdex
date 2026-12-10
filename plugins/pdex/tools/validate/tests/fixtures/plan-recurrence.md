# Scheduled transactions

## Goal

Set up a transaction once, say how often it repeats, and see the next one ahead of time in the
register.

## Drivers

- Rent and subscriptions are re-typed every month today.

## Non-goals

- Emails or push alerts when something is due
- Projected future balances

## Interview record

- A1 — Q: Does a recurrence have an end date?
  A: no need, we do things simple, as ynab. a scheduled transaction ends, when it is removed
- A2 — Q: A monthly repeat started on the 31st, in a 30-day month?
  A: clamp style -> 31st always, unless the month has less, then the last day.
- A3 — Q: Can a transaction dated in the future be approved?
  A: yes, a transaction dated in the future can not be approved
- A4 — Q: An approved transaction whose date is edited into the future?
  A: correct, if a transaction moves into the future, it loses all flags that a future transaction can not have
- A5 — Q: Editing the next iteration of a recurrence: that one, or all later ones too?
  A: if i change one, it applies to that one and all the next ones. without a confirmation screen.
- A6 — Q: Where does an iteration go in the register when its date arrives?
  A: moved down where it would be if it were just entered
- A7 — Q: Does it count in the balance once its date has arrived?
  A: yes, this is no longer future, it is included in the balance

## Decision log

- **D1** (from A1): A recurrence has no end date. It ends when it is removed.
- **D2** (from A2): A monthly repeat started on the 31st falls on the 31st where the month has one
  and on the last day where it does not.
- **D3** (from A2): The same clamp applies to repeats started on the 29th and 30th.
- **D4** (from A3, A4): An approved transaction whose date is moved into the future goes back to
  waiting and loses its cleared flag.
- **D5** (from A3, A4): A reconciled transaction's date is locked, so it can never be moved into
  the future.
- **D6** (from A5): A change to the next iteration applies to it and every later one, after a
  confirmation dialog.
- **D7** (from A1): A recurrence may carry an optional end date.
- **D8** (from A6, A7): When an iteration's date arrives, the row moves out of the Scheduled
  section to where a freshly entered row of that date would sit, and counts in the balance before
  approval.
- **D9**: Rejecting an iteration ends the recurrence.
- **O1**: Whether a yearly repeat started on 29 February falls on 28 February or 1 March.

## Gap candidates

- G1: What a yearly repeat started on 29 February does in a non-leap year.
- G2: Whether the person is emailed when an iteration lands.
- G3: Whether a recurrence has an end date.
