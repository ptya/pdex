import type { On } from 'claude-code'
import { expect, mock, test } from 'claude-code/testing'
import type { Engine } from 'claude-code/testing'

import { focusFromCommand, parseCounts } from '../status-band'

// count-tasks.sh's report for a multi-section ledger, as the script printed it.
const MULTI = `shape: multi-section
tasks_dir: docs/tasks
order: sequence
unit: file
sequence_file: docs/tasks/sequence.md
sections_named: 4
section_missing: F004-export.md
file: docs/tasks/F001-setup.md
file_counts: 2/2
criteria_counts: 1/1
heading: F001 Setup
heading_counts: 2/2
file: docs/tasks/F002-auth.md
file_counts: 2/4
criteria_counts: 1/2
heading: F002 Auth
heading_counts: 2/4
file: docs/tasks/F003-billing.md
file_counts: 0/1
heading: F003 Billing
heading_counts: 0/1
units_counted: 3
total_counts: 4/7
frontier: file docs/tasks/F002-auth.md
frontier_counts: 2/4
frontier_criteria: 1/2
first_open: docs/tasks/F002-auth.md:7
first_open_text: F002-013 Add refresh-token rotation
plan_doc: docs/tasks/F002-auth.md
`

type World = {
  counts: { exitCode: number; stdout: string }
  finalize: string
  status: string
  argvs?: string[][]
  // count-tasks.sh's answer to `--task <id>` and to `--section <name>`, by the value named.
  tasks?: Record<string, string>
  sections?: Record<string, string>
  // The project's one config is the personal one: a count told to read the project config finds none.
  isPersonalOnly?: boolean
}

// What the band's scripts and git answer, by the script each call names.
function world(on: On, w: World) {
  on('session.start', () => ({ cwd: '/project' }))
  on('process.run', ($, e) => {
    w.argvs?.push([...e.argv])
    const target = e.argv[1] ?? e.argv[0] ?? ''
    const named = (flag: string) => {
      const at = e.argv.indexOf(flag)
      return at < 0 ? undefined : (e.argv[at + 1] ?? '')
    }
    const task = named('--task')
    const section = named('--section')
    const answer = target.endsWith('count-tasks.sh')
      ? w.isPersonalOnly && e.argv.includes('--config')
        ? { exitCode: 3, stdout: '' }
        : task !== undefined
        ? { exitCode: 0, stdout: w.tasks?.[task] ?? `task_missing: ${task}\n` }
        : section !== undefined
          ? { exitCode: 0, stdout: w.sections?.[section] ?? 'units_counted: 0\ntotal_counts: 0/0\nfirst_open: (none)\n' }
          : w.counts
      : target.endsWith('finalize-stamp.sh')
        ? { exitCode: 0, stdout: w.finalize }
        : { exitCode: 0, stdout: w.status }
    return {
      value: { ...answer, stderr: '', isStdoutTruncated: false, isStderrTruncated: false },
    }
  })
  // The Bash tool beneath the plugin: a lookup the session runs answers as the script would.
  on('env.set', () => ({ value: undefined }))
  on('tool.call', { tool: 'Bash' }, () => ({ result: { stdout: '', stderr: '', interrupted: false } }))
  // A stand-in for another plugin's row at the same site: the host draws it beside the mod's.
  on('ui.render', { component: 'AbovePrompt' }, ($, e) => {
    const { Box } = $.ui.resolve(e)
    return h(Box, { key: 'engine' }) as never
  })
}

const BAND = {
  plugin: 'core-workflow',
  component: 'AbovePrompt',
  props: {
    hasSurvey: false,
    isWorking: false,
    maxRows: 10,
    bodyColumns: 120,
    scroll: { bodyRows: 10, offset: 0, contentRows: 0 },
    view: {},
  },
} as const

const base: World = {
  counts: { exitCode: 0, stdout: MULTI },
  finalize: 'finalize: unstamped docs/tasks/F002-auth.md — never finalized\n',
  status: ' M src/a.ts\n?? notes.md\n',
}

const start = ($: Engine) =>
  $.session.start({ cwd: '/project', surface: 'terminal', isInteractive: true } as never)

test('the frontier section, its next item and the stamp show above the prompt', async ($, on) => {
  mock.clock(on)
  world(on, base)
  await start($)

  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...BAND, surface })
    expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toBe(
      '▸ F002-auth 2/4 tasks · 1/2 criteria · next F002-013 Add refresh-token rotation',
    )
    const details = await ui.find({ type: 'Text', text: /overall/ })
    expect(details?.text).toBe(
      'finalized: unstamped · 4/7 overall · 2 uncommitted · 1 section(s) missing from the tasks folder',
    )
    expect(details?.props.color).toBe('yellow')
    // The host stamps each plugin's row with its `part`; only core-workflow's row is the band's own.
    type Drawn = { key?: unknown; props?: { key?: unknown }; part?: { plugin: string }; children?: unknown[] }
    const nodes = (n: unknown): Drawn[] =>
      typeof n === 'object' && n !== null ? [n as Drawn, ...((n as Drawn).children ?? []).flatMap(nodes)] : []
    const own = nodes(await ui.drawn()).find(n => n.part?.plugin === 'core-workflow')
    expect(own, 'the band draws a row of its own').toBeDefined()
    expect(nodes(own).some(n => (n.key ?? n.props?.key) === 'engine'), 'the band answers alone').toBe(false)
    await ui.unmount()
  }
})

test('a load with no session.start fills the band once a turn completes', async ($, on) => {
  mock.clock(on)
  world(on, base)
  on('session.cwd', () => ({ value: '/project' }))
  on('turn.complete', () => ({ text: '' }))

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect(await ui.find({ type: 'Text', text: /^▸/ })).toBeUndefined()

  await $.turn.complete({
    answer: '',
    durationMs: 0,
    isAborted: false,
    turnId: 't1',
    reason: 'answer',
    usage: null,
  } as never)
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toContain('F002-auth 2/4 tasks')
})

test('no config or task tracking switched off draws only the engine band', async ($, on) => {
  mock.clock(on)
  world(on, { ...base, counts: { exitCode: 4, stdout: '' } })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect(await ui.find({ type: 'Text', text: /^▸/ })).toBeUndefined()
  expect(await ui.find({ key: 'engine' })).toBeDefined()
})

test('a project whose tasks live in an outside tracker draws only the engine band', async ($, on) => {
  mock.clock(on)
  world(on, { ...base, counts: { exitCode: 6, stdout: 'tracker: [A-Z]+-[0-9]+\n' } })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect(await ui.find({ type: 'Text', text: /^▸/ })).toBeUndefined()
  expect(await ui.find({ type: 'Text', text: /missing|overall/ })).toBeUndefined()
  expect(await ui.find({ key: 'engine' })).toBeDefined()
})

test('a project whose only config is the personal one gets its counts, read through the lookup', async ($, on) => {
  mock.clock(on)
  const argvs: string[][] = []
  world(on, { ...base, isPersonalOnly: true, argvs })
  await start($)
  await $.tool.call({ tool: 'Bash', command: lookup('--task F003-001') })

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toContain('F002-auth 2/4 tasks')
  const counts = argvs.filter(argv => (argv[1] ?? '').endsWith('count-tasks.sh'))
  expect(counts.length).toBeGreaterThan(1)
  for (const argv of counts) expect(argv, 'count-tasks.sh finds the config itself').not.toContain('--config')
  for (const argv of counts) expect(argv.slice(2, 4), 'count-tasks.sh is told the project root').toEqual(['--project-root', '.'])
})

test('Hide holds until the frontier moves, and a ticked box brings it back', async ($, on) => {
  const clock = mock.clock(on)
  const w = { ...base }
  world(on, w)
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  await ui.press({ key: 'hide-status' })
  expect(await ui.find({ type: 'Text', text: /^▸/ })).toBeUndefined()

  w.status = ' M src/a.ts\n'
  await clock.advance(30_000)
  expect(await ui.find({ type: 'Text', text: /^▸/ }), 'an edit alone must not undo Hide').toBeUndefined()

  w.counts = { exitCode: 0, stdout: MULTI.replace(/2\/4/g, '3/4') }
  await clock.advance(30_000)
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toContain('F002-auth 3/4 tasks')
})

test('a due criterion is named ahead of the first open task', () => {
  const report = MULTI.replace(
    'units_counted: 3',
    'units_counted: 3\ncriteria_due: docs/tasks/F002-auth.md:13 refresh e2e',
  )
  expect(parseCounts(report).next).toEqual({ text: 'refresh e2e', isCriterion: true })
})

test('a due criterion keeps its whole text when its file path holds a space', () => {
  const report = MULTI.replace(
    'units_counted: 3',
    'units_counted: 3\ncriteria_due: docs/tasks/first part.md:7 ships in prod',
  )
  expect(parseCounts(report).next).toEqual({ text: 'ships in prod', isCriterion: true })
})

test('a finished ledger has no frontier', () => {
  const done = parseCounts(
    'unit: file\nfile: docs/tasks/A.md\nfile_counts: 2/2\ntotal_counts: 2/2\nfirst_open: (none)\n',
  )
  expect(done.frontier).toBeNull()
  expect(done.next).toBeNull()
  expect(done.overall).toEqual({ done: 2, total: 2 })
})

// count-tasks.sh's report for a single-index ledger whose title heading holds the closing criteria.
const TITLED = `shape: single-index
unit: heading
index_file: docs/tasks/index.md
file: docs/tasks/index.md
file_counts: 1/3
heading: Ledger
heading_counts: 0/0
criteria_counts: 0/1
heading: Phase 1
heading_counts: 1/2
heading: Phase 2
heading_counts: 0/1
units_counted: 3
total_counts: 1/3
frontier: heading Phase 1
frontier_counts: 1/2
first_open: docs/tasks/index.md:6
first_open_text: T-3 three
plan_doc: docs/tasks/index.md
`

test("the frontier is the unit count-tasks names, not the band's first open one", () => {
  expect(parseCounts(TITLED).frontier).toEqual({ name: 'Phase 1', done: 1, total: 2 })
})

test('a repeated heading name takes the counts its frontier lines carry', () => {
  const report = [
    'unit: heading',
    'file: docs/tasks/index.md',
    'file_counts: 1/2',
    'heading: Tasks',
    'heading_counts: 1/1',
    'heading: Tasks',
    'heading_counts: 0/1',
    'total_counts: 1/2',
    'totals_complete: no (1 file(s) could not be read — their boxes are in no count above)',
    'frontier: heading Tasks',
    'frontier_counts: 0/1',
    'first_open: docs/tasks/index.md:11',
    'first_open_text: T-2 two',
    '',
  ].join('\n')
  const parsed = parseCounts(report)
  expect(parsed.frontier).toEqual({ name: 'Tasks', done: 0, total: 1 })
  expect(parsed.isPartial).toBe(true)
})

// count-tasks.sh's report for a single-index ledger whose only open box is a criterion under no
// heading: the ledger itself is the frontier.
const LEDGER_DUE = `shape: single-index
unit: heading
index_file: docs/tasks/index.md
file: docs/tasks/index.md
file_counts: 2/2
criteria_counts: 0/1
heading: Phase 1
heading_counts: 1/1
heading: Phase 2
heading_counts: 1/1
units_counted: 2
total_counts: 2/2
frontier: file docs/tasks/index.md
frontier_counts: 2/2
frontier_criteria: 0/1
criteria_due: docs/tasks/index.md:3 ships in prod
first_open: (none)
plan_doc: docs/tasks/index.md
`

test('a criterion due under no heading heads the band, not "all complete"', async ($, on) => {
  mock.clock(on)
  world(on, { ...base, counts: { exitCode: 0, stdout: LEDGER_DUE } })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^[▸✓]/ }))?.text).toBe(
    '▸ index 2/2 tasks · 0/1 criteria · next criterion: ships in prod',
  )
})

test('a next item with no frontier is still shown', async ($, on) => {
  mock.clock(on)
  const report = 'unit: file\ntotal_counts: 0/1\nfirst_open: docs/tasks/A.md:3\nfirst_open_text: T-1 one\n'
  world(on, { ...base, counts: { exitCode: 0, stdout: report } })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^[▸✓]/ }))?.text).toBe('▸ next T-1 one')
})

test('git status runs without optional locks, so a concurrent commit never meets index.lock', async ($, on) => {
  mock.clock(on)
  const argvs: string[][] = []
  world(on, { ...base, argvs })
  await start($)

  const gits = argvs.filter(argv => argv[0] === 'git')
  expect(gits.length).toBeGreaterThan(0)
  for (const argv of gits) expect(argv[1]).toBe('--no-optional-locks')
})

test('a lookup names its task or section, across a skill call broken over lines', () => {
  const call = (args: string) =>
    `sh "\${CLAUDE_PLUGIN_ROOT}/skills/lead/scripts/count-tasks.sh" \\\n  --config .claude/workflow.config.json --project-root . ${args}`
  expect(focusFromCommand(call('--task TASK-008'))).toEqual({ kind: 'task', value: 'TASK-008' })
  expect(focusFromCommand(call('--task "TASK-008"'))).toEqual({ kind: 'task', value: 'TASK-008' })
  expect(focusFromCommand(call("--section 'Phase 2' --open-list"))).toEqual({ kind: 'section', value: 'Phase 2' })
  expect(focusFromCommand(call('')), 'a plain count names nothing').toBeNull()
  expect(focusFromCommand(`${call('--help')}`), '--help is no lookup').toBeNull()
  expect(focusFromCommand(`${call('--task A-1')} && ${call('--task A-2')}`)).toEqual({ kind: 'task', value: 'A-2' })
  expect(focusFromCommand('grep -n -- "--task" notes.md'), 'another command naming the flag').toBeNull()
})

const lookup = (args: string) =>
  `sh "/plugin/skills/lead/scripts/count-tasks.sh" --config .claude/workflow.config.json --project-root . ${args}`

// count-tasks.sh's report for `--section F003-billing.md` in the multi-section ledger above.
const BILLING = `shape: multi-section
unit: file
section_filter: F003-billing.md
file: docs/tasks/F003-billing.md
file_counts: 0/1
units_counted: 1
total_counts: 0/1
frontier: file docs/tasks/F003-billing.md
frontier_counts: 0/1
first_open: docs/tasks/F003-billing.md:5
first_open_text: **Goal:** the first box
plan_doc: docs/tasks/F003-billing.md
`

const parallel: World = {
  ...base,
  tasks: { 'F003-001': 'task: docs/tasks/F003-billing.md:5 open **Goal:** the first box\n' },
  sections: { 'F003-billing.md': BILLING },
}

test("a session's task lookup heads its band, and the sequence's next item moves to the details", async ($, on) => {
  mock.clock(on)
  world(on, parallel)
  await start($)
  await $.tool.call({ tool: 'Bash', command: lookup('--task F003-001') })

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toBe(
    '▸ F003-billing 0/1 tasks · this session: F003-001 **Goal:** the first box',
  )
  expect((await ui.find({ type: 'Text', text: /overall/ }))?.text).toBe(
    'finalized: unstamped · 4/7 overall · 2 uncommitted · 1 section(s) missing from the tasks folder · sequence next: F002-013 Add refresh-token rotation',
  )
})

test("a subagent's lookup leaves the session's band on the frontier", async ($, on) => {
  mock.clock(on)
  world(on, parallel)
  await start($)
  await $.tool.call({ tool: 'Bash', command: lookup('--task F003-001'), agentId: 'explore-1' } as never)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toContain('next F002-013')
})

test("once the session's task is ticked the band falls back to the frontier", async ($, on) => {
  const clock = mock.clock(on)
  const w: World = { ...parallel, tasks: { ...parallel.tasks } }
  world(on, w)
  await start($)
  await $.tool.call({ tool: 'Bash', command: lookup('--task F003-001') })

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toContain('this session: F003-001')

  w.tasks = { 'F003-001': 'task: docs/tasks/F003-billing.md:5 done **Goal:** the first box\n' }
  await clock.advance(30_000)
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toBe(
    '▸ F002-auth 2/4 tasks · 1/2 criteria · next F002-013 Add refresh-token rotation',
  )
})

test('a section lookup shows that section and its first open item', async ($, on) => {
  mock.clock(on)
  world(on, parallel)
  await start($)
  await $.tool.call({ tool: 'Bash', command: lookup('--section F003-billing.md') })

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toBe(
    '▸ F003-billing 0/1 tasks · this session: **Goal:** the first box',
  )
})

test('where a section is a heading, a task lookup shows the task without section counts', async ($, on) => {
  mock.clock(on)
  world(on, {
    ...base,
    counts: { exitCode: 0, stdout: TITLED },
    tasks: { 'T-3': 'task: docs/tasks/index.md:9 open T-3 three\n' },
  })
  await start($)
  await $.tool.call({ tool: 'Bash', command: lookup('--task T-3') })

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toBe('▸ this session: T-3 three')
})

test('an ambiguous or missing task id leaves the band on the frontier', async ($, on) => {
  mock.clock(on)
  world(on, {
    ...parallel,
    tasks: { T: 'task: docs/tasks/A.md:3 open T one\ntask: docs/tasks/B.md:3 open T two\n' },
  })
  await start($)
  await $.tool.call({ tool: 'Bash', command: lookup('--task T') })
  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toContain('next F002-013')

  await $.tool.call({ tool: 'Bash', command: lookup('--task NOPE-1') })
  expect((await ui.find({ type: 'Text', text: /^▸/ }))?.text).toContain('next F002-013')
})
