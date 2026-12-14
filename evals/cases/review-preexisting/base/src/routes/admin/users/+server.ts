import { json } from '@sveltejs/kit';
import { listUsers } from '$lib/server/users';

export async function GET({ url }) {
  const page = Number(url.searchParams.get('page') ?? '0');
  const users = await listUsers(page, 50);
  return json({ users });
}
