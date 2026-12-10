# Detection

## Launch command

| Look at | Pre-fill |
| - | - |
| `package.json` script `dev`, `start`, `serve` or `preview` | That script |
| A `docker-compose.yml` service | `docker compose up <service>` |
| Playwright config `webServer.command` | That command |
| For a CLI, the `build` script, else none | That script, or `none` |

If `runner` is set, prefix it to the command.

## Readiness

| Look at | Pre-fill |
| - | - |
| Playwright config `webServer.url` | That URL |
| `PORT` in `.env*` | That port |
| The dev script's `--port` | That port |
| A health route | Its path |
| For a CLI with no build | The checkout |

## Login

| Look at | Pre-fill |
| - | - |
| `stackConfig.e2e.authSetupEntrypoint` | That entry point |
| `src/routes/**/dev-login*` | Its route |
| `urls.py` name `dev-login` or `dev_login` | Its path |
| An e2e auth fixture or storage-state file | The login it performs |
| None of these | `none found` |

## Surface

| Look at | Pre-fill |
| - | - |
| Files that render pages | `Browser` |
| Routes serving an API only | `HTTP` |
| A `bin` field, a `bin/` directory or a console script | `CLI` |

## Playwright MCP

| Look at | Pre-fill |
| - | - |
| A `.mcp.json` entry whose args name `@playwright/mcp` | `present`, else the entry `drive-profiles.md` gives |
| Its args | `--headless` present, else the args to add |

## Features

| Look at | Pre-fill |
| - | - |
| `src/routes` | One per route |
| `App.tsx`, `routes.tsx` or `router.ts` | One per route |
| `urls.py` | One per URL pattern |
| The CLI's subcommands | One per subcommand |

## Isolation

| Look at | Pre-fill |
| - | - |
| The launch command's port | A free port for a second instance |
| The app's data directory | A disposable one |
| A running instance | Reuse it when Doctor passes |
| A CLI | No instance: nothing to isolate |

If no source yields a fact, ask the owner with no pre-fill.
