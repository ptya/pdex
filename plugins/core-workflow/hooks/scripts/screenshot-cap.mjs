// PreToolUse (Read): blocks (exit 2) a subagent's view of more than CAP images, since each stays in its context
// for every later turn. A subagent is an input with `agent_id`; the main session is not capped, nor is a subagent
// whose `agent_type` the config at argv[2] lists in hooks.capExemptAgentTypes.
// Each view claims a slot file atomically, so parallel reads cannot overshoot.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

// A typo or an empty value must not block every image.
const CAP_TEXT = (process.env.CORE_WORKFLOW_SCREENSHOT_CAP ?? '').trim()
const CAP = CAP_TEXT === '' || Number.isNaN(Number(CAP_TEXT)) ? 12 : Number(CAP_TEXT)

const input = JSON.parse(readFileSync(0, 'utf8'))
const file = String(input.tool_input?.file_path ?? '')
const agent = String(input.agent_id ?? '')
if (!agent || !/\.(png|jpe?g|webp|gif)$/i.test(file)) process.exit(0)
if (isExempt(process.argv[2], input.agent_type)) process.exit(0)

const dir = join(
  tmpdir(),
  'core-workflow-screenshot-cap',
  `${String(input.session_id ?? 'session').replace(/\W/g, '')}-${agent.replace(/\W/g, '')}`,
)
mkdirSync(dir, { recursive: true })
for (let n = 0; n < CAP; n++) {
  try {
    writeFileSync(join(dir, String(n)), '', { flag: 'wx' })
    process.exit(0)
  } catch (error) {
    // Any fs failure other than a taken slot must not be reported as a reached cap.
    if (error?.code !== 'EEXIST') throw error
  }
}
process.stderr.write(
  `BLOCKED: Image cap reached: ${CAP} images viewed in this agent. Prove layout facts with a script ` +
    '(overflow check, contrast gate) instead. The switch is `hooks.screenshot-cap` in the workflow config.\n',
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
