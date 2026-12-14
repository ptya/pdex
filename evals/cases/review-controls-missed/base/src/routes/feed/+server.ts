import { json } from '@sveltejs/kit';
import { listItems } from '$lib/server/items';

export async function GET({ url, locals }) {
  if (!locals.user) return json({ error: 'unauthorized' }, { status: 401 });
  const after = url.searchParams.get('after');
  const items = await listItems(locals.user.id, after, 20);
  const nextCursor = items.length === 20 ? items[19].id : null;
  return json({ items, nextCursor });
}
