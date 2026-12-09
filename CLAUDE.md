# CLAUDE.md

This repo is a Claude Code plugin marketplace (`.claude-plugin/marketplace.json`) containing one
plugin, `core-workflow` (`plugins/core-workflow/`) — the plan/review/debug/commit workflow,
generic hooks, and stack-specific rule packs, installed into other projects via `/core-workflow:init`.

## Read this before changing anything

**`CONTRIBUTING.md` is the source of truth for how to work in this repo — read it first.** It holds
the non-negotiable design invariants (config lives in one place, nothing hardcodes filenames, no
splicing untrusted values into `sh -c`, etc.) and a per-change-type checklist (hook / skill / stack
pack / publishing). Each invariant there names a defect class that comes back whenever it is
ignored; none is a style preference.

## How a change lands

Work on a branch from `dev`. Every change reaches `dev` through a pull request whose suite is
green, the maintainer's changes included; nothing is committed straight to `dev` or `main`, and
`main` is built from `dev`. Enable the git hooks once per clone (CONTRIBUTING.md's "Set up a
clone", step 3): without that, none of the commit checks named below runs.

## Test & validate every change

```
npm install   # once per clone, at the repo root: the suite needs the root dev dependencies
sh plugins/core-workflow/hooks/scripts/tests/run-all.sh   # hooks + skill invariants (auto-discovers *.test.sh)
jq empty .claude-plugin/marketplace.json plugins/core-workflow/.claude-plugin/plugin.json plugins/core-workflow/hooks/hooks.json
```

The suite covers the hook scripts and the mechanically-checkable skill/stack-pack contracts
(assertions in `skills-invariants.test.sh`). It does **not** cover
whether `init` and `update` agree about the files they both write — that's the state grid in
CONTRIBUTING.md's "Keeping `init` and `update` in agreement", and it's the one thing to check by hand
on any change to what `init` writes. The full pre-commit checklist is at the bottom of
`CONTRIBUTING.md`.

**What can be checked mechanically is checked mechanically; prose carries only judgment** (invariant
10 in CONTRIBUTING). A review finding that's mechanically decidable becomes an assertion, not just a
fix — otherwise the next round re-finds the same class.

## Reviewing a skill: the admissibility rule

Skills here are prose, and prose reviewed as prose never converges. **A finding against a skill counts
only if it names an artifact, a project state, and the wrong thing the skill does in that state** —
otherwise it's an assertion, a grid cell, a CONTRIBUTING note, or nothing. The routing table is in
CONTRIBUTING.md's "Reviewing this repo: what counts as a finding"; read it before reporting anything
about a `SKILL.md`.

**Use `/workspace-review` to review a change here** — a repo-local, dev-only skill (`.claude/skills/`,
outside the shipped plugin) that runs that rule as a procedure. `/core-workflow:review` is for
application code and has nothing to say about skills, packs, or hooks.

You don't have to remember to run it: with the git hooks enabled, `.githooks/commit-msg` refuses a
commit that stages a file under `plugins/core-workflow/skills/` (stack packs and references
included) whose content no review read, and a `Stop` hook asks for the
review before that, never twice for the same staged content. The skill's last step writes
`.claude/.workspace-review-stamp`, the hash of each skill file the review read; a hand `touch`
passes nothing. A commit that skips the review on purpose says why in a `review: not run <reason>`
message line. See CONTRIBUTING's "The dev-only check that asks for a review."

Related, and the reason that rule exists: **a `SKILL.md` is a runtime prompt, so rationale belongs in
`CONTRIBUTING.md`, not in the skill.** New runtime prose follows `RUNTIME-PROSE.md`, a
controlled language whose checkable rules the suite holds as a per-file ratchet
(`prose-ratchet.test.sh`). The suite caps each skill's word count. When a cap trips, move prose out — don't delete it, and don't raise the cap unless the skill genuinely gained instructions.

This repository keeps its own `.claude/workflow.config.json` by hand, so a new hook needs its switch
decided there; see CONTRIBUTING's "This repository's own workflow config."

**Run it before you believe it.** A claim about what a skill *does* — a gap found by reading, a
rule a model "needs", a rule a model "doesn't need" — is a hypothesis until a run shows it. Ask
`evals/run.sh` (fixture, arms, n runs, an oracle that proved it can fail) before adding or cutting an
instruction on such a claim. The method and its rules are CONTRIBUTING.md's "Run it before you
believe it".

## Two things that surprise people

- **Editing this repo updates only the projects whose marketplace entry is a `directory` source
  at this path** — those read the working tree; a `git` or `github` source is served from
  `~/.claude/plugins/cache` until refreshed. See CONTRIBUTING.md's "What CONSUMERS need to do."
- **`plugins/core-workflow/` ships to consumers; the repo root does not.** `CLAUDE.md`,
  `CONTRIBUTING.md`, and `README.md` are dev docs — changing them needs no changelog line. A change
  inside the plugin adds one under `CHANGELOG.md`'s `## Unreleased` and never changes `version`;
  the release sets it (see CONTRIBUTING.md's "Publishing a change").
