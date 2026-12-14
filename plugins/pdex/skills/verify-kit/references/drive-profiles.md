# Drive profiles

A kit's Drive names its surface's profile below. If a step drives a server route no feature
reaches, follow the HTTP profile, whatever the kit's surface. Each BLOCKED row adds its surface's
states to the BLOCKED states of the Verdicts table in `kit-contract.md`.

## Browser

| Item | Rule |
| ---- | ---- |
| Driver | Playwright MCP, headless. A drive uses `browser_navigate`, `browser_snapshot`, `browser_click`, `browser_type`, `browser_press_key`, `browser_select_option`, `browser_wait_for`, `browser_take_screenshot` and `browser_console_messages`. Use another `browser_*` tool only when a step needs it. |
| Ready | `browser_navigate` to the Launch URL, then a `browser_snapshot` that shows the app usable by a user. |
| One step | A `browser_snapshot`, then exactly one action chosen from that snapshot, then a fresh `browser_snapshot` that shows the state change. Never act on an element reference from an earlier snapshot. |
| Evidence | `NN-snapshot.txt`: the ARIA snapshot as text. `NN-screenshot.png`: a screenshot with the app's identity visible. |
| BLOCKED | The project has no Playwright MCP server, or its server lacks the args Drive names. The login page stays after the kit's login. |

If the project has no Playwright MCP server, the generator writes in Drive the exact `.mcp.json`
entry to add. If the server's args lack `--headless`, it writes the args to add. With npx, the
`.mcp.json` entry is:

```json
{
  "mcpServers": {
    "playwright": { "command": "npx", "args": ["@playwright/mcp", "--headless", "--browser", "chromium"] }
  }
}
```

With pnpm, yarn or bun, the command is the runner and its one-off subcommand (`pnpm` `dlx`, `yarn`
`dlx`, `bunx`) with the same arguments after it.

## HTTP

| Item | Rule |
| ---- | ---- |
| Driver | `curl` with the method, the headers the feature needs, and the body. |
| Ready | A GET on the health path when one exists, then a GET on the root that returns the app's page or API document. The health GET alone is not ready. |
| One step | One `curl` call, then its status and body checked against the step's observable result. |
| Evidence | `NN-request.txt`: the request. `NN-response.txt`: the status line first, then the body. |
| BLOCKED | The app refuses the kit's login; if the task changes the login flow, a refused login is a FAIL instead. |

## CLI

| Item | Rule |
| ---- | ---- |
| Driver | The command itself, run from the repository root. |
| Ready | The build completed, or the checkout when there is no build. |
| One step | One command, with its stdout, stderr and exit code captured into the evidence directory. |
| Evidence | `NN-stdout.txt`, `NN-stderr.txt` and `NN-exit.txt`: stdout, stderr and the exit code. |
| BLOCKED | With no build, a Doctor failure ends BLOCKED. |
