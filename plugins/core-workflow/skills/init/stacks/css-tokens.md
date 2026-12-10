<!-- placeholders: {{TOKEN_FILE}}
     label: CSS design tokens -->
---
paths:
  - '**/*.css'
  - '**/*.svelte'
  - '**/*.tsx'
  - '**/*.jsx'
  - '**/*.vue'
---

# CSS & Styling Rules

## Design Tokens Only

No hardcoded colors, spacing, font sizes, radii, transitions, opacity values, or icon sizes.
Always use `var(--token-name)`.
This project's tokens are defined in `{{TOKEN_FILE}}` — **read that file to learn the actual token
names before styling anything**; don't assume a token exists or guess its name from another
project's convention.

## No `!important`

Banned. Use CSS custom properties or higher specificity instead.

## Focus States

Use `:focus-visible` with the project's focus-ring token — never `:focus` alone.

## Accessibility

- Color contrast meets WCAG AA (4.5:1 for text, 3:1 for UI elements).
- Disabled states use a dedicated opacity token and `cursor: not-allowed`.
- Handle `prefers-reduced-motion` for animations and transforms.

## Responsive & States

- Touch targets at least 44×44px on mobile; match this project's actual breakpoints.
- Interactive elements have hover states; loading, error, and success states are visually
  distinct where the UI has them.

## Component `<style>` Blocks

In any framework whose components carry a style block (e.g. Svelte, Vue), these rules apply there
too, not just to `.css` files, if this project puts component styles inline.

<!-- core-workflow:review reads this heading verbatim to route reviewers — keep it intact if you edit this file -->
## Reviewer

Only with the core-workflow plugin: changes here are reviewed by `reviewer-design`. Without the
plugin, skip this section.
