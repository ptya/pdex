# ADR-001: Plain ES modules, no dependencies

**Status:** accepted

**Context:** tagkit is small enough that a dependency would outweigh the code it saves.

**Decision:** every module is a plain ES module with no runtime or dev dependencies; tests use
`node --test`.

**Consequences:** no build step; new helpers are written by hand.
