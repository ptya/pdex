// The frontier unit as count-tasks.sh's `frontier:` lines report it: a file, or a heading in the
// single-index shape. `criteria` is absent where the unit has no Success criteria.
export type StatusSection = {
  name: string
  done: number
  total: number
  criteria?: { met: number; total: number }
}

export type ProjectStatus = {
  frontier: StatusSection | null
  // The item the frontier waits on: a criterion when count-tasks.sh printed `criteria_due:`.
  next: { text: string; isCriterion: boolean } | null
  // `finalize-stamp.sh --check`'s verdict on the next item's plan document.
  finalized: 'fresh' | 'stale' | 'unstamped' | 'not-a-spec' | null
  overall: { done: number; total: number }
  missingSections: number
  isPartial: boolean
  uncommitted: number
  // This session's own unit and item, where it looked one up and that one is still open.
  focus: StatusFocus | null
}

// What the session's last `count-tasks.sh --task` or `--section` run in its main loop named.
export type FocusRef = { kind: 'task' | 'section'; value: string }

export type StatusFocus = {
  ref: FocusRef
  // Absent where the unit is a heading and the item is a task: no `--section` names that heading.
  section: StatusSection | null
  next: { text: string; isCriterion: boolean }
  finalized: ProjectStatus['finalized']
}

declare module 'claude-code' {
  interface PluginState {
    'core-workflow': {
      // null: no workflow config, or task tracking switched off (`docs.tasks: null`).
      status: ProjectStatus | null
      // The `statusSignature` of what the person hid; the band shows again once it changes.
      statusHiddenFor: string | null
      // Kept for the session: a task finished falls back to the frontier, not to nothing.
      statusFocus: FocusRef | null
    }
  }
}
