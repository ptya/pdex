# Finding format

One shape for every finding a reviewer returns, and for the report `review` hands the user. `## A
finding` is the shape; `## Nothing to report` is the other complete answer; `## Aggregating` is how
`review` Step 4 combs the reviewers' returns; `## Layout` is how the report is laid out for a human
reader.

## A finding

A finding names a defect and its consequence. Anything else — a checklist item that passes, a
preference, a note on what was done well — is not one and is not written.

- **Headline** — one plain sentence, the claim alone. No location, no rationale.
- **What** — the artifact and the line, as `src/routes/tiles.ts:58`, and the wrong thing it does there.
- **Why** — the concrete consequence: the input or state that goes wrong, and what it produces. A
  finding whose Why cannot be written concretely is dropped, never softened into a Suggestion.
- **Fix** — the exact change, always present. Short when it can be; when the change decides
  something the user owns — a behavior, an interface, a dependency — name the choice, don't make it.

Plain words; no term the code itself does not use. One sentence each for What, Why and Fix, two at
most; a blank line between the four parts. No sub-paragraphs, no "also", no trailer after the Fix —
a second defect is a second finding.

Severity picks the heading a finding sits under and changes nothing about its shape:

- **Critical** — blocks merge: wrong behavior, lost data, a security hole.
- **Warning** — must fix before merge. A comment-style finding is always one.
- **Suggestion** — a nit: a real cost worth telling a colleague, not worth blocking on. It carries a
  concrete Why like any other finding; a nit without a cost is not written.

## Nothing to report

A reviewer that read every file it was given and found no defect is finished. It returns its verdict
and one line saying what it read and against what:

```
**Verdict:** Approve — read 4 route handlers against auth, input validation and error handling;
nothing to report.
```

That line is the whole review. No checklist transcript, no positive notes, no finding invented to
fill the space. Zero findings is a complete review.

## Aggregating

`review` Step 4 groups every reviewer's findings by severity — Critical, then Warning, then
Suggestion — each entry tagged with the reviewer that returned it. It combs, it does not rewrite:

- A Critical or Warning goes through with its headline, What and Why as returned, cut to the shape
  above where a reviewer ran long: keep the sentence that carries the consequence, drop the rest. Its
  Fix stays verbatim at two lines or fewer, and is otherwise summarized in one line — still a proposal.
- A Suggestion is shown as its headline and a one-line Why, nothing more. The full entry stays in
  the reviewer's return and is expanded only when the user asks.
- A finding that arrives without a concrete Why is not reported; the report says in one line how
  many were dropped, if any.
- A reviewer with nothing to report appears as the one line it returned.
- The same defect from several reviewers is one finding carrying every tag, not one per reviewer.
- A finding `review` Step 3.5 tagged `[pre-existing]` keeps its severity and its place, and carries
  the tag after its reviewer tags. It sets no verdict: the defect was there before the change.

The report is the sections `## Layout` names and nothing else: no paragraph of what the reviewers
cleared, no "closed during the review", no "already fixed live", no process notes, no prose ranking
above the findings. Anything a reviewer confirmed was fine is already expressed by its absence from
the list. Caveats about the review itself go in **Notes** and nowhere else.

## Layout

The report is rendered markdown read in a terminal by someone deciding what to do next. Its first
line is the verdict; the relay banner `review` Step 4 wraps it in is for the relaying agent, never shown.

- A severity opens with its name between hash runs, on its own line:
  `########### Warnings ###########`. A severity with no findings is that line, then "none".
- Findings under a severity are numbered, the headline bold with the reviewer tags after it, and
  separated by a line of periods with a blank line on each side: `...........`
- What, Why and Fix each start a new paragraph — a blank line before each.
- **Nothing to report**, **Files no reviewer covered** and **Reviewers run** follow the three
  severities as their own headers, in that order.
- **Notes**, last and optional: at most five lines, only about the review itself — a snapshot the
  tree moved past, a reviewer that returned no verdict, the dropped count. Nothing about the code.

```
########### Warnings ###########

**1. The other spec has the same open question and doesn't get the check.** `[reviewer-e2e]`

**What**: `e2e/tileStreaming.spec.ts:58` makes the same `throttleNetwork` call that
`e2e/tileLoad.spec.ts` now guards with `watchNetwork`.

**Why**: when throttling silently no-ops, both specs pass against an unthrottled network and the
thresholds they assert on prove nothing.

**Fix**: wire `watchNetwork` into the second spec too, or record why the first spec's answer holds
for both.

...........

**2. …**

########### Suggestions ###########

- **Headline.** `[reviewer-e2e]` — one-line Why.
```
