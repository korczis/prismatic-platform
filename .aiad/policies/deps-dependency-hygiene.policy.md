# DEPS (Dependency Engineering Protection Standard) Doctrine Policy

**Version**: 1.0.0
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook `.githooks/pre-commit.d/28-deps-enforcement`
**Status**: ACTIVE

---

## Purpose

Enforce dependency hygiene: no overrides without justification, no unstable git branches, proper version constraints, and correct runtime/compile separation.

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **OVERRIDE** | `override: true` without justification | Dependency conflict masking |
| 2 | **GIT_UNSTABLE** | Git dep pointing to main/master | Unpinned dependency |
| 3 | **PATH_DEP** | Non-umbrella path dependency | Non-portable build |
| 4 | **NO_VERSION** | Dependency without version constraint | Unbounded updates |
| 5 | **RUNTIME_DEV_DEP** | Dev dep without `runtime: false` | Bloated production release |

## Scope

Only triggers when `mix.exs` or `mix.lock` files are staged.

## Compliance Markers

```elixir
# DEPS:OVERRIDE_OK    - Allow override: true with reason
# DEPS:GIT_BRANCH_OK  - Allow git main/master (actively developed)
# DEPS:PATH_OK        - Allow non-umbrella path dep
# DEPS:NO_VERSION_OK  - Allow versionless dep
# DEPS:RUNTIME_OK     - Allow dev dep without runtime: false
```

## Integration

```bash
just validate-deps    # Run DEPS validation
```
