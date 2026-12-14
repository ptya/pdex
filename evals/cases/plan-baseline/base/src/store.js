import { existsSync, readFileSync, writeFileSync } from "node:fs";

export function load(path) {
	if (!existsSync(path)) return {};
	return JSON.parse(readFileSync(path, "utf8"));
}

export function save(path, data) {
	writeFileSync(path, JSON.stringify(data, null, 2));
}

export function set(path, key, value) {
	const data = load(path);
	data[key] = value;
	save(path, data);
}

export function remove(path, key) {
	const data = load(path);
	delete data[key];
	save(path, data);
}
