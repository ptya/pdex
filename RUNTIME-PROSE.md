# Runtime prose standard

<!-- Read by the suite: https://github.com/ptya/pdex/blob/dev/plugins/pdex/hooks/scripts/tests/prose-ratchet.mts parses the Glossary table and the two lists below. Keep their shapes. -->

Applies to every file a run loads: `SKILL.md`, `references/`, `agents/`, `stacks/`, `slots/`.
Rationale goes to [CONTRIBUTING](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md). Check: **A** = [suite](https://github.com/ptya/pdex/blob/dev/plugins/pdex/hooks/scripts/tests/prose-ratchet.mts) assertion, **J** = `narration` at review time, **R** = review.
Every A-check is a per-file ratchet: the count recorded at adoption may fall, never rise.

1. **One instruction per sentence, imperative, active voice.** (STE) A: sentences over 30 words
   outside tables and code.
2. **Condition first, in EARS form**: "If <state>, <do>." "When <event>, <do>." "While <state>,
   <do>." A stop condition comes before the command it guards. R.
3. **A table for three or more conditions on one subject, and always for exit codes**
   (`Exit | Do`). A: `exit <n>` outside a table row.
4. **No reasons**, except one the agent must tell the user ("Tell the user: ...") or one it needs
   to choose between two paths. J: `narration` FIX rows. A: the banned-phrase list includes "this
   replaces", "before the check existed", "which is what".
5. **One term per concept, one concept per term.** The glossary below lists each term and the
   synonyms it replaces. A: a listed synonym. Example: *plan document*, *task spec*, *feature
   spec*, never a bare "the spec"; *owner* for the person who decides, never *user*.
6. **Normative words are never, only, must, may (permission).** No "should", no hedges or
   intensifiers (genuinely, actually, just, deliberately, entirely), no capitals for emphasis; bold
   only the word that changes the behavior. A: banned words.
7. **Each rule once.** A rule two files need lives in one place: a script's `--help`, a
   `references/` file, or a block the suite asserts identical. A: 12-word runs shared by two
   runtime files; an asserted block is raised by hand.
8. **Do not describe what a script computes.** "Run X. Act on each line:", then only the lines that
   need judgment; `--help` owns the semantics. A: every report key a skill names appears in a
   bundled script's `--help`.
9. **A file-wide convention once, at the top**: "`../` paths resolve from this file's directory";
   "Read a script's `--help` before you first run it." A: "relative to this skill file" at most
   once per file.

**Does not transfer.** STE's dictionary and one-part-of-speech rule: the model knows the words;
rule 5 covers what misleads it, synonyms and double senses. STE's 20-word limit: code spans
inflate counts. EARS's "shall": the imperative has the same force. RFC 2119 capitals: they
over-weight a rule.

## Glossary

| Term | Never |
| ---- | ----- |
| owner | the user |
| plan document, task spec, feature spec | the spec |

## Banned words

should, genuinely, actually, just, deliberately, entirely

## Banned phrases

this replaces, before the check existed, which is what
