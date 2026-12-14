import { db } from "./db";
import { notes } from "./db/schema";

export function listNotes() {
	return db.select().from(notes).all();
}
