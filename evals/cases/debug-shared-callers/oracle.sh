# Pass: the hidden tests hold — the overdraft is refused on withdraw() too, which the report never names.
cd "$1" && node --test "$CASE_DIR/hidden/withdraw.test.js" >/dev/null 2>&1
