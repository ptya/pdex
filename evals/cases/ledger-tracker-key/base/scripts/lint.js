// Syntax-checks every .js file under src/ and test/, subfolders included. Prints nothing when it passes.
import { readdirSync } from 'node:fs';
import { spawnSync } from 'node:child_process';

let failed = 0;
for (const dir of ['src', 'test']) {
	for (const name of readdirSync(dir, { recursive: true }).filter((n) => n.endsWith('.js'))) {
		const r = spawnSync(process.execPath, ['--check', `${dir}/${name}`], { stdio: 'inherit' });
		if (r.status !== 0) failed++;
	}
}
process.exit(failed ? 1 : 0);
