// Turns text into a lowercase slug.
export function slugify(text) {
	return text.toLowerCase().replace(/[^a-z0-9]+/g, '-');
}
