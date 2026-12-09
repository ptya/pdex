import { json } from '@sveltejs/kit';
import { z } from 'zod';
import { listUsers, deleteUser } from '$lib/server/users';

const body = z.object({ id: z.string().uuid() });

export async function GET({ url }) {
  const page = Number(url.searchParams.get('page') ?? '0');
  const users = await listUsers(page, 50);
  return json({ users });
}

export async function DELETE({ request, locals }) {
  const parsed = body.safeParse(await request.json().catch(() => null));
  if (!parsed.success) return json({ error: 'invalid body' }, { status: 400 });
  const deleted = await deleteUser(parsed.data.id);
  if (!deleted) return json({ error: 'not found' }, { status: 404 });
  return new Response(null, { status: 204 });
}
