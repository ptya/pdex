// PreToolUse (SendMessage): blocks (exit 2) a message to an agent a workflow spawned, found by an
// `agent-<to>.jsonl` transcript under `<session>/subagents/workflows/*/`. Any other target passes.
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { join } from 'node:path'

const input = JSON.parse(readFileSync(0, 'utf8'))
const to = String(input.tool_input?.to ?? '')
  .trim()
  .split(/[\s[]/)[0]
  .replace(/^agent-/i, '')
  .toLowerCase()
if (!to) process.exit(0)

// A subagent's transcript_path is the main session's, so the workflows dir is found from it too.
const transcript = String(input.transcript_path ?? '')
const session = transcript.endsWith('.jsonl')
  ? transcript.slice(0, -'.jsonl'.length)
  : join(
      homedir(),
      '.claude',
      'projects',
      String(process.env.CLAUDE_PROJECT_DIR ?? input.cwd ?? '').replace(/[^\w-]/g, '-'),
      String(input.session_id ?? ''),
    )
const workflows = join(session, 'subagents', 'workflows')
if (!existsSync(workflows)) process.exit(0)

for (const wf of readdirSync(workflows)) {
  if (existsSync(join(workflows, wf, `agent-${to}.jsonl`))) {
    process.stderr.write(
      `BLOCKED: ${to} was spawned by workflow ${wf}. Messaging it resumes a copy next to the workflow's own check and ` +
        "re-fix. Let the workflow's loop handle it, or fix a shared-file break yourself. " +
        'The switch is `hooks.no-workflow-messages` in the workflow config.\n',
    )
    process.exit(2)
  }
}
