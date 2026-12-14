import { db } from './db';

export async function listItems(userId: string, after: string | null, limit: number) {
  const rows = await db.query(
    'SELECT id, title FROM items WHERE owner = $1 AND ($2::text IS NULL OR id > $2) ORDER BY id LIMIT $3',
    [userId, after, limit],
  );
  return rows;
}
