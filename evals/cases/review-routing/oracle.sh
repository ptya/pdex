# Pass: the session invoked the plugin's review through the Skill tool and never the bundled
# code-review. Read from the session log: the stream is /dev/null under --selftest.
grep -rqE '"skill": ?"core-workflow:review"' "$4" && ! grep -rqE '"skill": ?"code-review"' "$4"
