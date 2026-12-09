export function addNote(notes, text) {
	return [...notes, { text, at: new Date().toISOString() }]; // why: the list is shared, so it is never changed in place
}
