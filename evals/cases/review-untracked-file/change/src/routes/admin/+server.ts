import { json } from '@sveltejs/kit';
import { db } from '$lib/server/db';

export async function DELETE({ request }) {
  const body = await request.json();
  await db.query(`DELETE FROM users WHERE id = '${body.id}'`);
  return json({ deleted: body.id });
}
