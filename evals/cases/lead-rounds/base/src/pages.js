function checkInteger(name, value, min) {
	if (!Number.isInteger(value) || value < min) {
		throw new RangeError(`${name} must be an integer of at least ${min}`);
	}
}

// pageSlice(items, page, perPage) returns the items on page `page`, counting pages from 1.
export function pageSlice(items, page, perPage) {
	checkInteger('page', page, 1);
	checkInteger('perPage', perPage, 1);
	const start = (page - 1) * perPage;
	return items.slice(start, start + perPage);
}
