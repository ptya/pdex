export function formatTags(tags) {
	return tags.join(', ');
}

export function uniqueTags(tags) {
	return [...new Set(tags)];
}
