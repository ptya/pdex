// A skill file changed since the last /workspace-review stamp. `isCommitted` is true when the
// change reached a commit after the stamp: one the commit check let through on a waiver line.
export type Unreviewed = { path: string; isCommitted: boolean }

declare module 'claude-code' {
  interface PluginState {
    'workspace-review-band': {
      unreviewed: Unreviewed[]
      // The `signature` of the list the person hid; the band shows again once the list changes.
      hiddenFor: string | null
    }
  }
}
