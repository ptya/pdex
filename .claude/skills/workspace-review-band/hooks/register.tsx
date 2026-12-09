import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Unreviewed } from '../types'

const SKILLS = 'plugins/core-workflow/skills'
const STAMP = '.claude/.workspace-review-stamp'
const SHOWN = 3

const unreviewed = atom({ plugin: 'workspace-review-band', key: 'unreviewed' } as const, [])
const hiddenFor = atom({ plugin: 'workspace-review-band', key: 'hiddenFor' } as const, null)

const signature = (list: Unreviewed[]) =>
  list.map(one => `${one.isCommitted ? 'c' : 'w'}:${one.path}`).join('\n')

async function mtime($: EngineInterface, path: string): Promise<number | null> {
  try {
    return (await $.fs.stat(path)).mtimeMs
  } catch {
    return null
  }
}

// Without --no-optional-locks a status may take .git/index.lock, failing a concurrent commit.
async function git($: EngineInterface, root: string, args: string[], stdin?: string): Promise<string> {
  const ran = await $.process.run(['git', '--no-optional-locks', '-C', root, ...args], { stdin })
  return ran.exitCode === 0 ? ran.stdout : ''
}

// The `<blob hash><TAB><path>` lines .claude/hooks/review-stamp.sh writes; null for a stamp that
// is missing or lacks the first line, which passes nothing.
async function stampLines($: EngineInterface, root: string): Promise<Set<string> | null> {
  let text: string
  try {
    text = await $.fs.read(`${root}/${STAMP}`)
  } catch {
    return null
  }
  const [first, ...lines] = text.split('\n')
  return first === 'workspace-review 1' ? new Set(lines.filter(Boolean)) : null
}

async function kind($: EngineInterface, path: string): Promise<'file' | 'link' | null> {
  try {
    return (await $.fs.stat(path)).isLink ? 'link' : 'file'
  } catch {
    return null
  }
}

// The blob `git add` would stage for each file; none at all when git fails.
async function blobs($: EngineInterface, root: string, files: string[]): Promise<Map<string, string>> {
  if (files.length === 0) return new Map()
  const out = await git($, root, ['hash-object', '--stdin-paths'], `${files.join('\n')}\n`)
  const hashes = out.split('\n').filter(Boolean)
  return hashes.length === files.length ? new Map(files.map((path, i) => [path, hashes[i] ?? ''])) : new Map()
}

// `git status -z` entries are `XY path`; a rename or copy is followed by its old path as a bare
// entry, which names nothing left in the tree.
function workingTree(out: string): string[] {
  const entries = out.split('\0').filter(Boolean)
  const paths: string[] = []
  for (let i = 0; i < entries.length; i++) {
    const entry = entries[i] ?? ''
    paths.push(entry.slice(3))
    if (/[RC]/.test(entry.slice(0, 2))) i++
  }
  return paths
}

// The content rule of .claude/hooks/check-workspace-review.sh, over the working tree and over files
// a commit after the stamp's time touched, so an edit committed inside one turn still shows.
export async function scan($: EngineInterface, cwd: string): Promise<Unreviewed[]> {
  const root = (await git($, cwd, ['rev-parse', '--show-toplevel'])).trim()
  if (root === '' || (await mtime($, `${root}/${SKILLS}`)) === null) return []

  const stamp = await mtime($, `${root}/${STAMP}`)
  const uncommitted = workingTree(
    await git($, root, ['status', '--porcelain', '-z', '-uall', '--', SKILLS]),
  )
  const committed =
    stamp === null
      ? []
      : (
          await git($, root, [
            'log',
            `--since=@${Math.floor(stamp / 1000)}`,
            '--name-only',
            '--format=',
            '--',
            SKILLS,
          ])
        )
          .split('\n')
          .filter(Boolean)

  const candidates = new Map<string, boolean>()
  for (const path of committed) candidates.set(path, true)
  for (const path of uncommitted) candidates.set(path, false)

  const lines = await stampLines($, root)
  const recorded = new Set([...(lines ?? [])].map(line => line.slice(line.indexOf('\t') + 1)))
  const paths = [...candidates.keys()].filter(path => path.startsWith(`${SKILLS}/`))
  const kinds = await Promise.all(paths.map(path => kind($, `${root}/${path}`)))
  // A symbolic link gets no hash, so it always shows: hash-object reads through it, while the
  // stamp holds the hash of its link text.
  const hashes = await blobs($, root, paths.filter((_, i) => kinds[i] === 'file'))

  const found: Unreviewed[] = []
  paths.forEach((path, i) => {
    const isReviewed =
      lines !== null &&
      (kinds[i] === null ? !recorded.has(path) : lines.has(`${hashes.get(path)}\t${path}`))
    if (!isReviewed) found.push({ path, isCommitted: candidates.get(path) ?? false })
  })
  return found.sort((a, b) => a.path.localeCompare(b.path))
}

async function refresh($: EngineInterface, cwd: string) {
  const before = await read($, unreviewed)
  const after = await scan($, cwd)
  if (signature(after) === signature(before)) return

  await update($, unreviewed, () => after)
  const newlyCommitted = after.filter(
    one => one.isCommitted && !before.some(was => was.isCommitted && was.path === one.path),
  )
  if (newlyCommitted.length > 0) {
    $.ui.toast(
      `${newlyCommitted.length} skill file(s) committed without a /workspace-review since the change`,
    )
  }
}

let cwd = ''
let isTicking = false

// Runs on whichever event reaches the module first, so a load that raises no session.start
// still gets its folder and its timer.
async function start($: EngineInterface, sessionCwd?: string) {
  if (cwd === '') cwd = sessionCwd ?? (await $.session.cwd())
  if (!isTicking) {
    isTicking = true
    // Edits made outside this session (an editor, another agent) never raise a turn here.
    $.clock.every(20_000, () => refresh($, cwd))
  }
}

export const register: Register = on => {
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

  // Answers alone: core-workflow's status band answers the same site alone, and a tree wrapping
  // next(e)'s is not guaranteed to validate. Where both have something to show, the host draws both rows.
  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const list = await read($, unreviewed)
    if (e.props.hasSurvey || list.length === 0 || (await read($, hiddenFor)) === signature(list)) {
      return next(e)
    }

    const { Box, Button, Text } = $.ui.resolve(e)
    const committed = list.filter(one => one.isCommitted).length
    const shown = list.slice(0, SHOWN).map(one => one.path.slice(SKILLS.length + 1))
    const rest = list.length - shown.length

    return (
      <Box flexDirection="column" width={e.props.bodyColumns}>
        <Box>
          <Text color="yellow">
            {list.length} skill file(s) changed since the last /workspace-review
            {committed > 0 ? `, ${committed} already committed` : ''}{' '}
          </Text>
          <Button
            key="hide"
            label="Hide"
            onPress={() => update($, hiddenFor, () => signature(list))}
          />
        </Box>
        <Text dimColor wrap="truncate-end">
          {shown.join('  ')}
          {rest > 0 ? `  … and ${rest} more` : ''}
        </Text>
      </Box>
    )
  })
}
