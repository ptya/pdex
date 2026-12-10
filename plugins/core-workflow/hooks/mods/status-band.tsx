import { atom, read, update } from 'claude-code'
import type { EngineInterface, On } from 'claude-code'

import type { FocusRef, ProjectStatus, StatusFocus, StatusSection } from '../../types'

const status = atom({ plugin: 'core-workflow', key: 'status' } as const, null)
const hiddenFor = atom({ plugin: 'core-workflow', key: 'statusHiddenFor' } as const, null)
const focus = atom({ plugin: 'core-workflow', key: 'statusFocus' } as const, null)

const FINALIZED = ['fresh', 'stale', 'unstamped', 'not-a-spec'] as const

// The uncommitted count is left out, so an edit alone never brings a hidden band back.
export const statusSignature = (s: ProjectStatus) =>
  JSON.stringify([s.frontier, s.next, s.finalized, s.missingSections, s.focus])

const fraction = (value: string) => {
  const [done = 0, total = 0] = value.split('/').map(Number)
  return { done, total }
}

type Counts = Omit<ProjectStatus, 'finalized' | 'uncommitted' | 'focus'> & {
  planDoc: string | null
  unit: string | null
}

// Reads count-tasks.sh's report by its documented line contract (its --help, "Report"). The frontier
// is the unit its `frontier:` lines name; the band never picks one itself.
export function parseCounts(report: string): Counts {
  let frontier: StatusSection | null = null
  let firstOpen: string | null = null
  let criterionDue: string | null = null
  let planDoc: string | null = null
  let unit: string | null = null
  let overall = { done: 0, total: 0 }
  let missingSections = 0
  let isPartial = false

  for (const line of report.split('\n')) {
    const at = line.indexOf(': ')
    if (at < 0) continue
    const key = line.slice(0, at)
    const value = line.slice(at + 2)

    if (key === 'unit') unit = value
    else if (key === 'frontier') {
      const kind = value.slice(0, value.indexOf(' '))
      const name = value.slice(kind.length + 1)
      const shown = kind === 'file' ? name.slice(name.lastIndexOf('/') + 1).replace(/\.md$/, '') : name
      frontier = { name: shown, done: 0, total: 0 }
    } else if (key === 'frontier_counts' && frontier) Object.assign(frontier, fraction(value))
    else if (key === 'frontier_criteria' && frontier) {
      const { done, total } = fraction(value)
      frontier.criteria = { met: done, total }
    } else if (key === 'section_missing') missingSections++
    else if (key === 'totals_complete') isPartial = true
    else if (key === 'total_counts') overall = fraction(value)
    else if (key === 'criteria_due' && criterionDue === null) {
      // `<file>:<line> <text>`, and the file's path may hold a space.
      criterionDue = value.match(/:\d+ (.*)$/)?.[1] ?? value
    } else if (key === 'first_open_text') firstOpen = value
    else if (key === 'plan_doc' && planDoc === null) planDoc = value
  }

  const next =
    criterionDue !== null
      ? { text: criterionDue, isCriterion: true }
      : firstOpen !== null
        ? { text: firstOpen, isCriterion: false }
        : null
  return { frontier, next, overall, missingSections, isPartial, planDoc, unit }
}

// The task a `--task` run found, by its documented `task:` line. More than one is an ambiguous id.
export function parseTask(report: string) {
  const found = report
    .split('\n')
    .filter(line => line.startsWith('task: '))
    .map(line => line.slice(6).match(/^(.*?):\d+ (open|done) (.*)$/))
  const [one] = found
  if (found.length !== 1 || !one) return null
  return { file: one[1] ?? '', isOpen: one[2] === 'open', text: one[3] ?? '' }
}

// The lookup a Bash command makes: the last count-tasks.sh call in it that names a task or section.
export function focusFromCommand(command: string): FocusRef | null {
  let ref: FocusRef | null = null
  // A skill's call spans lines that end in a backslash.
  const joined = command.replace(/\\\r?\n/g, ' ')
  for (const call of joined.matchAll(/count-tasks\.sh["']?((?:[ \t]+(?:"[^"]*"|'[^']*'|[^\s"';&|]+))*)/g)) {
    const words = [...(call[1] ?? '').matchAll(/"([^"]*)"|'([^']*)'|(\S+)/g)].map(w => w[1] ?? w[2] ?? w[3] ?? '')
    if (words.includes('--help')) continue
    for (const kind of ['task', 'section'] as const) {
      const value = words[words.indexOf(`--${kind}`) + 1]
      if (words.includes(`--${kind}`) && value) ref = { kind, value }
    }
  }
  return ref
}

// null wherever count-tasks.sh exits nonzero: no config, `docs.tasks: null`, tasks kept in an
// outside tracker (exit 6, no ledger to count), or a count it could not make, which the band leaves out.
export async function readStatus(
  $: EngineInterface,
  cwd: string,
  ref: FocusRef | null = null,
): Promise<ProjectStatus | null> {
  const counted = await countTasks($, cwd, [])
  if (counted.exitCode !== 0) return null
  const { planDoc, unit, ...counts } = parseCounts(counted.stdout)
  const finalized = await stampOf($, cwd, planDoc)

  // Without --no-optional-locks a status may take .git/index.lock, failing a concurrent commit.
  const git = await $.process.run(['git', '--no-optional-locks', 'status', '--porcelain'], { cwd })
  const uncommitted = git.exitCode === 0 ? git.stdout.split('\n').filter(Boolean).length : 0

  const focused = ref === null ? null : await readFocus($, cwd, ref, unit)
  return { ...counts, finalized, uncommitted, focus: focused }
}

async function countTasks($: EngineInterface, cwd: string, args: string[]) {
  return $.process.run(
    [
      'sh',
      `${$.plugin.root}/skills/lead/scripts/count-tasks.sh`,
      '--project-root',
      '.',
      ...args,
    ],
    { cwd },
  )
}

async function stampOf($: EngineInterface, cwd: string, planDoc: string | null) {
  if (planDoc === null) return null
  const checked = await $.process.run(
    ['sh', `${$.plugin.root}/skills/finalize-plan/scripts/finalize-stamp.sh`, '--check', planDoc],
    { cwd },
  )
  const word = checked.stdout.match(/^finalize: (\S+)/)?.[1]
  return FINALIZED.find(one => one === word) ?? null
}

// null once the session's item is done or no longer found: the band falls back to the frontier.
async function readFocus(
  $: EngineInterface,
  cwd: string,
  ref: FocusRef,
  unit: string | null,
): Promise<StatusFocus | null> {
  if (ref.kind === 'section') {
    const counted = await countTasks($, cwd, ['--section', ref.value])
    if (counted.exitCode !== 0) return null
    const { frontier, next, planDoc } = parseCounts(counted.stdout)
    return next === null ? null : { ref, section: frontier, next, finalized: await stampOf($, cwd, planDoc) }
  }

  const looked = await countTasks($, cwd, ['--task', ref.value])
  const task = looked.exitCode === 0 ? parseTask(looked.stdout) : null
  if (task === null || !task.isOpen) return null
  const next = { text: task.text, isCriterion: false }
  // Where a section is a heading, the file holds every section, and no --section names this one.
  if (unit !== 'file') return { ref, section: null, next, finalized: null }

  const counted = await countTasks($, cwd, ['--section', task.file.slice(task.file.lastIndexOf('/') + 1)])
  const section = counted.exitCode === 0 ? parseCounts(counted.stdout).frontier : null
  return { ref, section, next, finalized: await stampOf($, cwd, task.file) }
}

async function refresh($: EngineInterface, cwd: string) {
  const now = await readStatus($, cwd, await read($, focus))
  const was = await read($, status)
  if (JSON.stringify(now) !== JSON.stringify(was)) await update($, status, () => now)
}

let cwd = ''
let isTicking = false

// Runs on whichever event reaches the module first, so a load that raises no session.start
// still gets its folder and its timer.
async function start($: EngineInterface, sessionCwd?: string) {
  if (cwd === '') cwd = sessionCwd ?? (await $.session.cwd())
  if (!isTicking) {
    isTicking = true
    // A ledger ticked from outside this session never raises a turn here.
    $.clock.every(30_000, () => refresh($, cwd))
  }
}

export function statusBand(on: On) {
  on('session.start', async ($, e, next) => {
    const started = await next(e)
    await start($, e.cwd)
    await refresh($, cwd)
    return started
  })

  on('turn.complete', async ($, e, next) => {
    const done = await next(e)
    if (e.agentId !== undefined) return done
    await start($)
    await refresh($, cwd)
    return done
  })

  // The session's own lookup names what it works on, so parallel sessions each show their own.
  on('tool.call', { tool: 'Bash' }, async ($, e, next) => {
    const ran = await next(e)
    if (e.agentId !== undefined || ran.deny !== undefined || ran.isError) return ran
    const ref = focusFromCommand(e.command)
    if (ref !== null) {
      await update($, focus, () => ref)
      await start($)
      await refresh($, cwd)
    }
    return ran
  }).catch(($, e, next) => next(e)) // never refuses: the band only reads the call

  // Answers alone rather than wrapping next(e)'s tree: what the engine draws there is not
  // guaranteed to be a child a Box takes, and a tree that fails validation is not drawn at all.
  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const s = await read($, status)
    if (e.props.hasSurvey || s === null || (await read($, hiddenFor)) === statusSignature(s)) {
      return next(e)
    }

    const { Box, Button, Text } = $.ui.resolve(e)
    const { focus: mine } = s
    const frontier = mine ? mine.section : s.frontier
    const item = mine ? mine.next : s.next
    const finalized = mine ? mine.finalized : s.finalized
    // A box that does not name its task (`**Goal:** …` under an `TASK-008:` heading) gets the id looked up.
    const named =
      mine?.ref.kind === 'task' && item && !item.text.includes(mine.ref.value)
        ? `${mine.ref.value} ${item.text}`
        : item?.text
    const headline =
      frontier === null && item === null
        ? '✓ All tracked sections complete'
        : `▸ ${[
            frontier && `${frontier.name} ${frontier.done}/${frontier.total} tasks`,
            frontier?.criteria && `${frontier.criteria.met}/${frontier.criteria.total} criteria`,
            item && `${mine ? 'this session: ' : 'next '}${item.isCriterion ? 'criterion: ' : ''}${named}`,
          ]
            .filter(Boolean)
            .join(' · ')}`
    const details = [
      finalized && `finalized: ${finalized}`,
      `${s.overall.done}/${s.overall.total} overall${s.isPartial ? ' (partial)' : ''}`,
      s.uncommitted > 0 ? `${s.uncommitted} uncommitted` : 'clean',
      s.missingSections > 0 && `${s.missingSections} section(s) missing from the tasks folder`,
      mine && s.next && s.next.text !== mine.next.text && `sequence next: ${s.next.text}`,
    ]
      .filter(Boolean)
      .join(' · ')

    const tone = finalized === 'stale' || finalized === 'unstamped' ? { color: 'yellow' } : { dimColor: true }

    return (
      <Box flexDirection="column" width={e.props.bodyColumns}>
        <Box>
          <Box flexGrow={1}>
            <Text wrap="truncate-end">{headline}</Text>
          </Box>
          <Button
            key="hide-status"
            label="Hide"
            onPress={() => update($, hiddenFor, () => statusSignature(s))}
          />
        </Box>
        <Text {...tone} wrap="truncate-end">
          {details}
        </Text>
      </Box>
    )
  })
}
