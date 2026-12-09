export function parseTags(s) {
	return s
		.split(',')
		.map((field) => field.trim().toLowerCase())
		.filter((tag) => tag !== '');
}
