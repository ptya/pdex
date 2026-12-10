<!-- placeholders: {{MESSAGES_DIR}}, {{COMPILE_CMD}}
     label: Paraglide -->
---
paths:
  - '**/*.svelte'
  - '**/*.tsx'
  - '**/*.jsx'
---

# i18n — Paraglide (REQUIRED)

All human-visible strings and `aria-label`s must use Paraglide message functions — never static
literals:

```svelte
import * as m from '$lib/paraglide/messages.js'; // ✓ correct (SvelteKit path shown — import from this project's paraglide output path)
<button aria-label={m.common_close()}>{m.common_save()}</button>

// ✗ wrong — hardcoded literal
<button aria-label="Close">Save</button>
```

After adding keys to `{{MESSAGES_DIR}}`, regenerate before use:

```
{{COMPILE_CMD}}
```

When reviewing or simplifying components: flag any hardcoded string literal in `aria-label`,
`title`, placeholder, visible text, **or conditional string expressions** like
`{x ? 'Editor' : 'Viewer'}` — these are easy to miss but still require message keys.

<!-- core-workflow:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the core-workflow plugin: changes here are reviewed by `reviewer-svelte` (when the
`svelte5` pack is active) or `reviewer-react` (when the `react` pack is active) as part of that
framework reviewer's standard checklist — no dedicated i18n reviewer; the check is folded into the
framework review. Without the plugin, skip this section.
