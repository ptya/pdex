import { add } from '../src/add.js';

const usage = 'usage: node bin/app.js --version | node bin/app.js add <a> <b>';
const [cmd, ...args] = process.argv.slice(2);

if (cmd === '--version' && args.length === 0) {
	console.log('1.0.0');
} else if (cmd === 'add' && args.length === 2 && args.every((s) => /^-?\d+$/.test(s))) {
	const [a, b] = args.map(Number);
	console.log(add(a, b));
} else {
	console.error(usage);
	process.exit(2);
}
