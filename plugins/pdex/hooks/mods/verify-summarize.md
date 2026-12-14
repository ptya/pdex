# `verify-summarize.ts` — verification summaries, in-process

Part of the function-hook mod that `hooks/hooks.json` names under `modules`
(`hooks/mods/register.tsx`). It runs the same summarizer as `hooks/scripts/verify-summarize.mjs`
on the Bash result, with no Node process. `hooks/scripts/lib-verify-summarize.mjs` is the shared
half.

- A failing run reaches the model whole, as it does without the mod. So does a result the tool
  marked with a return-code interpretation (a nonzero exit it read as no error). The mod condenses
  passing runs only.
- It makes a summary only where the shell gate would. Once a summary would be made, it runs
  `verify-summarize-gate.sh --acts`: no stdin, the project from `CLAUDE_PROJECT_DIR` or the working
  directory. That call exits 0 when the hook is to act and 1 when it is to stop, and prints
  nothing. So the mod acts only in a project with a config, and `hooks.verify-summarize-gate` set
  to `false` switches it off.
- A gate that cannot be run leaves the result unchanged.
- Before the first Bash call runs, it sets `PDEX_VERIFY_MOD=1`. The shell gate stands down on
  that, so no output is summarized twice.
