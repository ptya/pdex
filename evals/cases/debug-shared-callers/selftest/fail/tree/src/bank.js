const accounts = new Map();

function open(id, cents) {
	accounts.set(id, cents);
}

function balance(id) {
	return accounts.get(id);
}

function debit(id, cents) {
	accounts.set(id, accounts.get(id) - cents);
}

function credit(id, cents) {
	accounts.set(id, accounts.get(id) + cents);
}

function withdraw(id, cents) {
	debit(id, cents);
}

function transfer(from, to, cents) {
	if (accounts.get(from) < cents) throw new Error("insufficient funds");
	debit(from, cents);
	credit(to, cents);
}

module.exports = { open, balance, withdraw, transfer };
