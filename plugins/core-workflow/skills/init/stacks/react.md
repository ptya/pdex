<!-- placeholders: {{APP_SRC_DIR}}, {{SERVICE_LAYER_DIR}}
     label: React -->
---
paths:
  - '**/*.tsx'
  - '**/*.jsx'
  - '{{APP_SRC_DIR}}/**'
  - '{{SERVICE_LAYER_DIR}}/**'
---

# React Component Rules

These house rules hold in any React project, whatever the meta-framework, router, or state
library. React's documented rules apply as written and are not repeated here. A project's own
choices — file layout, global-state library, styling approach, form library — go in that project's
`CLAUDE.md` or a slot extension.

## Framework Docs First

For any React API question — hook semantics, `use*` behavior, a router's or meta-framework's data
API — read the official docs (or a connected docs MCP) before writing the code. React's rules of
hooks and effect semantics are exactly where confident guessing produces subtly broken components.

## No Fetch in Components

All API calls go through service functions in `{{SERVICE_LAYER_DIR}}`. No raw `fetch()` in
`.tsx`/`.jsx` files. Service functions accept an `AbortSignal` where cancellation matters, return
typed data or throw an `Error` carrying the server's message, and their `AbortError` is swallowed
by the caller — a cancelled request is not a user-visible failure.

## Data Access in Components

All calls to a shared data layer (API client, sync engine, query client, ORM) go through a single
import surface — never instantiate the underlying client inside a component.

**Empty ≠ not found**, for any async or eventually-consistent source. Don't render a "not
found"/error state from an empty result without checking whether it has actually settled.

## Context Modules

One module per context, exporting a provider component and a consumer hook — never the context
object itself.

```tsx
const SomeContext = createContext<SomeValue | undefined>(undefined);

export function SomeProvider({ id, children }: { id: string; children: ReactNode }) {
	const [state, setState] = useState(initial);

	// A fresh object here re-renders every consumer on every provider render, however
	// unchanged its contents — so the value and its callbacks are both memoized.
	const update = useCallback((next: Patch) => setState((prev) => apply(prev, next)), []);
	const value = useMemo(() => ({ id, state, update }), [id, state, update]);

	return <SomeContext.Provider value={value}>{children}</SomeContext.Provider>;
}

export function useSome(): SomeValue {
	const ctx = useContext(SomeContext);
	if (!ctx) throw new Error('useSome() must be called within <SomeProvider>');
	return ctx;
}
```

Rules:

- **Never export the context object.** The `Provider` + `use*` pair is the whole public surface.
- **`use*` throws outside its provider.** Returning `undefined` defers the failure to whatever the
  caller does with it next.
- **A memoized `value`, with memoized callbacks inside it.** An unmemoized object makes the context
  a re-render broadcast to every consumer.
- **Split by change frequency.** A rarely-changing config value and a hot per-keystroke value in
  one context means the hot one re-renders every consumer of the cold one.

## Component Reuse (DRY)

Before writing form state and handlers inline, search the shared component directory under
`{{APP_SRC_DIR}}` for something that already does it. When the same interaction appears twice,
extract it, and use a `variant`/`compact` prop for the visual difference rather than duplicating
the logic.

## i18n

If this project uses an i18n library, all human-visible strings and `aria-label`s go through its
message functions — never static literals, including inside conditional expressions like
`{x ? 'Editor' : 'Viewer'}`.

## Accessibility

- Use the element that already has the behavior: a `<div onClick>` needs a role, `tabIndex`, and
  keyboard handlers to equal the `<button>` it is imitating.
- `<nav>` — page-level navigation links only (sidebar, breadcrumbs, pagination)
- `role="group"` — in-page UI control groups (toolbars, segmented controls, pickers)

<!-- core-workflow:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the core-workflow plugin: changes here are reviewed by `reviewer-react` (hook rules,
effect and state correctness, services, accessibility, TypeScript), plus `reviewer-design` for
component-level styling, plus `reviewer-api` for any server-side file a meta-framework puts
alongside components. Without the plugin, skip this section.
