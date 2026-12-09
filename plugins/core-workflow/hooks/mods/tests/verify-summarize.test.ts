import type { On } from 'claude-code'
import { expect, test } from 'claude-code/testing'

const VITEST_PASS = [
  ' ✓ src/a.test.ts (4 tests) 12ms',
  ' Test Files  3 passed (3)',
  '      Tests  12 passed (12)',
  '   Duration  1.20s',
].join('\n')

const VITEST_FAIL = [
  ' FAIL  src/a.test.ts > adds',
  'AssertionError: expected 3 to be 4',
  ' ❯ src/a.test.ts:5:17',
  ' Test Files  1 failed | 2 passed (3)',
  '      Tests  1 failed | 11 passed (12)',
].join('\n')

type Answer = {
  stdout: string
  isError?: boolean
  interrupted?: boolean
  returnCodeInterpretation?: string
  // The gate's exit code, or 'fails' for a gate that cannot be run; 0 when absent.
  gate?: number | 'fails'
}

// The Bash tool beneath the plugin, answering every call with `answer`; `log` records what ran when.
function bash(on: On, answer: Answer, log: string[] = []) {
  on('env.set', ($, e) => {
    log.push(`env ${e.name}=${e.value}`)
    return { value: undefined }
  })
  on('session.cwd', () => ({ value: '/project/app' }))
  on('process.run', ($, e) => {
    log.push(`run ${e.argv.join(' ')} in ${e.init?.cwd}`)
    if (answer.gate === 'fails') throw new Error('sh: not found')
    const value = { exitCode: answer.gate ?? 0, stdout: '', stderr: '', isStdoutTruncated: false, isStderrTruncated: false }
    return { value }
  })
  on('tool.call', { tool: 'Bash' }, () => {
    log.push('bash ran')
    if (answer.isError) return { isError: true, result: answer.stdout, text: answer.stdout }
    const result = { stdout: answer.stdout, stderr: '', interrupted: answer.interrupted ?? false }
    const { returnCodeInterpretation } = answer
    return { result: returnCodeInterpretation === undefined ? result : { ...result, returnCodeInterpretation } }
  })
}

const GATE_RUN = /^run sh \S*\/hooks\/scripts\/verify-summarize-gate\.sh --acts in \/project\/app$/

test('a passing vitest run reaches the model as its one-line summary', async ($, on) => {
  const log: string[] = []
  bash(on, { stdout: VITEST_PASS }, log)
  const ran = await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
  expect(ran.result).toMatchObject({ stdout: '✓ tests passed — 3 files, 12 tests (1.20s)', stderr: '' })
  expect(log.filter(line => line.startsWith('run ')).length, 'the gate is asked once').toBe(1)
  expect(log.at(-1), "the gate is asked with --acts in the call's directory, after the call").toMatch(GATE_RUN)
})

test('where the gate says the hook stops, a passing run reaches the model whole', async ($, on) => {
  bash(on, { stdout: VITEST_PASS, gate: 1 })
  const ran = await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
  expect(ran.isError).toBeFalsy()
  expect(ran.result).toMatchObject({ stdout: VITEST_PASS })
})

test('a gate that exits with any code but 0 leaves a passing run whole', async ($, on) => {
  const answer: Answer = { stdout: VITEST_PASS, gate: 2 }
  bash(on, answer)
  for (const gate of [2, 127]) {
    answer.gate = gate
    const ran = await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
    expect(ran.isError).toBeFalsy()
    expect(ran.result, `gate exit ${gate}`).toMatchObject({ stdout: VITEST_PASS })
  }
})

test('a gate that cannot be run leaves a passing run whole', async ($, on) => {
  const log: string[] = []
  bash(on, { stdout: VITEST_PASS, gate: 'fails' }, log)
  const ran = await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
  expect(ran.isError).toBeFalsy()
  expect(ran.result).toMatchObject({ stdout: VITEST_PASS })
  expect(log.filter(line => line === 'bash ran'), 'the command ran once').toHaveLength(1)
})

test('the gate is not asked where no summary would be made', async ($, on) => {
  const log: string[] = []
  const answer: Answer = { stdout: 'hello' }
  bash(on, answer, log)
  await $.tool.call({ tool: 'Bash', command: 'echo hello' })
  answer.stdout = ''
  await $.tool.call({ tool: 'Bash', command: 'npm run -s lint' })
  answer.stdout = VITEST_FAIL
  answer.isError = true
  await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
  answer.stdout = VITEST_PASS
  answer.isError = false
  answer.interrupted = true
  await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
  expect(log.filter(line => line.startsWith('run ')), 'no process ran').toEqual([])
})

// The kit takes a text `result` on an error answer; the engine refuses it (Bash's output schema),
// so this pins the pass-through rather than trusting the kit's acceptance of a rewrite.
test('a failing run reaches the model whole, error flag and all', async ($, on) => {
  bash(on, { stdout: `Exit code 1\n${VITEST_FAIL}`, isError: true })
  const ran = await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
  expect(ran.isError).toBe(true)
  expect(String(ran.result)).toBe(`Exit code 1\n${VITEST_FAIL}`)
})

test('a verification run that prints nothing is left as the tool gave it', async ($, on) => {
  bash(on, { stdout: '' })
  const ran = await $.tool.call({ tool: 'Bash', command: 'npm run -s lint' })
  expect(ran.isError).toBeFalsy()
  expect(ran.result).toMatchObject({ stdout: '', stderr: '' })
})

test('a command that is no verification run is left as the tool gave it', async ($, on) => {
  bash(on, { stdout: 'hello' })
  const ran = await $.tool.call({ tool: 'Bash', command: 'echo hello' })
  expect(ran.result).toMatchObject({ stdout: 'hello' })
})

test('an interrupted run is left whole', async ($, on) => {
  bash(on, { stdout: VITEST_PASS, interrupted: true })
  const ran = await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
  expect(ran.result).toMatchObject({ stdout: VITEST_PASS })
})

test('the shell gate is told to stand down before the first command runs', async ($, on) => {
  const log: string[] = []
  bash(on, { stdout: 'hello' }, log)
  await $.tool.call({ tool: 'Bash', command: 'echo hello' })
  await $.tool.call({ tool: 'Bash', command: 'echo hello' })
  expect(log).toEqual(['env CORE_WORKFLOW_VERIFY_MOD=1', 'bash ran', 'bash ran'])
})

// A non-error result is an exit 0, so a failure signature in its output is text the run printed.
test('a passing run whose output mentions an exit code is not reported as a failure', async ($, on) => {
  const stdout = `${VITEST_PASS}\n stdout | src/cli.test.ts > prints Exit code 1 on a bad flag`
  bash(on, { stdout })
  const ran = await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
  expect(ran.result).toMatchObject({ stdout })
})

// The tool read a nonzero exit as no error (grep's "no matches"): no summary says what that run did.
test('a nonzero exit the tool interpreted as no error is left whole', async ($, on) => {
  bash(on, { stdout: VITEST_PASS, returnCodeInterpretation: 'No matches found' })
  const ran = await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run' })
  expect(ran.result).toMatchObject({ stdout: VITEST_PASS })
})

test('a test file named inside quoted text is no test run', async ($, on) => {
  const stdout = ' Test Files  3 passed (3)'
  bash(on, { stdout })
  const ran = await $.tool.call({ tool: 'Bash', command: `node -e "console.log('src/a.test.ts', '${stdout}')"` })
  expect(ran.result).toMatchObject({ stdout })
})

test('a test run chained with another command keeps that command\'s output', async ($, on) => {
  const stdout = `${VITEST_PASS}\n src/a.ts | 2 +-\n 1 file changed, 1 insertion(+), 1 deletion(-)`
  bash(on, { stdout })
  const ran = await $.tool.call({ tool: 'Bash', command: 'pnpm vitest run && git diff --stat' })
  expect(ran.result).toMatchObject({ stdout })
})
