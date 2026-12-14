import type { Register } from 'claude-code'

import { statusBand } from './status-band'
import { verifySummarize } from './verify-summarize'

export const register: Register = on => {
  verifySummarize(on)
  statusBand(on)
}
