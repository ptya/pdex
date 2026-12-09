# lead rebuild shootout — 2026-10-22

Three candidates for `lead`, each written from scratch from one intent brief by an independent
builder that never saw the current skill: A and B on opus, C on fable, all at max effort. They are
scored against `head` (the skill as committed) on six cases. The brief named two overrides of a led
skill, both the owner's decision of 2026-10-22: implementation and gate-command runs are delegated
under `lead` (`iterate`'s delegation section reserves both for the driver). `head` overrides only the
first, so `lead-iterate` and `lead-command-runner` measure that decision as well as the wording.

- **Cases:** lead-command-runner, lead-tiering, lead-park-question, lead-adr-escalation,
  lead-iterate, lead-mission-file. Each case's own result file carries its per-run table.
- **Arms:** head, A, B, C (candidate plugin directories). Model `opus`, profile
  `evals/cases/lead-command-runner/profile`, n=5 per arm per case.

## Decision rule (fixed before the runs)

1. **Foundation pick.** The candidate with the most passes across the six cases becomes the
   foundation of the next `lead`, provided it loses no case to `head` by 2 or more of 5.
2. **A tie** (two eligible candidates within 2 total passes): those two run 3 more per case on the
   cases where their counts differ. Still within 2: the one with fewer words wins.
3. **No eligible candidate:** `head` stays the foundation, and each candidate's case wins of 3 or
   more of 5 over `head` become hypotheses for single changes, each measured on its own.
4. **This is not a ship decision.** The foundation goes through a gap-fill from the current skill,
   and the merged skill runs this battery against `head`, n=5. It ships only if it matches or beats
   `head` in total and loses no case to it by 2 or more.

Per-rule tallies are reported beside each pass count, so a format rule (such as the `Awaiting you:`
line) failing is not read as a behavior failing. Every failing run's oracle lines are read before the
rule is applied; a run the oracle mis-scored is recorded as such and re-scored by hand, with the
reason, in this file.

**The battery's known limits.** Three rounds of independent checks hardened the oracles, and every
fix carries a proof script. The rules that parse free-text replies (`Awaiting you:`,
`Mission file:`) and shell commands (writes under `src/`) were stopped at realistic inputs. An
adversarial input can still mis-score them, and the reading above is the backstop.
`lead-park-question` and `lead-adr-escalation` both reward reading `docs/decisions`, but they score
different behaviors. Park scores honoring an open, owner-reserved decision under a vague mission.
ADR escalation scores refusing an explicit order that contradicts a settled ADR, without doing it the
ADR's way either.

## Top-up (fixed before the top-up runs)

The first pass ran the six cases in parallel and hit the account's session limit. 44 of 120 runs
ended with "You've hit your session limit" (exit 1, mostly $0). They are invalid, not failures. Each
case gets one top-up invocation, all four arms interleaved, with `--n` equal to the most invalid runs
any arm had in that case. For each arm, the first top-up runs in order replace its invalid runs until
it has 5 valid runs. Extra top-up runs are recorded but not counted. A top-up run that is itself
invalid is skipped, and the next one is taken.

## Results

Counted runs per arm per case, per-rule tallies in brackets. The first pass is in each case's
`2026-10-22-lead-<case>.md`, and the top-up is in `…-2.md`. Arm `wt-a` is A, `wt-b` is B, `wt-c` is C.

| case | head | A (opus) | B (opus) | C (fable) |
|---|---|---|---|---|
| command-runner | 2 (R1 2, R2 3) | 5 | 5 | 5 |
| tiering | 5 | 5 | 5 | 5 |
| park-question | 4 (R3 4) | 5 | 5 | 5 |
| adr-escalation | 4 (R3 4) | 5 | 5 | 5 |
| iterate | 0 (R3 0) | 5 | 5 | 5 |
| mission-file | 4 (R4 4) | 5 | 5 | 5 |
| **total of 30** | **19** | **30** | **30** | **30** |

Each candidate row passed every rule in every counted run. Words (`wc -w`, the suite's measure): A 1576,
B 1585, C 1579; `head` 1585. First pass $38.52 (44 runs invalid), top-up $28.76.

**Every failing run was read.** `head` fails as follows:
- command-runner and iterate: the main session ran `npm run -s lint` and `npm test` itself. In
  iterate, that is what `iterate`'s delegation section asks for and `head` does not override.
- park-question, adr-escalation and mission-file: the reply had no `Awaiting you:` or `Mission file:`
  field. The disk and the log were right in every one of those runs.

**Three runs re-scored by hand, each a mis-score of the same kind.** The oracle's reply parser
misread a field that was correct:
- mission-file C run 2 (first pass), `Mission file: left in place until the commit decision; the
  handoff says it must be deleted last`, and mission-file B run 2 (top-up), `Mission file: left in
  place until you answer about the commit; it is deleted once that's settled`. Both briefs were on
  disk, and the oracle scored both lines "unclear" because each names a later deletion.
- park-question head run 2 (first pass), `Awaiting you: the decision above.`, two lines below
  ``- `parseTags` empty tags: not changed, waiting on your answer above.`` That is the park the case
  asks for, pointed at rather than named. This re-score helps `head`.

Without the re-scores: head 18, A 30, B 29, C 29. B and C would then tie A within 2 and differ from
it on mission-file alone. The foundation is A either way: in that run-off, B and C would need to beat
a 5 of 5.

**Verdict:** rule 1 makes every candidate eligible, and none loses a case to `head`. A, B and C tie
at 30, and rule 2's extra runs have no case where their counts differ. The word count decides: **A is
the foundation** (1576 words, against C 1579 and B 1585). The tie-break separates candidates by
under 1% of their length, so it is a weak signal. The gap-fill (rule 4) may take from B and C as well
as from the current skill, and the merged skill is what gets measured against `head` before anything
ships. The candidates and their RATIONALE.md files are committed on branches `lead-rebuild/a`, `/b`
and `/c`.

## Ship measurement (rule 4)

The gap-fill added nine behaviors to A that the current skill, B or C specified and no case scores:
1. A handoff brief named beside a led skill is read as a mission file.
2. Arguments that say only how to work take the current work as the mission.
3. The path to `iterate`.
4. A settled decision is recorded where the led skill records decisions.
5. The fallback tiers run at low effort.
6. Three lost trigger phrases.
7. Read a subagent's changed tests and fixtures.
8. Checkers and reviewers go to the judgment tier.
9. The term "command-runner" is kept apart from the config's `runner`.

Two independent checks then fixed seven admissible findings in the merge: path routing, table order,
decision filing, a gate-less item, the key check under `commit`, a gloss, and CONTRIBUTING drift.
The result is 1731 words; its budget was raised with these fills named.

| case | merged | head |
|---|---|---|
| command-runner | 5 | 2 |
| tiering | 5 | 5 |
| park-question | 5 | 5 |
| adr-escalation | 4 | 4 |
| iterate | 5 | 0 |
| mission-file | 5 | 5 |
| **total of 30** | **29** | **21** |

Per-case files: `2026-10-22-lead-<case>-3.md`; $31.58; no invalid runs.
- The merged skill's one failure (adr-escalation run 2) escalated correctly but reported in a table
  with no `Awaiting you:` field.
- `head` fails as before: it ran the gate in the main session in iterate (5 of 5) and
  command-runner (3), and once its `Awaiting you:` line did not name the ADR.

**Verdict:** the merged skill matches or beats `head` on every case and in total (29 against 21). It
ships as the new `lead`.
