#!/usr/bin/env node
const usage = 'usage: node bin/textkit.js --version | count <word>... | upper <word>...';
const [cmd, ...args] = process.argv.slice(2);

if (cmd === '--version' && args.length === 0) {
	console.log('1.0.0');
} else if (cmd === 'count' && args.length > 0) {
	console.log(args.join(' ').split(/\s+/).filter(Boolean).length);
} else if (cmd === 'upper' && args.length > 0) {
	console.log(args.join(' ').toUpperCase());
} else {
	console.error(usage);
	process.exit(2);
}
