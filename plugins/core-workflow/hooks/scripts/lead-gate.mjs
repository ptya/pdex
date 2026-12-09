// PreToolUse (Bash) worker for lead-gate.sh. Reads the payload on stdin and the config at argv[2]. A main-session
// command that is exactly `sh <dir>/skills/lead/scripts/lead-mode.sh on|off`, alone or beside the same call with
// `--help`, creates or removes the session's lead mode marker. While the marker exists, it prints `block` when a
// simple command of the Bash command is heavy.
// It prints nothing otherwise, and nothing on any error, so an error lets the command run.
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { commandSegments, PREFIX_WORD } from './lib-verify-summarize.mjs'

const LEAD_MODE = /(?:^|\/)skills\/lead\/scripts\/lead-mode\.sh$/
const VALIDATOR = /(?:^|\/)tools\/validate\/cli\.ts$/
const ASSIGNMENT = /^[A-Za-z_][A-Za-z0-9_]*=/
const HELP = new Set(['--help', '-h'])

try {
  if (decide()) process.stdout.write('block\n')
} catch {
  // Fails open: the command runs.
}

function decide() {
  const input = JSON.parse(readFileSync(0, 'utf8'))
  if (String(input.agent_id ?? '') !== '') return false
  const command = input.tool_input?.command
  if (typeof command !== 'string') return false

  const segments = commandSegments(command.trim(), { quoted: true })
  const session = String(input.session_id ?? '').replace(/\W/g, '')
  const marker = session ? join(tmpdir(), 'core-workflow-lead', session) : ''

  const toggle = switchWord(segments, command)
  if (toggle) {
    if (!marker) return false
    if (toggle === 'on') {
      mkdirSync(join(tmpdir(), 'core-workflow-lead'), { recursive: true })
      writeFileSync(marker, '')
    } else rmSync(marker, { force: true })
    return false
  }
  if (!marker || !existsSync(marker)) return false

  const config = JSON.parse(readFileSync(process.argv[2], 'utf8'))
  const runner = typeof config?.runner === 'string' ? (commandSegments(config.runner, { quoted: true })[0] ?? []) : []
  const prefixes = heavyPrefixes(config)
    .map((prefix) => ({ ...prefix, words: bare(prefix.words, runner) }))
    .filter((prefix) => prefix.words.length)
  return segments.some((words) => isHeavy(bare(words, runner), prefixes))
}

function switchWord(segments, command) {
  // After `--help ||` the switch does not run, and the segments no longer show the operator.
  if (segments.length > 1 && command.includes('|')) return ''
  const args = segments.map((words) => (words.length === 3 && words[0] === 'sh' && LEAD_MODE.test(words[1]) ? words[2] : ''))
  const switches = args.filter((arg) => arg === 'on' || arg === 'off')
  return switches.length === 1 && args.every((arg) => arg === '--help' || arg === switches[0]) ? switches[0] : ''
}

// The word lists of commands.check, commands.test and each hooks.leadCommands entry; a value that is not one
// simple command is no prefix. `folder` is true for a leadCommands entry whose last word ends in /.
// Throws on a leadCommands that is not an array of non-empty strings.
function heavyPrefixes(config) {
  const lead = config?.hooks?.leadCommands
  if (lead !== undefined && !(Array.isArray(lead) && lead.every((entry) => typeof entry === 'string' && entry.trim())))
    throw new Error('hooks.leadCommands is not an array of non-empty strings')
  const commands = config?.commands
  return [commands?.check, commands?.test]
    .filter((value) => typeof value === 'string' && value.trim())
    .map((value) => ({ value, lead: false }))
    .concat((lead ?? []).map((value) => ({ value, lead: true })))
    .map(({ value, lead }) => ({ segments: commandSegments(value, { quoted: true }), lead }))
    .filter(({ segments }) => segments.length === 1)
    .map(({ segments: [words], lead }) => ({ words, folder: lead && words[words.length - 1].endsWith('/') }))
}

// A simple command's words from its program on: dropLeading's words and the runner's words go.
function bare(words, runner) {
  let rest = dropLeading(words)
  if (runner.length && runner.every((word, k) => rest[k] === word)) rest = dropLeading(rest.slice(runner.length))
  return rest
}

// Drops leading VAR=value words and words that run nothing themselves: `if`, `do`, `{`, `!`, `time` and the like.
function dropLeading(words) {
  let i = 0
  while (i < words.length && (PREFIX_WORD.test(words[i]) || ASSIGNMENT.test(words[i]))) i++
  return words.slice(i)
}

// Heavy: the words begin with a prefix's words, or run the validator with a word that is not --help or -h.
// A folder prefix's last word matches a word that starts with it; every other word matches whole.
// The validator's `ownership` run passes, because the lead reads its answer at a decision point.
function isHeavy(words, prefixes) {
  if (prefixes.some((prefix) => matches(prefix, words))) return true
  if (words[0] !== 'node' || !VALIDATOR.test(words[1] ?? '')) return false
  return words[2] !== 'ownership' && words.slice(2).some((word) => !HELP.has(word))
}

function matches({ words: prefix, folder }, words) {
  const last = prefix.length - 1
  if (prefix.length > words.length) return false
  return prefix.every((word, k) => words[k] === word || (folder && k === last && words[k].startsWith(word)))
}
