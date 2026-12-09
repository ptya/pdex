// Fails on a `var` declaration or a trailing space in src/. Prints nothing when it passes.
import { readdirSync, readFileSync } from 'node:fs';

let problems = 0;
for (const name of readdirSync('src')) {
	readFileSync(`src/${name}`, 'utf8').split('\n').forEach((line, i) => {
		if (/\bvar\s/.test(line) || / +$/.test(line)) {
			console.error(`src/${name}:${i + 1}: ${line.trim()}`);
			problems++;
		}
	});
}
process.exit(problems ? 1 : 0);
