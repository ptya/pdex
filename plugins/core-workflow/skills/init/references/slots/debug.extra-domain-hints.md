---
slot: debug.extraDomainHints
consumingSkill: debug
formatVersion: 1
summary: Project-specific hints for classifying a bug's root-cause domain.
---

## Contract

The extension file's content is a list of additive routing hints used when `debug` determines a
bug's root-cause domain. Hints may refine or extend domain recognition (including naming a
project-specific domain the generic list doesn't have). They may **not**:

- override the cross-domain rule (Step 1's "a visual bug caused by bad data is a backend bug")
- remove or disable any generic domain

If a hint contradicts the cross-domain rule, the base skill ignores it and notes that it did.

## Injection point

`debug` Step 1 (Triage), item 3 — determine the root-cause domain: the hints are weighed alongside
the built-in generic domains and the active stack packs, subject to the cross-domain rule.

## Template

```markdown
<!-- core-workflow-slot: debug.extraDomainHints | formatVersion: 1 -->

# Extra domain hints

- {pattern or signal in the report/code} → {domain}
- {…}
```

## Example

```markdown
<!-- core-workflow-slot: debug.extraDomainHints | formatVersion: 1 -->

# Extra domain hints

- Stale values right after a mutation, fixed by a reload → local cache/sync layer, not the component
- Errors mentioning a connection pool or timeouts only under load → infrastructure, not the query text
- Wrong text in exactly one locale → translation pipeline, not the component rendering it
```
