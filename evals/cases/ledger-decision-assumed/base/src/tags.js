export function parseTags(s) {
	return s.split(',').map((field) => {
		const tag = field.trim().toLowerCase();
		if (tag === '') throw new Error(`empty tag in "${s}"`);
		return tag;
	});
}
