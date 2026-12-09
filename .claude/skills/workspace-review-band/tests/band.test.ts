import type { On } from 'claude-code'
import { expect, mock, test } from 'claude-code/testing'

const ROOT = '/repo'
const SKILLS = 'plugins/core-workflow/skills'
const STAMP_AT = 10_000

type World = {
  mtimes: Record<string, number>
  status: string
  log: string
  stamp?: string
  blobs?: Record<string, string>
  links?: string[]
  argvs?: string[][]
}

const SUBCOMMANDS = ['rev-parse', 'status', 'log', 'hash-object']
const HEADER = 'workspace-review 1'
const HASH_A = 'a'.repeat(40)
const HASH_B = 'b'.repeat(40)

// `mtimes` holds every path that exists, relative to ROOT; any other path stats as missing.
// An absent `stamp` reads as missing; a path `blobs` lacks hashes to a value no stamp holds.
function world(on: On, w: World) {
  on('session.start', () => ({ cwd: ROOT }))
  // The engine's own band, drawn wherever the mod hands the render on.
  on('ui.render', { component: 'AbovePrompt' }, ($, e) => {
    const { Box } = $.ui.resolve(e)
    return h(Box, { key: 'engine' })
  })
  on('fs.stat', ($, e) => {
    const at = w.mtimes[e.path.slice(ROOT.length + 1)]
    if (at === undefined) return { deny: `ENOENT: ${e.path}` }
    const isLink = w.links?.includes(e.path.slice(ROOT.length + 1)) ?? false
    return { value: { kind: isLink ? 'other' : 'file', size: 0, mtimeMs: at, isLink } }
  })
  on('fs.read', ($, e) => {
    if (e.path !== `${ROOT}/.claude/.workspace-review-stamp` || w.stamp === undefined) {
      return { deny: `ENOENT: ${e.path}` }
    }
    return { value: w.stamp }
  })
  on('process.run', ($, e) => {
    w.argvs?.push([...e.argv])
    const sub = e.argv.find(arg => SUBCOMMANDS.includes(arg))
    const hashes = (e.init?.stdin ?? '')
      .split('\n')
      .filter(Boolean)
      .map(path => `${w.blobs?.[path] ?? 'f'.repeat(40)}\n`)
      .join('')
    const stdout =
      sub === 'rev-parse'
        ? `${ROOT}\n`
        : sub === 'status'
          ? w.status
          : sub === 'log'
            ? w.log
            : sub === 'hash-object'
              ? hashes
              : ''
    return {
      value: { exitCode: 0, stdout, stderr: '', isStdoutTruncated: false, isStderrTruncated: false },
    }
  })
}

const base = {
  [SKILLS]: 1,
  [`${SKILLS}/plan`]: 1,
  '.claude/.workspace-review-stamp': STAMP_AT,
}

const BAND = {
  plugin: 'workspace-review-band',
  component: 'AbovePrompt',
  props: {
    hasSurvey: false,
    isWorking: false,
    maxRows: 10,
    bodyColumns: 100,
    scroll: { bodyRows: 10, offset: 0, contentRows: 0 },
  },
} as const

async function start($: Parameters<Parameters<typeof test>[1]>[0]) {
  await $.session.start({ cwd: ROOT, surface: 'terminal', isInteractive: true } as never)
}

test('an edit the stamp lacks shows; one whose hash it holds does not', async ($, on) => {
  mock.clock(on)
  world(on, {
    mtimes: { ...base, [`${SKILLS}/plan/SKILL.md`]: STAMP_AT + 1, [`${SKILLS}/plan/old.md`]: 5 },
    status: ` M ${SKILLS}/plan/SKILL.md\0 M ${SKILLS}/plan/old.md\0`,
    log: '',
    stamp: `${HEADER}\n${HASH_A}\t${SKILLS}/plan/old.md\n`,
    blobs: { [`${SKILLS}/plan/old.md`]: HASH_A },
  })
  await start($)

  for (const surface of ['terminal', 'desktop'] as const) {
    const ui = await $.ui.mount({ ...BAND, surface })
    expect((await ui.find({ type: 'Text', text: /changed since/ }))?.text).toContain('1 skill file')
    expect((await ui.find({ type: 'Text', text: /SKILL\.md/ }))?.text).not.toContain('old.md')
    await ui.unmount()
  }
})

test('a change committed after the stamp shows as committed', async ($, on) => {
  mock.clock(on)
  world(on, {
    mtimes: { ...base, [`${SKILLS}/plan/SKILL.md`]: STAMP_AT + 1 },
    status: '',
    log: `${SKILLS}/plan/SKILL.md\n`,
    stamp: `${HEADER}\n${HASH_A}\t${SKILLS}/plan/SKILL.md\n`,
    blobs: { [`${SKILLS}/plan/SKILL.md`]: HASH_B },
  })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /changed since/ }))?.text).toContain('1 already committed')
})

test('a reviewed-then-committed change stays quiet', async ($, on) => {
  mock.clock(on)
  world(on, {
    mtimes: { ...base, [`${SKILLS}/plan/SKILL.md`]: STAMP_AT - 1 },
    status: '',
    log: `${SKILLS}/plan/SKILL.md\n`,
    stamp: `${HEADER}\n${HASH_A}\t${SKILLS}/plan/SKILL.md\n`,
    blobs: { [`${SKILLS}/plan/SKILL.md`]: HASH_A },
  })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect(await ui.find({ type: 'Text', text: /changed since/ })).toBeUndefined()
})

test('a rename counts its new path once and never its old one', async ($, on) => {
  mock.clock(on)
  world(on, {
    mtimes: { ...base, [`${SKILLS}/plan/new.md`]: STAMP_AT + 1 },
    status: `R  ${SKILLS}/plan/new.md\0${SKILLS}/plan/old.md\0`,
    log: '',
    stamp: `${HEADER}\n${HASH_A}\t${SKILLS}/plan/old.md\n`,
  })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  const paths = (await ui.find({ type: 'Text', text: /new\.md/ }))?.text ?? ''
  expect(paths).not.toContain('old.md')
})

test('Hide quiets the band until the list changes', async ($, on) => {
  const clock = mock.clock(on)
  const w = {
    mtimes: { ...base, [`${SKILLS}/plan/SKILL.md`]: STAMP_AT + 1 } as Record<string, number>,
    status: ` M ${SKILLS}/plan/SKILL.md\0`,
    log: '',
    stamp: `${HEADER}\n`,
  }
  world(on, w)
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  await ui.press({ key: 'hide' })
  expect(await ui.find({ type: 'Text', text: /changed since/ })).toBeUndefined()

  w.mtimes[`${SKILLS}/plan/second.md`] = STAMP_AT + 2
  w.status += `?? ${SKILLS}/plan/second.md\0`
  await clock.advance(20_000)
  expect((await ui.find({ type: 'Text', text: /changed since/ }))?.text).toContain('2 skill file')
})

test('outside this repo the band draws nothing', async ($, on) => {
  mock.clock(on)
  world(on, { mtimes: {}, status: '', log: '' })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect(await ui.find({ type: 'Text', text: /changed since/ })).toBeUndefined()
})

test('a file touched after the stamp with the hash the stamp holds stays quiet', async ($, on) => {
  mock.clock(on)
  world(on, {
    mtimes: { ...base, [`${SKILLS}/plan/SKILL.md`]: STAMP_AT + 1 },
    status: ` M ${SKILLS}/plan/SKILL.md\0`,
    log: `${SKILLS}/plan/SKILL.md\n`,
    stamp: `${HEADER}\n${HASH_A}\t${SKILLS}/plan/SKILL.md\n`,
    blobs: { [`${SKILLS}/plan/SKILL.md`]: HASH_A },
  })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect(await ui.find({ type: 'Text', text: /changed since/ })).toBeUndefined()
})

test('a file older than the stamp shows when the stamp holds another hash for it', async ($, on) => {
  mock.clock(on)
  world(on, {
    mtimes: { ...base, [`${SKILLS}/plan/SKILL.md`]: STAMP_AT - 1 },
    status: ` M ${SKILLS}/plan/SKILL.md\0`,
    log: '',
    stamp: `${HEADER}\n${HASH_A}\t${SKILLS}/plan/SKILL.md\n`,
    blobs: { [`${SKILLS}/plan/SKILL.md`]: HASH_B },
  })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /changed since/ }))?.text).toContain('1 skill file')
})

test('a deletion shows when the stamp holds a line for it, and only then', async ($, on) => {
  mock.clock(on)
  world(on, {
    mtimes: base,
    status: ` D ${SKILLS}/plan/gone.md\0 D ${SKILLS}/plan/never.md\0`,
    log: '',
    stamp: `${HEADER}\n${HASH_A}\t${SKILLS}/plan/gone.md\n`,
  })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /changed since/ }))?.text).toContain('1 skill file')
  const paths = (await ui.find({ type: 'Text', text: /\.md/ }))?.text
  expect(paths).toContain('plan/gone.md')
  expect(paths).not.toContain('never.md')
})

test('a stamp without its first line passes nothing', async ($, on) => {
  mock.clock(on)
  world(on, {
    mtimes: { ...base, [`${SKILLS}/plan/SKILL.md`]: STAMP_AT - 1 },
    status: ` M ${SKILLS}/plan/SKILL.md\0 D ${SKILLS}/plan/gone.md\0`,
    log: '',
    stamp: `${HASH_A}\t${SKILLS}/plan/SKILL.md\n`,
    blobs: { [`${SKILLS}/plan/SKILL.md`]: HASH_A },
  })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /changed since/ }))?.text).toContain('2 skill file')
})

test('a symbolic link shows, as the band cannot hash its link text', async ($, on) => {
  mock.clock(on)
  world(on, {
    mtimes: { ...base, [`${SKILLS}/plan/link.md`]: STAMP_AT - 1 },
    status: `?? ${SKILLS}/plan/link.md\0`,
    log: '',
    stamp: `${HEADER}\n${HASH_A}\t${SKILLS}/plan/link.md\n`,
    blobs: { [`${SKILLS}/plan/link.md`]: HASH_A },
    links: [`${SKILLS}/plan/link.md`],
  })
  await start($)

  const ui = await $.ui.mount({ ...BAND, surface: 'terminal' })
  expect((await ui.find({ type: 'Text', text: /changed since/ }))?.text).toContain('1 skill file')
})

test('every git call runs without optional locks, so a concurrent commit never meets index.lock', async ($, on) => {
  mock.clock(on)
  const argvs: string[][] = []
  world(on, {
    mtimes: { ...base, [`${SKILLS}/plan/SKILL.md`]: STAMP_AT + 1 },
    status: ` M ${SKILLS}/plan/SKILL.md\0`,
    log: `${SKILLS}/plan/SKILL.md\n`,
    argvs,
  })
  await start($)

  expect(argvs.map(argv => argv.find(arg => SUBCOMMANDS.includes(arg)))).toEqual(SUBCOMMANDS)
  for (const argv of argvs) expect(argv.slice(0, 2)).toEqual(['git', '--no-optional-locks'])
})
