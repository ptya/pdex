# Refresh

The live pass is the drives Step 5 makes, one per feature.

The pass that finds a difference decides its class: the source check yields doc drift only, and
the live pass yields harness or product gaps only. Take the first row that fits. The source check
edits names and paths only: a handle, a route, a label, an entry point. It never rewrites a Proof
or Gotchas sentence. A drive that ends PASS changes no file.

| Found by | Difference | Class | Do |
| -------- | ---------- | ----- | -- |
| Source check | A handle, route or rendered label the file names is absent from the source, and the source has it under another name or path | doc drift | Edit that feature file: the new name or path, nothing else |
| Source check | An entry point the source has for the feature and the file lacks | doc drift | Report it as unmapped; write nothing for it |
| Source check | A handle absent from the source with no nearest match | none yet | Leave the file; the live pass decides |
| Live pass | A step fails mechanically, a launch or port is wrong, a wait is missing | harness gap | Patch inside the kit as its Rules say |
| Live pass | A step runs and shows a result different from the one the file names (FAIL) | product gap | Report it with the evidence path; edit no file for it |
| Live pass | A drive ends BLOCKED | harness gap | Report the state and what unblocks it; patch only where the Rules allow |

| Live pass | First body line |
| --------- | --------------- |
| Every feature PASS | `Status: proven <today>` |
| Any feature FAIL or BLOCKED | Unchanged |

A refresh never writes outside the kit folder.
