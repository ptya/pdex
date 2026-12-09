export function addNote(notes, text) {
	return [...notes, { text, at: Date.now() }];
}
