import { db } from './db';

export async function listUsers(page: number, size: number) {
  const result = await db.query('SELECT id, email, role FROM users ORDER BY id LIMIT $1 OFFSET $2', [size, page * size]);
  return result.rows;
}

export async function deleteUser(id: string): Promise<boolean> {
  const result = await db.query('DELETE FROM users WHERE id = $1', [id]);
  return (result.rowCount ?? 0) > 0;
}
