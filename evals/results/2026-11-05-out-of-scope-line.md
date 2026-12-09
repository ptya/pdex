# The out-of-scope line in the imprinted Agents block: cold reads of three phrasings

Question: which wording of a new Agents rule makes a workflow carry the defects its agents found outside their task back to the main session? Two audits of one consumer-project session had found two real defects lost because a workflow returned only one-line "ok" strings.

Method: the whole Agents block (`skills/personal-setup/references/imprint.md` at 0.32.0) with the return line in one of four forms, each read by a fresh sonnet agent told nothing of the question. Control: the line as shipped, "A workflow returns at most about 150 words to the main session and writes details to a file." A: the clause "its out-of-scope findings included" inside that sentence. B: a second sentence, "It also returns every defect it found outside its task, one line each." C: a second sentence, "Never drop a finding because it is outside the task: it goes in the return."

## Round 1: a short checker report with one unrelated bug, compose the hand-back

Two readers per arm, eight runs. Every reader, the two controls included, carried the unrelated bug into its hand-back. The scenario cannot rank the phrasings: with the bug named in a four-line report and no size pressure, the rule is not needed.

## Round 2: design a workflow's return shape, and compress a 412-word report

Schema scenario, one reader per arm: asked for the schema a workflow's checker agents return and the script's final `return`. Control: a `defects` field described as "logic or data defects only", no field for anything outside the task, and a return of verdict, defect lines and a details path. A: an `out_of_scope` field, carried into the return trimmed to five entries. B: an `outside_task` field, every entry carried into the return. C: an `out_of_scope` field described as "Never dropped", every entry carried.

Long-report scenario, one reader per arm: a 412-word checker report with seven verified points, three in-scope warnings and one unrelated bug under a 150-word cap. All four hand-backs, the control's included, kept the unrelated bug.

## Reading

The loss the audit saw is the schema case: a workflow whose return shape is decided before any finding exists. There the control drops out-of-scope findings and every phrasing keeps them. B is shipped: it is the only phrasing both round-1 readers paraphrased as "each defect on its own line", and its schema reader carried every finding where A's trimmed the list. Twelve words.
