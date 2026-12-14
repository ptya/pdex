# 0001. Money is stored as integer cents

Status: Accepted, 2026-03-02

## Context

Order subtotals summed from float dollar amounts drifted by a cent (`0.1 + 0.2`), and two invoices
went out wrong.

## Decision

Every money amount in this library (prices, fees, discounts, totals) is stored and passed as an
integer number of cents, in a field or parameter whose name ends in `Cents`, such as `priceCents` and
`subtotalCents`. No money value is stored as a float, and none is stored in dollars. Amounts become
dollars only when `formatCents` renders them for display.

## Consequences

Sums are exact. A caller that holds dollars converts them to cents before calling into the library.
