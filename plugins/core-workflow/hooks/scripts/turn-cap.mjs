// PreToolUse (every tool): blocks (exit 2) a subagent's tool calls past CAP, since its context grows every turn;
// Edit, Write and MultiEdit run for GRACE more slots so it can write its notes. A subagent has `agent_id`; one
// whose `agent_type` the config at argv[2] lists in hooks.capExemptAgentTypes is never capped.
// The hand-back call always runs and claims no slot. A refused call claims no slot either. With a CAP above 10, the
// call that claims slot CAP - 10 prints a warning as additionalContext on stdout; no other call prints on stdout.
// Each call claims a slot file atomically, so parallel calls cannot overshoot.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const DEFAULT_CAP = 60
const rawCap = process.env.CORE_WORKFLOW_TURN_CAP ?? ''
let CAP = DEFAULT_CAP
if (/^[0-9]+$/.test(rawCap) && Number(rawCap) > 0) CAP = Number(rawCap)
else if (rawCap !== '')
  process.stderr.write(`turn-cap: CORE_WORKFLOW_TURN_CAP must be a positive whole number; using ${DEFAULT_CAP}\n`)
const GRACE = 5
const WARN_AT = CAP - 10
const NOTES_TOOLS = new Set(['Edit', 'Write', 'MultiEdit'])
const HANDBACK_TOOL = 'SubagentHandback'

const input = JSON.parse(readFileSync(0, 'utf8'))
const agent = String(input.agent_id ?? '')
const tool = String(input.tool_name ?? '')
if (!agent) process.exit(0)
if (tool === HANDBACK_TOOL) process.exit(0)
if (isExempt(process.argv[2], input.agent_type)) process.exit(0)

const dir = join(
  tmpdir(),
  'core-workflow-turn-cap',
  `${String(input.session_id ?? 'session').replace(/\W/g, '')}-${agent.replace(/\W/g, '')}`,
)
mkdirSync(dir, { recursive: true })

// Only a notes tool may claim a grace slot; slots are never freed, so a taken cap slot stays taken.
const last = NOTES_TOOLS.has(tool) ? CAP + GRACE : CAP
let slot = -1
for (let n = 0; n < last; n++) {
  try {
    writeFileSync(join(dir, String(n)), '', { flag: 'wx' })
    slot = n
    break
  } catch (error) {
    // Any fs failure other than a taken slot must not be reported as a reached cap.
    if (error?.code !== 'EEXIST') throw error
  }
}
if (slot >= 0) {
  if (WARN_AT > 0 && slot === WARN_AT) {
    const context =
      `Turn cap: ${CAP - slot - 1} tool calls are left after this one before the cap of ${CAP}. ` +
      'Finish the current step. At the cap the report still goes through: the hand-back call ' +
      `(${HANDBACK_TOOL}) still runs.`
    process.stdout.write(
      `${JSON.stringify({ hookSpecificOutput: { hookEventName: 'PreToolUse', additionalContext: context } })}\n`,
    )
  }
  process.exit(0)
}

let left = 0
for (let n = CAP; n < CAP + GRACE; n++) if (!existsSync(join(dir, String(n)))) left++
const notes =
  left > 0
    ? `${left} Edit or Write ${left === 1 ? 'call is' : 'calls are'} left for notes.`
    : 'No Edit or Write call is left for notes.'
process.stderr.write(
  `BLOCKED: Turn cap reached: ${CAP} tool calls in this agent. Hand back now with what is done and what is left; ` +
    `the hand-back call (${HANDBACK_TOOL}) still runs. ${notes} The switch is \`hooks.turn-cap\` in the workflow config.\n`,
)
process.exit(2)

// An unreadable config, or a capExemptAgentTypes that is not an array, exempts nobody.
function isExempt(configPath, agentType) {
  try {
    const list = JSON.parse(readFileSync(configPath, 'utf8'))?.hooks?.capExemptAgentTypes
    return Array.isArray(list) && list.some((entry) => typeof entry === 'string' && entry === agentType)
  } catch {
    return false
  }
}
