// Turns text into a lowercase slug of a-z, 0-9 and single dashes.
export function slugify(text) {
	return text.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
}
