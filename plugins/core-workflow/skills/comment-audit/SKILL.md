---
name: comment-audit
description: |-
  Judge every comment in the project against the config's comment mode and write the verdicts to a findings file, changing no comment; bring the text file's comments section to the mode.
  TRIGGER when: user says "audit the comments", "comment audit", or has switched the comment mode.
  DO NOT TRIGGER when: fixing a few comments (fix-comments) or reviewing a change (review).
---

# Comment Audit

Read each script's `--help` first. On a script failure, fix the cause and rerun; never do its work
by hand. `../` paths start at this skill's directory.

## Step 0: Load Project Config

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/resolve-config.sh" --project-root .
```

Read the file its `config:` line names. With `scope: none`, stop and tell the owner to run
`/core-workflow:init`. If its `comments:` line is `invalid`, name the fault it printed on stderr and
stop. That line's value is the current mode.

## Step 1: The Comments Section

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/init/scripts/workflow-block.sh" check --project-root .
```

Its `file:` line names the text file; without one,
`resolve-config.sh --project-root . --path text --scope <Step 0's scope>` prints it. Check only it:

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/comment-audit/scripts/comments-section.sh" --check "<text file>"
```

| It prints | Do |
| --------- | -- |
| the current mode | Nothing. |
| the other mode | Rerun with `--write <current mode> "<text file>"`. |
| `section: edited` | Compare its intent with Step 3's section. Same rules: leave it. Else ask the owner: yes, write with `--force`; no, report Step 3's whole section to add by hand; `refused: edited` after it, relay both lines it prints and do the same. |
| `section: absent` or `multiple` | Write nothing. |

Never read or write `packDeclines`.

## Step 2: List Comments

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/comment-audit/scripts/list-comments.sh" --project-root . --all
```

An empty list skips to Step 4. The `## Agents` section of the personal `CLAUDE.md` gives a comment
agent's batch size and the judgment tier. If it is absent, say so once and name
`/core-workflow:personal-setup`; use about 20 comments a batch and the session's model. No two
agents get rows of one file.

## Step 3: Judge Comments

Give each batch to one agent on the judgment tier, named on the spawn; never another tier. Its
brief is `references/audit-brief.md` pasted whole, then:

- the section the `comments:` line names in `../review/references/comment-style.md`, pasted whole;
- in agentic mode, the config's `comments.publicEntries` globs;
- the batch's rows.

## Step 4: Write the Findings

Ask the owner which folder takes the findings file; without an answer, use the project root. Name
it `COMMENT-AUDIT-<YYYY-MM-DD>.md` with today's date, and never overwrite a file: add `-2`, `-3`
and so on before `.md`. Write:

```markdown
# Comment audit

- Mode: {the current mode}
- Date: {YYYY-MM-DD}
- Rule section: {Step 3's section heading} in {the comment-style.md path you read}

## Comments

{each agent's rows, unchanged}

## Unverified claims

{each agent's claim lines, unchanged, or None.}
```

```
sh "${CLAUDE_PLUGIN_ROOT}/skills/comment-audit/scripts/count-findings.sh" --project-root . --findings "<findings file>"
```

| Exit | Do |
| ---- | -- |
| exit 1 | Fix each `fault:` line in the findings file, a missing verdict through a Step 3 agent, and rerun. |

## Step 5: Report

```
Section:    {text file}: {the --check line}, {what was written}
{the lines Step 4's script printed}
Findings:   {the findings file's path}
```

In agentic mode, if the project root holds an `eslint.config.*` file and git tracks no
`agentic-comments.mjs`, add: `/core-workflow:help` sets up the ESLint rule.

Then ask the owner what to do with the findings, and stop.
