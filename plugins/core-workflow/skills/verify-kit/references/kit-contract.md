# The verification kit contract

A kit is one app's launch-and-drive recipe. `drive-profiles.md` sits beside this file.

Terms used below:

- A **drive** is one pass from Launch to Cleanup over one feature. "This drive" is the actor of every
  drive rule.
- An instance is **wedged** when it answers and Doctor fails.
- The **proof run** is the drive that verify-kit Step 4 makes.
- The **live pass** is the set of drives verify-kit Step 5 makes, one per feature.
- A **slug** is a name lowercased, with every character outside `[a-z0-9]` replaced by `-`.

## Where a kit lives

- A kit is the folder `resolve-config.sh --path kit --name <app>` prints, one kit per app.
- The generator sets `<app>` to the slug of the first name this table gives:

| State | Name |
| ----- | ---- |
| The repository is a monorepo | The app's directory name |
| The app has a package name | The package name; for a scoped name, the part after the slash |
| The app has no package name | The repository directory's name |

- If two apps map to one `<app>`, the generator asks the owner at setup for each name.
- The generator never names a kit `verify`.
- The kit is self-contained, and a drive reads the kit only. It never holds a resolved project
  key or an absolute checkout path.
- The generator writes the app's facts into the five sections. It copies the Launch table into the
  kit's Launch section, filled for the app and with only the rows that apply to its surface.
- It copies the whole "Rules every drive keeps" list, verbatim, into the kit's Drive section under
  a line `Rules:`. It copies the Verdicts table, verbatim, after that list. It copies the first
  bullet under Evidence, verbatim with its placeholders, into the kit's Evidence section.

## Frontmatter and status

- The kit's `SKILL.md` frontmatter carries `name: verifier-<app>` and a one-sentence `description`
  that names launching and driving that app.
- The generator writes no H1 in the kit's `SKILL.md`. Its first non-blank body line after the frontmatter is exactly
  `Status: draft` or `Status: proven YYYY-MM-DD`, the day the proof run passed.
- Until a proof run passes, the generator keeps `Status: draft`.

## The SKILL.md sections

The generator writes these five sections, each a `## ` heading, in this order.

### Launch

- Launch states the exact launch command, or for a CLI the build command or `none`, and the port
  or URL or `none`.
- Launch states what ready means: usable by a user, not a process that answers.
- Launch acts on Doctor's answer:

| State | Do |
| ----- | -- |
| An instance answers and Doctor passes | Reuse it. Never kill it. |
| An instance this drive did not launch answers and Doctor fails | End BLOCKED: it is wedged. |
| Nothing answers on the port | Launch. |
| Doctor fails after a launch this drive made | Run Cleanup, then launch once more: the relaunch. |
| Doctor fails after the relaunch | End BLOCKED. |

- For a CLI, relaunch by building once more; a CLI with no build has no relaunch, and its table
  keeps the two Doctor rows only.

### Doctor

- Doctor is one read-only check of whether this instance is worth driving: the process is up, the
  build is the right one, and auth is valid.
- For a CLI, Doctor is one command that prints the version.
- Before the first step, after any failed step, and after a relaunch, run Doctor.

### Drive

- The generator names the surface's profile, `Browser`, `HTTP` or `CLI`, and writes Drive by that
  profile in `drive-profiles.md`.
- When a feature reaches a server route, drive the route through the UI.

### Evidence

- Write evidence under `/tmp/core-workflow-evidence/<project key>/<app>/<run-id>/`. The project key is the main worktree's top-level path with every character outside `[A-Za-z0-9]` replaced by `-`. Each drive finds that path by `git rev-parse --path-format=absolute --git-common-dir` without its `/.git` tail; a linked worktree shares it.
- The run-id is `YYYYMMDD-HHMMSS-xxxx`: the output of `date +%Y%m%d-%H%M%S` by the local clock,
  then four lowercase hex characters the drive picks. Build it in plain commands: never `$(…)`, a
  pipe or `&&`, which an unattended session refuses.
- An unattended session writes there only with the allow rule `Edit(//tmp/core-workflow-evidence/**)`;
  the generator names it in its Output and never writes it. A step that captures output through a Bash command needs that command's allow rule too.
- Compute the run-id once, when the drive starts. On a restart, keep the run-id and overwrite the
  `NN-` files.
- Write `run.md`: the feature, the entry points driven, each step's number, exact call and verdict, and the
  verdict of the drive.
- Name each step's files by the profile's Evidence row, prefixed with `NN-`, the step's number in
  two digits.
- Doctor is step `00`.
- If a step mutates stored data, write a read-only second view of the stored value to
  `NN-crosscheck.txt`.

### Cleanup

- Kill only what this drive launched and no other drive is reusing. Never kill by process name.
- Keep the evidence at its named location.

## Feature files

Each feature has one file inside the kit, `features/<feature>.md`, where `<feature>` is the slug of
the feature's name. The generator writes an H1, the feature's name as confirmed, and exactly these
four `## ` headings, in this order.

- Keep implementation details out. Name user paths, stable handles, required state, commands and
  observable proof.
- List every entry point the file knows.

### How a user reaches it

Every entry point: a button, a shortcut, a route, a command.

### Driving it

Preconditions first. Then a numbered list of steps, each
`N. <user action>: run <exact call>. <observable result>.` The steps cover every entry point listed
under How a user reaches it.

### Proof

The evidence that shows the feature worked, including the read-only cross-check for a mutation.

### Gotchas

Traps: a wait to use instead of a sleep, a status line that is not proof on its own, a key that
types instead of acting.

## Login

- The drive uses any login shortcut the project offers: a dev-login route, an auth-setup entry
  point, a seeded session.
- At setup, the generator confirms with the owner how login works for each app. It records the
  answer in Launch, or in the feature file that needs it.
- The generator reads an e2e harness for launch and login facts only. Never drive through the e2e
  harness.

## Rules every drive keeps

- Run every step the feature file lists.
- When Doctor fails after a step, the Launch table applies, never FAIL.
- After a relaunch, restart the drive from its first step.
- When the drive cannot perform a step's action, such as when no element matches the handle or the
  call itself errors, the failure is mechanical. Patch files inside this kit only, on the spot, then
  restart the drive from its first step. With nobody present, report the patch; never write it.
- A result that does not appear, a wait for it included, is a FAIL, never mechanical.
- A wrong port or launch command is patched in Launch, after which the Launch table applies.
- At most one patch per step; the same step failing again after its patch ends BLOCKED.
- Never remove a step, a check or an entry point from a feature file.
- Never edit app code to make a drive pass.
- Create the data a precondition needs through the UI first. Never create it by a database write.
- When the task changes the login flow itself, drive that flow instead of the kit's shortcut.
- Read back `run.md` and the `.txt` evidence files only. Never `Read` a `.png`.
- Never pipe a kit command to `head` or `tail`.
- Drive by stable handles: ARIA roles and names, data attributes, route paths, prompt strings.
  Never drive by coordinates.
- Drive the feature the task touched, by its feature file. With no mapped feature, drive the
  smallest path that reaches the changed code, and add that feature file.

## Verdicts

A drive ends in one of three verdicts. Each profile's BLOCKED row adds its surface's states.

| Verdict | When |
| ------- | ---- |
| PASS | Every step the feature file lists ran and passed |
| FAIL | A step ran and showed a different result from the one the feature file names |
| BLOCKED | A state the Launch table ends BLOCKED; login blocks; a step that fails again after its patch; no UI path creates the data a precondition needs, and the drive names that precondition |
