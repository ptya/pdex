# Rendered packs

## When the installed plugin is damaged

| Exit | Cause | Do |
| ---- | ----- | -- |
| 5 | This stack's template in the plugin has no `## Reviewer` heading, or no guard comment above it. | Report the stack as not rendered, and go on to the next stack. |
| 8 | The plugin's `skills/init/references/config-schema.md` is missing or has no mapping rows. | Report every remaining stack as not rendered, and render no more. |

Never edit a file under `${CLAUDE_PLUGIN_ROOT}`, and never write
the pack by hand. Tell the owner to refresh the plugin (`/plugin marketplace update <marketplace>`, or a reinstall)
and then run `/core-workflow:update`. Leave the stack in `stacks`.

## When the project already has the file

If the stack's rule file exists, diff the render against it.

- Merge by default: add what the template gained, and keep what only the project's copy has, in
  its place.
- Offer a clean overwrite as the named alternative, and name the project content it discards.
- Never present the overwrite as the default. Never drop a project-only hunk silently.
- Keep the `## Reviewer` heading and its guard comment in every merge, with the heading text exact.
