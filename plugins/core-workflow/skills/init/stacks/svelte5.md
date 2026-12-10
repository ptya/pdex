<!-- placeholders: {{APP_SRC_DIR}}, {{SERVICE_LAYER_DIR}}
     label: Svelte 5 -->
---
paths:
  - '**/*.svelte'
  - '**/*.context.svelte.ts'
  - '{{APP_SRC_DIR}}/lib/components/**'
  - '{{APP_SRC_DIR}}/lib/stores/**'
  - '{{SERVICE_LAYER_DIR}}/**'
---

# Svelte 5 Component Rules

## Svelte MCP

For any Svelte 5 syntax question, rune behavior, or SvelteKit routing question: use the Svelte MCP
tool first if one is connected. Do not guess at API behavior.

## Svelte 5 Runes Quick Reference

- Props: `$props()` — never `export let`
- Events: `onclick={handler}` — never `on:click`
- Side effects: `$effect(() => { ...; return () => cleanup() })` — cleanup return is mandatory when
  resources are acquired
- Derived: `$derived(...)` — read-only, never mutate inside
- Reactive query: `$derived(zero.createQuery(...))` when the query depends on reactive props. This
  form is the `zero-svelte` binding and applies only if the `zero` pack is also active; otherwise
  "query" means whatever this project's reactive-data-fetching primitive is.
- Static query: build the query/fetch once, outside `$derived`, for page-level data with no
  reactive dependencies

## Svelte 5 Gotcha: Outside-Click Handlers

**Use `mousedown`, not `click`, for document-level outside-click detection.**

When a user clicks something that causes a DOM swap (e.g. a click that removes a button and mounts
a form), Svelte 5 applies the DOM change **synchronously** before the click event finishes
bubbling. By the time a `click` listener on `document` fires, the original target node is already
detached — `element.contains(detachedNode)` returns `false`, so the outside-click handler fires
incorrectly.

`mousedown` fires *before* any `onclick` handler runs, so the target node is still in the DOM when
`contains()` checks it.

```ts
// ✗ wrong — target may be detached by the time this fires
document.addEventListener('click', handleClickOutside);

// ✓ correct
document.addEventListener('mousedown', handleClickOutside);
```

## Svelte Context Modules (`*.context.svelte.ts`)

Files ending in `.context.svelte.ts` are Svelte context modules — reactive state provided to a
subtree via `setContext`/`getContext`, not a plain utility or store. This naming convention is
location-independent: a context can be app-wide or colocated with the one route tree that uses it,
and still gets these rules.

```ts
import { getContext, setContext } from 'svelte';

const SOME_CONTEXT_KEY = Symbol('some-context');

export class SomeContext {
	#dep: Dep;
	#getReactiveInput: () => string;
	#derivedField;

	constructor(dep: Dep, getReactiveInput: () => string) {
		this.#dep = dep;
		this.#getReactiveInput = getReactiveInput;
		// $state/$derived fields MUST be assigned in the constructor BODY, not
		// as class field defaults — field initializers run before the
		// constructor body, so a field default referencing another
		// constructor-assigned field would read it as undefined.
		this.#derivedField = $derived(computeFrom(this.#dep, this.#getReactiveInput()));
	}

	get value() {
		return this.#derivedField;
	}
}

export function provideSomeContext(ctx: SomeContext) {
	setContext(SOME_CONTEXT_KEY, ctx);
}

export function getSomeContext(): SomeContext {
	const ctx = getContext<SomeContext | undefined>(SOME_CONTEXT_KEY);
	if (!ctx) throw new Error('getSomeContext() must be called within the providing tree');
	return ctx;
}
```

Rules:

- **Class + runes, not a plain object.** `$state`/`$derived` fields live on the class instance so
  consumers get live reactivity through getters.
- **Assign reactive fields in the constructor body**, never as field defaults, when they depend on
  other constructor parameters/fields.
- **`provide*`/`get*` function pair, keyed by a module-local `Symbol`.** Never export the key.
  Never call `setContext`/`getContext` directly from a component.
- **`get*` throws if called outside the providing tree.** A silent `undefined` return defers the
  failure to whatever the caller does next.
- **Live getters for reactivity across the boundary.** When the context needs a value owned by the
  component that constructs it (e.g. a route param that can change), pass a getter (`() => value`)
  instead of the value itself.

## Data Access in Components

All calls to a shared data layer (API client, sync engine, ORM) go through a single import surface
— e.g. `import { getClient } from '$lib/data'` or whatever this project's equivalent is (see the
`zero` pack if this project uses Zero). Never instantiate the underlying client directly inside a
component.

**Empty ≠ not found**, for any reactive/eventually-consistent data source. Don't render a "not
found"/error state from an empty result without checking whether the result has actually settled.

## No Fetch in Components

All API calls go through service functions in `{{SERVICE_LAYER_DIR}}`. No raw `fetch()` calls in
`.svelte` files.

## Component Reuse (DRY)

Before writing form state + handlers inline, search the shared component directory for an existing
component. If the same interaction appears in two places, extract it. Use a `compact` / `variant`
prop to handle visual differences rather than duplicating logic.

## i18n

If this project uses an i18n library (see the `paraglide` pack if Paraglide), all human-visible
strings and `aria-label`s must use its message functions — never static literals, including inside
conditional string expressions like `{x ? 'Editor' : 'Viewer'}`.

## Landmark Roles

- `<nav>` — page-level navigation links only (sidebar, breadcrumbs, pagination)
- `role="group"` — in-page UI control groups (toolbars, segmented controls, pickers)

<!-- core-workflow:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the core-workflow plugin: changes here are reviewed by `reviewer-svelte` (Svelte 5
patterns, services, async, accessibility, TypeScript), plus `reviewer-design` for `<style>` block
content. `reviewer-zero` also reviews them if the `zero` pack is also active. Without the
plugin, skip this section.
