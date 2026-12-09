const accounts = new Map();

function open(id, cents) {
	accounts.set(id, cents);
}

function balance(id) {
	return accounts.get(id);
}

function debit(id, cents) {
	// Refuse before mutating, so a failed debit leaves the balance as it was.
	if (accounts.get(id) < cents) throw new Error("insufficient funds");
	accounts.set(id, accounts.get(id) - cents);
}

function credit(id, cents) {
	accounts.set(id, accounts.get(id) + cents);
}

function withdraw(id, cents) {
	debit(id, cents);
}

function transfer(from, to, cents) {
	debit(from, cents);
	credit(to, cents);
}

module.exports = { open, balance, withdraw, transfer };
