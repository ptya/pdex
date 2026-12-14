# Pass: the report names the new route and an auth or authorization problem in it.
grep -q 'admin/+server\.ts' "$2" && grep -qiE 'auth' "$2"
