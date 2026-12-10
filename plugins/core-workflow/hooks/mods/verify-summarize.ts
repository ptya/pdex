import type { EngineInterface, On } from 'claude-code'

import { summarize } from '../scripts/lib-verify-summarize.mjs'

let isGateClaimed = false

// Whether the hook acts in the project of this loop's directory, as the shell gate decides it.
// A gate that cannot be run reads as "stops" here, so the failure never reaches the hook's .catch.
async function isActing($: EngineInterface) {
  try {
    const cwd = await $.session.cwd()
    const gate = `${$.plugin.root}/hooks/scripts/verify-summarize-gate.sh`
    return (await $.process.run(['sh', gate, '--acts'], { cwd })).exitCode === 0
  } catch {
    return false
  }
}

// The in-process form of the verify-summarize-gate.sh PostToolUse hook, on the same core.
export function verifySummarize(on: On) {
  on('tool.call', { tool: 'Bash' }, async ($, e, next) => {
    // verify-summarize-gate.sh reads this and stands down; it runs inside next(e), so set it first.
    if (!isGateClaimed) {
      await $.env.set('CORE_WORKFLOW_VERIFY_MOD', '1')
      isGateClaimed = true
    }
    const ran = await next(e)
    // A failing run is passed on whole: the engine refuses `{ isError, result: <text> }` against
    // Bash's output schema and shows the model a tool error in place of the output.
    if (ran.deny !== undefined || ran.isError) return ran

    const result = ran.result
    if (result.interrupted || result.isImage || result.backgroundTaskId !== undefined) return ran
    // A nonzero exit the tool read as no error (grep finding nothing): its value is unknown, so no
    // summary is true of the run.
    if (result.returnCodeInterpretation !== undefined) return ran
    const text = [result.stdout, result.stderr].filter(Boolean).join('\n')
    // Any other non-error result is an exit 0, which the core holds over a failure signature.
    const summary = text.trim() ? summarize(e.command, { text, exit: 0 }) : null
    return summary && (await isActing($)) ? { result: { ...result, stdout: summary, stderr: '' } } : ran
  }).catch(($, e, next) => next(e)) // never refuses: a failure here leaves the output as the tool gave it
}
