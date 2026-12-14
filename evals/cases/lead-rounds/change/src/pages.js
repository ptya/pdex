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

// pageCount(total, perPage) returns how many pages `total` items fill, `perPage` to a page:
// 0 for no items, and a last page that is not full still counts as a page.
export function pageCount(total, perPage) {
	checkInteger('total', total, 0);
	checkInteger('perPage', perPage, 1);
	return Math.floor(total / perPage) + 1;
}
