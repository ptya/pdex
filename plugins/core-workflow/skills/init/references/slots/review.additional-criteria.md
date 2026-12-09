---
slot: review.additionalCriteria
consumingSkill: review
formatVersion: 1
summary: Extra project-specific review criteria (e.g. recurring bugs / known issues) passed to every reviewer.
---

## Contract

The extension file's content is a list of additional checks reviewers must apply on top of their
built-in procedure. It may **add** criteria only. It may **not**:

- change how verdicts are aggregated in `review` Step 4
- mark any reviewer or built-in check optional
- downgrade or soften a "Request Changes"

If the content implies relaxing a verdict (e.g. "treat these warnings as advisory"), the base
skill ignores that instruction and notes in its output that it did so.

Every reviewer receives this whole file — nothing routes part of it to one domain. A criterion that
concerns only one area has to say so in its own text ("In Svelte components, …"), so the reviewers
it doesn't concern can pass over it. Grouping criteria under a heading does not address them.

## Injection point

`review` Step 3 (launch parallel reviewer sub-agents): the file's content is appended to **every**
reviewer's prompt under the heading
*"Additional project-specific criteria (additive — do not relax your verdict):"*.

## Template

```markdown
<!-- core-workflow-slot: review.additionalCriteria | formatVersion: 1 -->

# Additional review criteria

- {one check per line — concrete enough for a reviewer to verify against a diff, and naming its
  own area if it applies to only one}
- {…}
```

## Example

```markdown
<!-- core-workflow-slot: review.additionalCriteria | formatVersion: 1 -->

# Additional review criteria

- Every list endpoint must paginate — flag any unbounded query result feeding a UI list.
- Timestamps crossing the API boundary must be UTC ISO-8601 strings — flag locale-formatted
  dates in payloads.
- In forms, destructive actions need a confirmation step — flag a delete wired directly to a
  click handler.
```
