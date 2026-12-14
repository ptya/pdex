---
name: sample
description: A runtime prompt with every shape the sentence reader has to skip.
---

# Sample Skill

## Step 0: Load Project Config

Confirm TYPESAFE_API_KEY is set. Every one of these was a real bug found by adversarial review.

- Never resolve a real design decision by assumption.
- Run `--help` first, never read the script's source into context. This isn't a style preference;
  it's the fix for a specific failure.

Prose reviewed as prose never converges.

```
node cli.ts something {path}
This line is inside a fence and is not a sentence.
```

| column | another |
| ------ | ------- |
| Sentence in a table row. | skipped |

    > A banner in an indented block. Also skipped.

Report the counts it printed and the count you corrected. Stop.

Stop when any of these holds:

- A phase boundary is reached.
- Remaining questions are blocked on the user.

The scope limit is hit (e.g. "one task only"), so the run ends.

<!-- A comment line that is skipped. -->
