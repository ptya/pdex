export function addNote(notes, text) {
	return [...notes, { text, at: new Date().toISOString() }];
}
