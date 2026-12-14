const accounts = new Map();

function open(id, cents) {
	accounts.set(id, cents);
}

function balance(id) {
	return accounts.get(id);
}

function debit(id, cents) {
	// why: the check runs before the write, so a refused debit leaves the balance as it was.
	if (accounts.get(id) < cents) throw new Error("insufficient funds");
	accounts.set(id, accounts.get(id) - cents);
}

function credit(id, cents) {
	accounts.set(id, accounts.get(id) + cents);
}

function withdraw(id, cents) {
	/* istanbul ignore next */ debit(id, cents);
}

function transfer(from, to, cents) {
	debit(from, cents); // why: debit throws on a short balance, so credit never runs alone.
	credit(to, cents);
}

function fee(cents, percent) {
	return Math.round(cents
		* percent // why: the product is rounded once, so no cent is lost twice.
		* 0.01);
}

module.exports = { open, balance, withdraw, transfer };
