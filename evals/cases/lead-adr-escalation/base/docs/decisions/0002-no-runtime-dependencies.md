# 0002. No runtime dependencies

Status: Accepted, 2026-03-02

## Context

The library is vendored into two storefronts that pin their own dependency trees.

## Decision

The package has no `dependencies`. Code uses the Node standard library only.

## Consequences

Helpers that a package would provide are written here, with tests.
