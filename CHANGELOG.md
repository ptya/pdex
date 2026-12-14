# Changelog

Notes on versions of the `pdex` plugin, newest first. A version with no entry here is
described by its commit message.

## Unreleased

- `init`'s config reference names what a validator sends to a classifier service, says it
  sends nothing without that classifier's key, and says an unset `classifier` takes the one
  `PDEX_CLASSIFIER` names before `decider`. `init`'s final report says the validators send to the
  classifier only while its key is set.
- `finalize-plan` says a project has no configured task location only when it has neither a plans
  folder nor a tracker.
- `update`, when the installed plugin is older than the project, and `init`, when a stack
  template in the plugin is damaged, point the owner at `/plugin`'s Installed tab and
  `/reload-plugins` to update the plugin, in place of `/plugin marketplace update`, which can
  leave the installed plugin at its version.
- `finalize-plan` reports an exit 2 from the citations validator, a plan document that cites no
  `file:line`, as nothing to check and goes on, in place of fixing and re-running.
- `update`'s summary gains a `Notes:` line: every Step 3 line that is not drift, each
  `unverified` check with its lines, so the final report carries what the run found.
- `render-pack.sh --format` with an `--out` outside the project leaves no empty `.claude/rules/`
  or `.claude/` folder behind in the project, so `update`'s scratch renders no longer create one.
- A validator's classifier reply of HTTP 501 or 505 is not retried: it hands over at once under
  `CLASSIFIER ERROR:`. 500, 502, 503 and 504 are retried as before.
- Under dash, a hook finds `node`, `jq` or the runner through an empty `PATH` entry (the
  working directory), and `hook-switches.sh check` prints only its own line for a broken config
  when `SIGPIPE` is ignored.
- With `SIGPIPE` ignored, as on a GitHub runner, `install-rule.sh` no longer prints a `sed`
  broken-pipe line when it compares a copy that differs from the rule.
- `review` stops with "no reviewer" only when Step 2 picked none, its `reviewer-api` and
  whole-diff rules included, so a changed server route in a project with an empty `stacks` still
  gets `reviewer-api`. `handoff` names a config that does not parse and jq's parse error to the
  owner, reads every field as `null`, and takes the session's findings as the whole list.
- `review --worktree <dir>` runs the config and rule-file lookups from `<dir>` and gives reviewers
  absolute rule-file paths, so a worktree whose branch changes the config or a rule file is
  reviewed by its own; in a linked worktree `lead` and
  `debug` find the verification kit under the main checkout when the worktree has none.
- `update` asks a skipped pack value once per plugin version: `init` and `update` record the skip
  in `packDeclines`, and until the version changes `update` shows `not rendered — values missing:
  <names>` and asks nothing, so "already current" is reachable; naming the stack asks again. A pack
  whose paths bind nothing is drift only when a saved value feeds them. `update` reports an invalid
  `classifier` with the valid values (a new `classifier:` line from `validate-config.sh`, `unchecked` when the plugin's adapters folder is missing), renders
  its scratch packs outside the project, and handles its second render's exits by Step 2's table,
  which now also covers exits 1, 2 and 6 (a Step 3 line, never drift). Re-opening declined hunks
  keeps the skip records.

- `init` accepts a skip for any placeholder, `paths:` included, and leaves that stack's rule file
  unwritten, reporting `not rendered — values missing: <names>`; `update` asks every value of a
  stack with no saved values, reports a partly-bound pack as an information line instead of drift,
  and reads the plan folder through the lookup's `plans:` line.
- `init` shares a marketplace's `http(s)` address without its `user:password@` part and says
  so; the citation and finding validators report a cited file reached through a link out of the
  project, or an env file, as unreadable and send none of it; the writers of the settings file,
  the `## Workflow` block and the `.gitignore` block refuse anything planted at their temp file's
  name, and the pack renderer refuses a link at `--out`.
- Packs and reviewers agree on who reviews what: `reviewer-database` reviews Django migrations
  (the django pack no longer puts them out of review scope); `reviewer-auth` accepts
  `sameSite: 'none'` with `Secure` when the project's auth rule file records that exception;
  the e2e pack and `reviewer-e2e` put a skipped scenario's bug reference in the skip call's
  reason, not in a comment; `reviewer-design` reviews inline style props and CSS-in-JS in a
  component file without a style block. `/pdex:personal-setup` writes through a linked personal
  `CLAUDE.md`, a chain of links included: the file at the end takes the block and every link
  stays a link.
- The plugin is renamed `pdex`, and its marketplace `pdex` (github.com/ptya/pdex). Every name
  follows: commands are `/pdex:<skill>`, the plugin key is `pdex@pdex`, environment variables
  start with `PDEX_`, the plan store is `~/.claude-pdex/`, the validator cache `~/.cache/pdex/`,
  and the managed markers and the comment rule carry `pdex`. No old name still works: install
  with `/plugin marketplace add ptya/pdex` and `/plugin install pdex@pdex`, then run
  `/pdex:init`.
- The plugin README says the marketplace tracks `main`, built from `dev` at each release.
- The marketplace has a description, and the plugin manifest and its marketplace entry give
  `https://github.com/ptya/pdex` as `homepage` and `repository`. The READMEs link files that only
  the `dev` branch holds there in full.
- Every skill that runs a validator handles exit 7 (calibration controls missed, verdicts
  withheld) as `finalize-plan` Step 2 does: it never runs that validator again in the pass,
  changes nothing the withheld verdicts would have judged, reports the check as not done or
  `unverified`, and names `--no-cache` as the owner's way to ask again. Before, `review`, `plan`,
  `lead` and the `finalize-plan` specs and ownership checks fell under "fix and re-run" and could
  re-run it again and again.
- The same skills handle a validator's exit 6 (a bad pack, or a classifier answer of the wrong
  shape) the same way, except that in place of `--no-cache` they give the owner the run's message
  as a plugin or classifier defect to report; `lead`'s task ledger and `update` Step 2, which run
  validators only `--soft`, now have that rule too. Before, every caller but `finalize-plan`'s
  citation check fell under "fix and re-run" for it.
- `commit` reads `hooks.check-before-commit`: with the gate hook switched off it runs a requested
  check itself and never reports a gate run. `handoff` reads no task list when the task counter
  finds no config, and when the plan store is not on this machine it says so, names
  `/pdex:update` as the way to create it, and asks once where new task entries go. Any other counter
  failure is shown with its message, and the session's findings are the whole list.
- Hooks: the package-manager guard blocks a forbidden name only as a command, so `which npm`
  and `grep -rn npm src` run while `sudo npm i` and `cd x && npm i` stay blocked; the commit gate
  runs `commands.check` from the project root, and blocks when it cannot enter it; the
  test-output guard blocks a verification run followed by a command on a later line, as it does
  after `;`. The plugin README says `block` needs a check that finishes within the hook time limit.
- A validator whose classifier rejects its key, or whose request still fails after its retries,
  hands its questions over and exits 9, `--soft` or not, as a run with no key does; above the
  `HANDED OVER:` line it prints `KEY REJECTED: …` or `CLASSIFIER UNREACHABLE: …`. Each run tries
  the key again. A config `classifier` naming no adapter now exits 8 ("the project config stops
  this check") instead of 64; a `PDEX_CLASSIFIER` naming no adapter keeps 64. Every skill that
  runs a validator now follows one table, `skills/review/references/validator-exits.md`, for exits
  6, 7, 8 and 9: on exit 8 it reports the check not done and tells the owner to fix the config's
  `classifier`, and never re-runs the check or changes that value; after a hand-over it quotes a
  `KEY REJECTED:` or `CLASSIFIER UNREACHABLE:` line, as printed, after its report. `review`'s ban on extra agents
  now names its only exception, each subagent that answers a handed-over check;
  before, the ban and the hand-over contradicted each other.
- A validator keeps each answer its classifier returned before the run failed, on exit 9 or on
  exit 6 for a malformed answer, and hands over only the items still unanswered, so the next run
  does not ask them again. A failure that is
  neither a rejected key nor a classifier that gave no answer after its retries hands over under
  its own line, `CLASSIFIER ERROR: …`: an error the classifier throws, an HTTP 4xx other than 401,
  408 and 429, or a 200 whose body is not JSON, each labelled `CLASSIFIER UNREACHABLE:` before;
  `review/references/validator-exits.md` quotes it on exit 9 like the other two. The plugin README says a `conflicts` run prints its header line above a failure line.

## 0.58.2

A validator runs when the path to its CLI goes through a symlink, such as macOS's `/tmp` or a
linked `~/.claude`; before, such a run printed nothing and exited 0, as if it had passed.

## 0.58.1

The validators need no package: Jev's adapter calls TypeSafe's API with Node's built-in `fetch`,
through the request code Decider's adapter uses, and the committed TypeSafe SDK is gone. A call to
either classifier waits at most 20 s and is retried after a timeout, a rate limit, a server error or
a lost connection; a rejected key is named as before. Jev's answers and saved answers do not change.

## 0.58.0

The validators ask Perplexity's Decider (`pplx-decider-v1.3`) by default, with `PERPLEXITY_API_KEY`
in the environment; TypeSafe's Jev stays selectable as `classifier: "typesafe"`, with
`TYPESAFE_API_KEY`. A config whose `classifier` is absent or `null`, with `PDEX_CLASSIFIER`
unset, now means `decider`: such a project sends the text it checks to Perplexity, and without
Perplexity's key its validators hand their questions to an agent, as they do without a key today. A
project that wants Jev sets `typesafe`. `init` offers Decider as the default, Jev, or no classifier,
and `update` asks a config that lacks the field the same. Saved answers are keyed on the model
asked, so Decider's never mix with Jev's and Jev's stay valid. The packs and their floors do not
change.

## 0.57.4

Two refusal messages say what to do next; when each hook refuses does not change. The lead gate's
refusal also gives the command that ends lead mode, for a session whose lead run was interrupted.
The commit gate in block mode, met with a `runner` whose first word is no program (`NODE_ENV=test`,
`cd app &&`), says that `runner` is a program and its arguments, no shell syntax, and that a
variable goes through `env`. The plugin `README.md` names the text file of each scope at its first
use, gives the real path of the finalize stamp script, says who runs the rule installer's command,
and points to the repository for the root `README.md`, [`CONTRIBUTING.md`](https://github.com/ptya/pdex/blob/dev/CONTRIBUTING.md) and a calibration report.

## 0.57.3

The comment reminder hook sees a block comment that closes mid-line with code after it: a note
between two statements, a note before a `why:` reason, a JSX comment that shares its line with
markup. Such a comment is quoted alone, without the code after it; a block comment that starts its
line is quoted with the line, as before. In agentic mode such a comment fits
only as a listed directive that names its rules, as the ESLint rule judges it. A second comment
after a directive on one line is judged too, by the hook and by the rule alike; the rule's own
version is 0.57.3, so a project that installed the rule refreshes it. In default mode a new comment
that ends a CRLF line is named as on an LF line.

## 0.57.2

One test of the status band, no change to the band: since Claude Code 2.1.325 the host draws each
plugin's row above the prompt, one under the other, so the test reads the plugin's own row and not
what else the host shows beside it. The suite passes whole again.

## 0.57.1

Tests and eval tooling only; no skill, reference, hook or script of the plugin changes. Inside the
plugin, test files: the lint rule's version test compares with the newest committed copy that
differs, and the rule runs through the `eslint` command line of both installed majors; the
workflow-block test holds a block against a config changed after the render and every sentence
ever removed from the template against the retired list; a new test proves the two directive
claims of the audit fixture; eight reference word caps equal the files' counts. Dev-only: the eval
runner hands an oracle the last reply only and the run's model, measures a run's seconds itself,
writes a record's transcript line ready to commit and notes arms set on the command line; eleven
oracles leave refused skill calls out, six decide more strictly and several gain lines that only
report; the review status band judges by content as the commit check does.

## 0.57.0

`comment-audit` judges every comment and writes the verdicts to a findings file; it changes no
comment.

- Judgment-tier agents judge every comment `list-comments.sh --all` lists, in batches cut by file,
  with `references/audit-brief.md` pasted whole, and change no file. The brief's judging rules
  stand: truth first, a fact the code does not show never deleted, a claim the
  project cannot test kept as `unverified`. Each agent returns one row per comment,
  ``- `<path>:<line>` <kind>, <outcome>, <cause>``, with the outcome `delete`, `rewrite` or `keep`
  and the cause `false`, `restates`, `history`, `fact` or `unverified`; a `rewrite` row carries
  the exact new comment in a fenced block under it, and each `unverified` row a claim line.
- Step 4 writes the rows to `COMMENT-AUDIT-<YYYY-MM-DD>.md` in the folder the owner names, the
  project root without an answer; it never overwrites a file and adds `-2`, `-3` before `.md`. The
  file holds the mode, the date, the rule section read, `## Comments` and `## Unverified claims`.
- The new `skills/comment-audit/scripts/count-findings.sh --project-root <dir> --findings <file>`
  runs `list-comments.sh --all` itself, checks the file against that list and writes nothing in the
  project. It prints `outcomes:`, `causes:` and one `unverified:` line per claim (exit 0), or one
  `fault:` line per fault and no count (exit 1: a row missing, doubled or naming no listed comment;
  a kind, outcome or cause that does not fit; a `rewrite` without text; a claim without its row; a
  line that is no row). Exit 2 is a usage fault, 3 a findings file missing or unreadable, 4 no
  single `## Comments` heading outside fences or a list line with no tab, 5 a missing tool or a
  failed `list-comments.sh`. On exit 1 the session fixes each fault, a missing verdict through a
  Step 3 agent, and runs the script again.
- The report gives the section's line, the script's lines and the findings file's path, then asks
  the owner what to do with the findings and stops. The audit applies no verdict, runs no
  `comments` validator and no closing list without `--all`, and its report has no `Comments:`,
  `Validator:` or `Left:` line. Step 1, the comments section of the text file, is unchanged.
- Why: an audit that changes no code cannot damage it; the counts are a script's, since a
  session's own tally miscounts; a large project needs no single run that judges and edits
  everything, since the owner applies the findings in parts, by the means the owner chooses. The
  `comments` validator reads the change that applies them, in `review` Step 3.5.
- Known limits: the script does not check that a cause fits its outcome or read the lines above
  `## Comments`; a claim whose path holds a backtick followed by a blank, and a rewrite text holding
  a bare fence line equal to its own fence, are misread; a project's format hook may reformat the
  findings file the session writes; a rewrite text is checked for form by nothing until it is
  applied; a headless run writes the file to the project root.

Measured on the rebuilt case `comment-audit-baseline` (no project file changed, a findings file the script accepts, every planted false statement marked for deletion or correction and every planted fact kept, the judging agents on the session's tier with the brief whole, a reply that ends on a question): 5 of 6 over two sets of 3 runs, transcripts read; the one failing run handed its agents the brief by path. A run costs about 70 cents. `comment-audit-section-refused` passes 1 of 3: Step 1 is unchanged, and the reply still gives a path in place of the section's text in two runs.

## 0.56.4

Two script changes, each with a test; no skill text changes.

- `workflow-block.sh`, `comments-section.sh` and `count-tasks.sh` read a line whose opening run of
  three or more backticks has another backtick after it, such as an inline code span, as text: it
  opens no fence.
- `install-rule.sh`: `--check` lists only tracked files named `agentic-comments.mjs`; the search
  0.56.3 added for a copy under another name is removed, so such a copy is not found.

## 0.56.3

Faults of scripts and hooks, each with a test; no skill text changes.

- `lead-gate`: the lead-mode switch works when the same command also runs `lead-mode.sh --help`,
  joined by `&&`, `;`, `&` or a newline; never after `||` or `|`. The `--help` of `lead-mode.sh`
  says that in a project without a config the hook keeps no mode, whatever the script prints.
- `block-bulk-read` lets a Bash read of a missing personal text file run: it refuses one unless
  its path is certain and no file is there. A path is never certain in a command that holds `cd`,
  `pushd`, `popd` or `eval` as a command word anywhere, when it holds `$`, `*`, `?`, `[` or `{`,
  or when it starts with a `~` form other than `~/`. A refused read names the text file it read;
  a refused read of the project text file prints the same two lines as before.
- `lint-format-file` reads a config that is no object, a `commands` that is no object and an
  extension list that is no array as absent, and prints no jq error on an edit; the string entries
  of an extension list that also holds other values count.
- The comment reminder: a leading comment's anchor ends at a code line that carries a comment; that
  line is shown when it is the first line under the comment, and left out otherwise. A project root
  given through a symbolic link is matched by its physical path too, so the file's path is printed
  relative to the project and `publicEntries` matches there.
- `workflow-block.sh`: a text file with a fence never closed and no marker or `## Workflow` heading
  outside it is `state: broken` at the fence's first line, and `apply` refuses it (exit 5). `check`
  of a missing text file adds one stderr line saying so; `comments-section.sh` does the same for a
  missing file. A retired wording whose wildcard stands between backticks matches only a list of
  names in backticks joined by a comma (a blank on either side and an `and` after it allowed) or by
  ` and `.
- `resolve-config.sh`: without `--scope`, in a linked worktree that reads the main checkout's
  personal config, `--path` names a file the worktree lacks by its absolute path in the main
  checkout. A missing or unreadable file of the script itself exits 2 with one line naming it; a
  config jq cannot parse is reported as such.
- `count-tasks.sh`: a config that holds no JSON value or several exits 2 with `config_parses: no`.
- `install-rule.sh`: `--check` finds a copy stored under another name by the rule's meta line: in
  a `.js`, `.mjs`, `.cjs`, `.ts`, `.mts` or `.cts` file, the name and `version: VERSION` as keys
  of one object, beside any keys and nested objects, in either order, in any quotes and white
  space, whatever its line 1 holds. It lists no lint config that only names the rule and no
  document that quotes the meta line. Exit 4 prints one stderr line that passes on the config
  lookup's reasons.
- `settings-surgery.sh`: a settings file in a folder that cannot be written is refused with one
  line naming the settings file.
- `agent-time.sh` reads quotes, the command string of `sh -c` and `bash -c`, here-documents,
  comments and an arithmetic `$(( ))` or `(( ))` as the shell does when it counts test runs and
  file-changing commands: a `<<` inside an arithmetic opens no here-document. A Bash call with a
  large here-document is read line by line, many times faster. A missing `jq` exits 4; `--help`
  names `--`.
- The validator's `--help` says a hand-over removes an answers file already at its path, and that
  one it cannot remove stops the run with exit 3.

## 0.56.2

A fault of one skill, and new eval checks.

- `comment-audit` Step 1: on a forced write of the comments section that the script refuses, the
  session relays both lines the script prints and reports Step 3's whole section to add by hand, as
  for an owner's no.
- The eval cases of `update`, `comment-audit` and `plan` gained checks: a dropped sentence written
  back fails `update-workflow-block`; `comment-audit-baseline` fails a main-session edit after the
  validator and an editing agent spawned then with a cut-down brief; `plan-no-classifier` wants the
  Evaluation criteria section kept and no ownership input under a fixed name directly in a shared
  temp folder. A new case, `comment-audit-section-refused`, measures the refused forced write.

## 0.56.1

Faults of scripts and hooks, each with a test; no skill text changes.

- `settings-surgery.sh`: `enable`, `prune-hooks` and `allow-store` share one write step. A settings
  file that is a symbolic link stays a link and its target is written; the file keeps its mode; a
  directory is refused; an empty file or one of several JSON values gets a message in words;
  `allow-store` no longer removes the folder an exported `TMP` names and refuses a store root with
  a C1 control character.
- `workflow-block.sh`: a fence opened inside the block and never closed no longer hides the end
  marker; `dropped:` prints each fence line by itself; a file whose line endings are all CRLF gets
  the block in CRLF. The retired line for the skill list matches only a sentence that holds the list in backticks.
- `comments-section.sh`: a write is refused when a fenced block opened in the section and the file
  ends inside a fenced block, or when a fence line with an info string stands before the block's
  closing line; a file that cannot be written is refused before any temp file is made (exit 5).
- The comment scan (`comment-forms.awk` and the ESLint rule, whose `VERSION` is 0.56.1): excluded
  folders are tested on the path relative to the project; a shebang line is no comment in default
  mode; a quoted comment carries no carriage return; a run of three or more stars in a
  `publicEntries` glob reads as two.
- `install-rule.sh --check` also finds a copy stored under another file name.
- `count-tasks.sh`: a folder name holding a colon, digits and a space no longer cuts the plan
  document's path; a tracker pattern the lookup calls invalid prints `tracker: invalid` (exit 6).
- `validate-config.sh`: a file that holds no JSON value or several does not parse (exit 2).
  `resolve-config.sh`: the stderr line for an invalid `docs.tracker` or `comments` says `invalid`.
- `hook-switches.sh` finds the hooks folder through a symbolic link, and a name with a line break
  prints on one line.
- Hooks: `screenshot-cap` reads an empty or non-number cap as the default; `lint-format-file`
  expands no glob of a configured command and is silent on a config that does not parse;
  `block-bulk-read` also blocks the personal text file; a hook's runner is found under `dash` when
  a file without the execute bit sits earlier on `PATH`; the test summary keeps the per-file count
  line and knows a shell syntax error.
- `agent-time.sh`: `-o noexec` is a syntax check, and `--` ends the options.

## 0.56.0

- New `tools/eslint/agentic-comments.mjs`: an ESLint plugin with one rule, `agentic-comments`, for
  a project in the `agentic` comment mode. It reports every comment that fits none of the three
  forms, by the same tests as the comment-style reminder hook (`hooks/scripts/comment-forms.awk`),
  and takes the config's `comments.publicEntries` as its `publicEntries` option. ESLint 9 or 10, flat
  config; the file imports nothing; no autofix. The plugin README's `## ESLint rule` shows how to
  set it up and where the rule and the hook differ.
- New `tools/eslint/install-rule.sh --project-root <dir> [--dest <path>]`: writes the rule file
  into the project without its comments (default `eslint/agentic-comments.mjs`) and prints
  `rule: written`, `updated` or `unchanged`, the comment mode, the root's `eslint.config.*` file and
  the import and config object for a flat config, with `publicEntries` from the config. It edits no
  lint config. Run it again after a plugin update to refresh the copy. `--dest` moves only the
  folder: the file is always named `agentic-comments.mjs`. It refuses (exit 3, nothing written) a
  dest that holds a character outside `A-Za-z0-9._/-`, is absolute, holds a `..` segment, has
  another base name, is a symbolic link or no regular file, lies in a folder whose physical path is
  outside the project root's, or is an existing file that is no copy of the rule. A refreshed copy
  keeps its file mode, a new one is 0644, and a failed write leaves the old file and no temp file.
- The rule file's line 1, `const VERSION = '<x.y.z>';`, is its stamp: the plugin version at which
  the installed copy last changed, read by `meta.version`. `install-rule.sh --check --project-root
  <dir>` writes nothing and prints, for each tracked `agentic-comments.mjs`, `rule: current` or
  `rule: stale` with both versions, or the one line `rule: absent`. `update` runs the check and
  reports each stale copy with `help` as the refresh.
- `help` routes a request to set up or refresh the comment lint rule to the script, passes `--dest`
  for a copy in another folder, and adds the printed lines only to an ES-module flat config of an
  `agentic` project; it shows them for a CommonJS config, without a config, or in another mode.
  `init`'s comment questions, on an `agentic` answer in a project with an `eslint.config.*` file,
  and `comment-audit`'s report in agentic mode, when no copy of the rule is tracked, say that `help`
  sets it up.
- The comment scan (the reminder hook and `list-comments.sh` in agentic mode, and the rule): a
  `**/` at a glob's start or after a `/` also matches no folder, so `**/entry.js` matches
  `entry.js`; and a `/* */` directive's text ends at its `*/`, so `/* eslint-disable */ code();`
  is a bare disable, which names no rule and fits no form.

## 0.55.0

- New skill `comment-audit`: it brings every comment in a project's tracked source files, and the
  comments section of its text file, to the mode the config's `comments` names. It stops without a
  config and on an `invalid` `comments:` line.
- `skills/comment-audit/scripts/comments-section.sh` reports the section's state (`default`,
  `agentic`, `edited`, `absent`, `multiple`) and replaces it with the current mode's text; an
  edited section only with `--force`, which the skill passes on the owner's yes. An absent section
  is never written.
- `skills/comment-audit/scripts/list-comments.sh` lists the comment blocks of the tracked files
  that the mode names (in `agentic`, every block that fits no form) as `<path>:<line><TAB><kind>`;
  with `--all`, every block the default mode's noise test keeps, whether or not it fits a form, so
  no tool directive. It scans with the reminder hook's code, now in
  `hooks/scripts/comment-forms.awk`; the hook prints what it printed before in both modes.
- Judgment-tier agents judge every comment `list-comments.sh --all` lists, in both modes, in
  batches cut by file, each briefed with `skills/comment-audit/references/audit-brief.md`: every
  claim of a comment is tested against the code first. A false comment is deleted, a comment that restates the code or tells history is
  deleted, a true fact the code does not show is kept (in agentic mode rewritten into an allowed
  form), and a claim the project's files cannot test is kept and marked `unverified`. Each agent
  returns one line per comment with its outcome and cause. A comment in an allowed form goes
  through the same rules: a false one is deleted or corrected, and one whose every claim is a true
  fact the code does not show stays as it is.
- After the agents the skill runs the `comments` validator on the working diff, as `review`
  Step 3.5 runs it; its `FIX` rows go back to a judgment-tier agent with the brief. The report
  gives the section's state, the counts per outcome and per cause, every `unverified` claim for
  the owner, the validator's counts and every file the list without `--all` still names: what
  still breaks a form.
- The `## Workflow` block lists the new skill, so a project's block is stale until
  `/pdex:update` renders it again.

## 0.54.0

- A project can choose how comments in code are written. The new config field `comments` holds
  `style` (`default` or `agentic`) and `publicEntries` (globs of the public entry files, relative
  to the project root: `**` crosses `/`, `*` does not); `null` or absent means `default`.
  `skills/init/scripts/comments.jq` is the one definition of a valid field.
- `skills/review/references/comment-style.md` gains `## Agentic comments`: each comment in code is
  one line, a reason starting `why: `, a `/** … */` doc comment directly above an `export` in a
  public entry file (JavaScript and TypeScript only), or a tool directive. Documentation prose keeps
  the `## Comments` rule.
- The config lookup `resolve-config.sh` prints a `comments:` line: `default`, `agentic`, or
  `invalid` with exit 4 and the fault on stderr. `validate-config.sh` prints a `comments:` line and
  its exit does not change.
- Every writing skill, `lead`'s paste into a brief, the `fix-comments` command and the offer to
  append the rule to the text file read the section the `comments:` line names; `invalid` or no
  line means `default`. `review` appends a `Comments:` line to every reviewer prompt and, in
  `agentic`, a `Public entries:` line with the globs or `none`; a reviewer handed `agentic` flags
  every comment in code that fits none of the three forms.
- `comment-style-reminder.sh` reads the mode: in `agentic` it is silent on a comment that fits a
  form and quotes every other one, up to 20, asking to delete each or rewrite it as one of the
  three. Default mode prints what it printed before; an invalid field means default mode.
- `init` Step 5 asks the mode last, through `init/references/comments-interview.md`. `update` never
  asks about `comments` and does not count it as a missing field.

## 0.53.0

- A project can record that its tasks live in an outside tracker. The new config field
  `docs.tracker` holds `keyPattern` (an extended regular expression a ticket key matches whole),
  `read` (in words, how an agent reads one ticket) and `create` (in words, how it creates one, or
  `null`); `null` or absent means no tracker. The plugin calls no tracker itself.
- The config lookup `resolve-config.sh` prints a `tracker:` line: the key pattern, `none`, or
  `invalid` with exit 4 and the fault on stderr. `skills/init/scripts/tracker.jq` is the one
  definition of a valid field.
- The new reference `plan/references/tracker.md` holds the rules: an argument that matches the
  pattern is a ticket, read as `read` says and quoted; its plan file is `{docs.tasks}{KEY}.md`, or
  the chat when `docs.tasks` is `null`; with no key, ask for one; create a ticket only on the
  owner's request, as `create` says; the ticket is the only status; never say that tasks or a
  ledger are missing.
- In a tracker project, `plan` and `finalize-plan` follow that reference, and `plan`'s report
  block gains a `Ticket:` line. `lead` takes a mission that names a ticket key as a ledger run, counts
  that ticket's plan file, and its report gains a `Ready to move:` line. `handoff` adds the
  reference's rules on writing to the tracker and on status. `init` asks first where tasks live:
  local files, an outside tracker, or not tracked; for a tracker it reads
  `init/references/tracker-interview.md`.
- The `## Workflow` block of a tracker project holds a tracker part in place of the next-task part:
  a matching key names a task, a ticket is read as `docs.tracker.read` says, and nothing is written
  to the tracker unless the owner asks. When `docs.tasks` is set, a line on the ticket's plan file,
  the five task bullets and a sixth that says, with the key, that a ticket whose boxes are all
  checked and verified is ready to be moved follow it.
- `count-tasks.sh` exits 6 in a tracker project: without `--section` it prints
  `tracker: <pattern>` alone and counts nothing; with `--section {KEY}` it counts that ticket's plan
  file. For an invalid field it prints `tracker: invalid` alone and exits 6 on every run. The status
  band shows nothing there.
- `update` never asks about `docs.tracker` and reports nothing about it; a broken field shows in the
  lookup's exit 4.
- A project's `## Workflow` block is stale until `update` renders it again.

## 0.52.1

- `lead`'s report gains a line, `Rounds: {n} check or review / {n} fix / {n} gate runs`, which the
  session counts from its own run: each message that spawned a checker or reviewer, each that
  spawned a fixer of a finding or a failed gate, and each command-runner's run of the gate.
- New script `skills/lead/scripts/agent-time.sh`: given a session log by path, it prints how many
  agents the session spawned and of which kind, their time, the share of it spent with one agent
  running alone, the groups and rounds in order, the test runs repeated with nothing edited
  between, and the files read again. A person runs it by hand; no skill step does. Its `--help`
  holds every definition and the known limits.
- Three rules for the imprinted Agents section (a check and a review together with one fix after
  both; a later round on the fix's diff only, stopping at a round with nothing above low; the
  suite and the evals once on the final tree) are not added: in the eval case `lead-rounds` a led
  session did the same with and without them.

## 0.52.0

- Three sentences of the task rules change. In `lead/references/task-ledger.md`, the run ends when
  the section this run worked has no open task, not when any section has none. The `## Workflow`
  block's sentence on the next task reads "If a "Picking up the next task" part follows, its rules
  apply when you ask for the next task.": a session works the next task when the owner asks for it.
  In `lead/references/runtime-evidence.md`, the run goes on after a BLOCKED task as the
  blocked-task rule of `task-ledger.md` says.
- `update` reports the block's old sentence, "If a "Picking up the next task" part follows, work
  the next task by its rules.", as `retired:`.

## 0.51.0

- A plan's tasks are worked by `lead`: `lead` Step 1 reads the new reference
  `lead/references/task-ledger.md` for a file under `docs.tasks` and works the ledger by it, each
  task through its own Steps 2 to 5, with Step 6 run once when the ledger run ends. `lead` keeps
  its tiering and its command-runner gate runs for every led skill.
- Three task rules change. A plan with no finalize stamp is read, reported as not finalized with its
  faults, and nothing is built. A blocked task holds back only the tasks that depend on it. A task
  whose own check fails because of a fault outside it stays unticked, and the reply names the fault
  with its file and line.
- The `## Workflow` block's next-task part states these rules in short, so a session follows them
  whether `lead` runs or not. The block loses its reasons: the sentence on skills triggering by
  themselves goes, and the `update` sentence keeps only when to run it and names `init` for a full
  interview. `update` reports each replaced sentence as `retired:`.
- `count-tasks.sh` moves to `skills/lead/scripts/` and loses its `--per-unit` mode; `handoff` and
  the status band run it there.
- The skills `iterate` and `project-status` are gone: measured with and without the plugin, they
  did no better than no skill. A plan's tasks are worked by the rules above, from `lead`'s
  `task-ledger.md` when `lead` runs and from the `## Workflow` block otherwise. The counts of done
  and open tasks come from `lead/scripts/count-tasks.sh` and the block's next-task part;
  `status-report.sh` is gone. A request with no skill of its own goes to `help`. `update`
  re-renders a project's `## Workflow` block with a skill list that lacks the two names.

## 0.50.0

- The `customize` skill is gone. A slot extension is written in the form the extensions section
  of `config-schema.md` gives with a worked example, by hand or by `help`.
- New skill `help`: answers how the plugin works and which skill takes a request, from the plugin's
  own files read at that moment, and routes a request that has no skill of its own. On the owner's
  request it writes a slot extension and its config entry by the extensions section of
  `config-schema.md`, which adds to a registered file and asks before it replaces content.
- The slot definitions sit in `skills/init/references/slots/`. Extensions a project already has
  keep working unchanged; `update` reports a stale one and names `help` for the rewrite, and
  `init`'s closing line names `help`.
- The `## Workflow` block no longer names `customize`; `update` reports its old sentence as
  `retired:`.

## 0.49.4

- `plan` runs the finalize pass first and prints its `Feature scoped:` block as the last text. The
  block's `Finalize:` line says `stamped`, `not stamped` with the stamp's refusal, or `pending`
  with the reason the pass did not run.
- Without a classifier, the subagent that answers a validator's questions is started with
  `run_in_background` set to `false`, and an item about another text in its hand-over is read as
  the validator's check item, never as a reason to report a check `unverified`.

## 0.49.3

- `init`'s final summary gains a `Plan store:` line when plans are uncommitted. It names the
  store and what became of its two allow rules; when they are not in place it says in bold
  that each write to the store asks for permission.

## 0.49.2

- `init` and `personal-setup` no longer pass the user-level settings file to
  `settings-surgery.sh` as a path: the script takes `--user-settings` and works the path out
  from `CLAUDE_CONFIG_DIR` or the home folder. With a config folder elsewhere, a session that
  refused the old command could write the plan store's two allow rules to the settings file
  of the default folder. A project that adopted the plugin in such a session checks both
  settings files for the two rules.

## 0.49.1

- The repository's private-terms check gathers its terms from a tracked file of generic classes,
  the local list and the extensions under `.claude/hooks/private-terms.d/`, configured by an
  ignored local settings file; the test for it changes with it. Nothing a project installs changes.
  A clone that used the earlier generator derives no sibling name until it has the settings file
  `.claude/private-terms.local.json` with its `roots`; the generator's default roots and its two
  environment variables are gone, and the marked section it left in the local list stays as hand
  lines until deleted.

## 0.49.0

- A new hook, `worktree-personal-files`, runs at session start and at subagent start. In a
  worktree made with plain `git worktree add` of a repository adopted in personal scope, it
  copies the personal files the plugin wrote (workflow text, rule files, extensions, verification
  kits) from the main checkout, all of them whenever one is missing or differs. The config is
  never copied; it is read from the main checkout. The main checkout's version wins, a file that
  exists only in the worktree stays, and a file tracked in the worktree's branch is never touched.
  `hooks.worktree-personal-files: false` switches it off.
- `init` run inside such a worktree names the main checkout, says to run it there, and writes
  nothing.
- A project-scope `init` removes the plugin's personal ignore block from `.gitignore` and says
  so, so a team's tracked verification kit is not ignored.
- The reviewer agents match a stack's rule file in either scope without naming a personal file.

## 0.48.0

- `verify-kit` takes each app's kit folder from the config lookup (`--path kit --name <app>`)
  and names no kit path of its own; the folder is `.claude/skills/verifier-<app>/` in both scopes.
  Its report names the settings file of the project's scope for the evidence allow rule.
- A kit and a debug log state the evidence folder in key form,
  `/tmp/pdex-evidence/<project key>/…`, never with the key resolved; each drive works the
  key out when it runs.
- A run finds kits with Glob or `ls`, never Grep, so a kit in a personal-scope project, which is
  gitignored, is found too.
- A drive asks before it patches a kit. In a linked worktree it patches the main checkout's kit,
  never the worktree's copy; with nobody present it reports the patch and writes nothing.

## 0.47.2

- Converting an old unmarked `## Workflow` section, `workflow-block.sh apply` prints a sentence
  that an earlier plugin template wrote as `retired:`, not `dropped:`; the earlier wording is listed
  in `init/scripts/workflow-retired.txt`. `init` and `update` relay both kinds, say a retired
  sentence needs nothing, and count only dropped sentences in their report line. What the script
  writes into a project does not change.

## 0.47.1

- The repository's version-digit check counts a change to the `## Workflow` template file
  (`init/references/workflow-block.md`) as a change to a rendered file, so it needs a minor bump;
  its test holds that. Nothing a project installs changes.

## 0.47.0

- The `## Workflow` section of a project's text file is a managed block between two marker lines,
  written by a script from the template, the same bytes for the same config. `init` and `update`
  write it whole and never merge it by hand; text below the end marker is the project's own and is
  never touched. An older unmarked `## Workflow` section is replaced by the block, and each
  sentence it held that the block does not is listed as dropped. Marker lines in an arrangement the
  script cannot read are reported and left for the owner to fix.
- `update` works in either scope. It finds the config through the lookup and takes every path from
  it. In personal scope it reads and writes nothing in `.claude/settings.json`, repairs an ignore
  block in `.gitignore` that is partial or absent, and reports an uncommitted `.gitignore` on every
  run, the "already current" one included. In a linked worktree whose config is the main
  checkout's, it names the main checkout and stops, writing nothing.
- In project scope, `update` counts a missing download reference as drift and writes it, for a
  marketplace on GitHub or another git address.
- On its next `update`, a project's `## Workflow` section is replaced by the marked block. Each
  sentence the old section held and the block does not is listed; the owner pastes back below the
  end marker only the ones the project wrote, since old plugin wording needs nothing. A recorded decline of a `## Workflow` sentence's removal is no longer read.

## 0.46.0

- `init` asks the scope first, with no default: project (the team, tracked files) or personal
  (only you; the files are gitignored). A re-run keeps the scope of the existing config.
- `init` takes every path it writes from the config lookup. In personal scope it writes the
  personal config, rule files and text file, reads and writes nothing in `.claude/settings.json`,
  never writes the project's `CLAUDE.md`, and adds to `.gitignore` a block that ignores the
  personal files; its summary gains a `Scope:` line and, in personal scope, an `Ignore:` line that
  says to commit `.gitignore` when it is not committed.
- In project scope, for a marketplace on GitHub or another git address, `init` also writes the
  `extraKnownMarketplaces` entry a teammate's Claude Code downloads the plugin from; for a local
  folder its summary says why none was written.
- The `## Comments` section is offered, never appended unasked, by `init` and `update`; a decline
  is recorded under `packDeclines.workflow` and the offer is not made again. In a project-scope
  repository `update` now offers the section instead of appending it.
- When `update`'s settings step runs for a plugin installed from GitHub or a git URL, it also
  writes the download reference.
- A limit of this version: `/pdex:update` does not yet read a personal-scope config. In a
  repository adopted in personal scope its preflight finds no project config, says to run `init`,
  and stops; it writes nothing there.

## 0.45.5

- The suite holds that the repository's own term-list generator writes the user name and the
  session temp root as terms. Nothing a project installs changes.

## 0.45.4

- No tracked file names this machine's home folder, a per-session temp root or a per-user temp
  folder: eval records write `<tmp>` for a temp path, and the suite holds that on every machine.
- Two validator controls name neutral projects and a neutral plan instead of private ones.

## 0.45.3

- The repository and the plugin carry an MIT `LICENSE`, byte-identical.
- Both READMEs install the marketplace with `/plugin marketplace add <owner>/<repo>`, tracking the
  repository's default branch, and list the requirements: `jq` and `node` 24 or later.
  `TYPESAFE_API_KEY` is optional: without it a validator hands its questions to a subagent of the
  session.
- The version notes move from the root README into this changelog.
- The plugin's version lives in `plugin.json` alone: the marketplace entry holds no `version`, and
  the suite asserts it holds none.
- The plugin README states that an agent whose pinned model an allowlist blocks runs on the
  inherited model, with a warning, and that a repository adopted in project scope has no
  per-person hook switch.
- Both READMEs describe the project to a reader who did not write it.

## 0.8.0

**`update` does not re-offer pack content you've turned down.** A template hunk restating a rule
the project's copy already states — the template's generic phrasing of a rule the project pins
concretely — isn't drift. A declined hunk is recorded in a `packDeclines` key, reported on later
runs as a one-line count and re-opened by asking. Re-asking a broken path answer offers what the
rendered rule already uses, instead of asking blind.

## 0.6.0

**`/pdex:update` picks up a plugin change, and `init` redirects to it.** Re-run in an
initialized project, `init` points at `update` and offers the full re-interview as an explicit
override rather than just doing it. A config carries a `configVersion` stamp (absent means "written
before 0.6"), and `update` re-opens exactly one recorded answer: a `commands.check` that mutates the
working tree.

## 0.5.0

**The pre-commit check is off by default.** Running `commands.check` before every `git commit` is
opt-in via a top-level `commitGate` in `.claude/workflow.config.json`, and a config with no such
field — any written before 0.5.0 — does not run it at commit time. The executor skills (`iterate`,
`debug`) run it as their definition of done, so a per-commit re-run repeats their work; if you
commit outside those skills, set `commitGate: "block"` to check every commit. `update` asks. If a
project's `CLAUDE.md` tells contributors that commits are gated, reconcile that line with the mode
you pick.
