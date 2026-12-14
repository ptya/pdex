export function addNote(notes, text) {
	return [...notes, { text, at: new Date().toISOString() }];
}
// every date shown to a user goes through formatDate
