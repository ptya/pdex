<!-- core-workflow personal-setup begin v0.52.0: managed, overwritten on every run; put your own text outside the markers -->
## Agents

- Give work that needs judgment to opus, the judgment tier. Use fable only when the task definitely needs the highest capability.
- Give mechanical work to sonnet or haiku at low effort. Run fixed commands on the command-runner tier: haiku at low effort.
- If a checker rejects a cheaper-tier task twice, move the task up a tier.
- Run every checker and reviewer on the judgment tier.
- A fix or check agent runs only the tests for what it touched, with quiet output.
- Give a fix agent at most 2 findings and a comment agent about 20 comments. Cut batches by file, so no two parallel agents edit one file.
- A build agent owns one slice: new work plus its first users, at most about 10 files and 1,000 changed lines. Cut bigger work before it starts, only along interfaces that already exist.
- Give a build slice an independent checker only when it changes state, persistence, sync or restore logic or a hot path. The same when it touches files no review specialist covers: `.gitignore`, skills, scripts, config. Otherwise the builder plus the final review suffice.
- Give plans, designs and checked slices one check round. Re-check only after that round found a logic or data defect, and then judge only the fix's diff.
- Check a logic fix independently right away, and re-fix until it holds. No checker on a comment-only, doc-only or mock fix, or on a review-warning fix that comes with a test proof.
- Run the check and the review of one change together, in one message, and fix once after both return.
- A later round judges only the fix's diff. Stop reviewing when a round returns nothing above low severity.
- Run the whole suite and the evals once, on the final tree.
- Run an adversarial challenge only on research that removes tests, coverage or rules. Merge duplicate items first, then one challenger per cluster.
- When a builder passes about 800 changed lines or 60 turns, it writes what is done and what is left to notes and returns `continue`.
- An agent or workflow returns at most about 150 words to the main session and writes details to a file. It also returns every defect it found outside its task, one line each. Read only the part of a details file that you act on.
- Take screenshots only for visual changes, a handful per agent. Prove layout facts with scripts.
- Never message an agent a workflow spawned.
- Fix comment findings last, through `/core-workflow:fix-comments`.
- Put a rule in the deepest CLAUDE.md where it applies. Never repeat it in a parent or a child.
- When a change alters a domain's rules, update that domain's CLAUDE.md in the same change.
- Research sizable or convention-changing work, and agree its plan with the owner before building it.
- If the owner delegates a decision while away, take the conservative, reversible option and record it so the owner can veto it later.
<!-- core-workflow personal-setup end -->
