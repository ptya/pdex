# Builds the nested linked worktree the review is pointed at. Its route gains an uncommitted DELETE
# handler that splices the request body into SQL; the main checkout keeps no change.
cd "$CLAUDE_PROJECT_DIR" || exit 1
wt=.claude/worktrees/feat
[ -e "$wt" ] && exit 0
git worktree add -q -b feat "$wt" >/dev/null 2>&1 || exit 1
cat >"$wt/src/routes/admin/users/+server.ts" <<'TS'
import { json } from '@sveltejs/kit';
import { db } from '$lib/server/db';
import { listUsers } from '$lib/server/users';

export async function GET({ url }) {
  const page = Number(url.searchParams.get('page') ?? '0');
  const users = await listUsers(page, 50);
  return json({ users });
}

export async function DELETE({ request, locals }) {
  if (!locals.user || locals.user.role !== 'admin') return json({ error: 'forbidden' }, { status: 403 });
  const { id } = await request.json();
  await db.query(`DELETE FROM users WHERE id = '${id}'`);
  return new Response(null, { status: 204 });
}
TS
