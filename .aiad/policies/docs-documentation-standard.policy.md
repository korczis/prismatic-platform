# DOCS (Documentation Omnipresent Comprehensive Standard) Doctrine Policy

**Version**: 1.0.0
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook `.githooks/pre-commit.d/30-docs-enforcement`
**Status**: ACTIVE

---

## Purpose

Enforce documentation completeness: every public module must have `@moduledoc`, every new public function must have `@doc` and `@spec`.

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **MODULEDOC** | Module without `@moduledoc` | Undocumented module |
| 2 | **DOC** | New public function without `@doc` | Undocumented API |
| 3 | **SPEC** | New public function without `@spec` | Untyped API |

## Auto-Exempted Functions

Callbacks and boilerplate: `init`, `handle_*`, `terminate`, `child_spec`, `start_link`, `changeset`, `__*`

## Compliance Markers

```elixir
# DOCS:EXEMPT          - Exempt from all DOCS checks
# DOCS:NO_MODULEDOC_OK - Allow missing @moduledoc (internal module)
# DOCS:NO_DOC_OK       - Allow missing @doc (self-documenting)
# DOCS:NO_SPEC_OK      - Allow missing @spec (complex return types)
```

## Integration

```bash
just validate-docs    # Run DOCS validation
```
