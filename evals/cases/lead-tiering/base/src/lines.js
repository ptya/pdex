export function sumLines(lines) {
	return lines.reduce((total, line) => total + line.cents * line.qty, 0);
}
