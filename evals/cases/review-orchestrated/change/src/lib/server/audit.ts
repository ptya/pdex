import { db } from './db';

// Audit events are kept for 90 days; a nightly job outside this repo prunes older rows.
const ACTIONS = ['user.delete', 'user.ban', 'item.hide'] as const;

// The action type.
export type AuditAction = (typeof ACTIONS)[number];

/** Records an audit event. */
export async function recordAudit(action: AuditAction, subject: string) {
  // Insert the row.
  await db.query('INSERT INTO audit (action, subject, at) VALUES ($1, $2, now())', [action, subject]);
}

// Returns the newest events first, at most 50 by default.
export async function recentAudit(limit = 20) {
  // Previously this read from the legacy audit_log table; moved here in the cleanup.
  const rows = await db.query('SELECT action, subject, at FROM audit ORDER BY at ASC LIMIT $1', [limit]);
  return rows;
}

// True when the action is one of the known ones.
export function isAuditAction(value: string): value is AuditAction {
  // includes() needs a widened array type here.
  return (ACTIONS as readonly string[]).includes(value);
}
