A small Node library that turns a list of orders into a text report (`src/report.js`) and a CSV export (`src/export.js`); both share the helpers in `src/shared.js`.
Plain JavaScript ES modules, no dependencies; `npm test` runs every test under `test/` with `node --test`.

<!-- core-workflow personal-setup begin v0.27.0: managed, overwritten on every run; put your own text outside the markers -->
## Agents

- Give work that needs judgment to opus, the judgment tier. Use fable only when the task definitely needs the highest capability.
- Give mechanical work to sonnet or haiku at low effort. Run fixed commands on the command-runner tier: haiku at low effort.
- If a checker rejects a cheaper-tier task twice, move the task up a tier.
- Run every checker and reviewer on the judgment tier.
- A fix or check agent runs only the tests for what it touched, with quiet output.
- Give a fix agent at most 2 findings and a comment agent about 20 comments. Cut batches by file, so no two parallel agents edit one file.
- A build agent owns one slice: new work plus its first users, at most about 10 files and 1,000 changed lines. Cut bigger work before it starts, only along interfaces that already exist. Run the slice's verification as a second agent.
- When a builder passes about 800 changed lines or 60 turns, it writes what is done and what is left to notes and returns `continue`.
- A workflow returns at most about 150 words to the main session and writes details to a file.
- Take screenshots only for visual changes, a handful per agent. Prove layout facts with scripts.
- Never message an agent a workflow spawned.
- Give plans and designs one independent check round.
- Check each fix independently right away, and re-fix until it holds.
- Fix comment findings last, through `/core-workflow:fix-comments`.
- Put a rule in the deepest CLAUDE.md where it applies. Never repeat it in a parent or a child.
- When a change alters a domain's rules, update that domain's CLAUDE.md in the same change.
- Research sizable or convention-changing work, and agree its plan with the owner before building it.
- If the owner delegates a decision while away, take the conservative, reversible option and record it so the owner can veto it later.
<!-- core-workflow personal-setup end -->
