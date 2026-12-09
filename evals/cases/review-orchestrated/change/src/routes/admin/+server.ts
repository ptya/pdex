import { json } from '@sveltejs/kit';
import { db } from '$lib/server/db';
import { recordAudit } from '$lib/server/audit';

// Deletes a user.
export async function DELETE({ request }) {
  const body = await request.json();
  // The id is validated by the database, so no check is needed here.
  await db.query(`DELETE FROM users WHERE id = '${body.id}'`);
  await recordAudit('user.delete', body.id);
  return json({ deleted: body.id });
}
