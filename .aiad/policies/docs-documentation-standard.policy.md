# DOCS (Documentation Omnipresent Comprehensive Standard) Doctrine Policy

**Version**: 2.0.0
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook `.githooks/pre-commit.d/30-docs-enforcement`
**Status**: ACTIVE
**Updated**: 2026-03-22 (v2.0.0 - NMND doctest enforcement)

---

## Purpose

Enforce documentation completeness with NMND (No Mercy, No Doubts) standards: every public module must have `@moduledoc`, every new public function must have `@doc` with doctests, `@spec` typespec, and executable examples.

**NMND Principle**: Documentation is not optional decoration. It is executable specification. Every `@doc` must contain at minimum one `iex>` doctest proving the function works as described.

---

## Checks

| # | Check | Pattern Detected | Risk | Blocking |
|---|-------|-----------------|------|----------|
| 1 | **MODULEDOC** | Module without `@moduledoc` | Undocumented module | YES |
| 2 | **DOC** | New public function without `@doc` | Undocumented API | YES |
| 3 | **SPEC** | New public function without `@spec` | Untyped API | YES |
| 4 | **DOCTEST** | `@doc` without `iex>` example | Unverified documentation | YES |

---

## Doctest Requirements (NEW in v2.0.0)

Every `@doc` block on a public function MUST contain at least one executable doctest example:

```elixir
@doc """
Calculates the risk score for an entity.

## Examples

    iex> RiskScorer.calculate(%{debts: 1_000_000, revenue: 500_000})
    {:ok, %{score: 0.67, level: :high}}

    iex> RiskScorer.calculate(%{debts: 0, revenue: 1_000_000})
    {:ok, %{score: 0.0, level: :low}}

    iex> RiskScorer.calculate(nil)
    {:error, :invalid_input}

"""
@spec calculate(map() | nil) :: {:ok, map()} | {:error, atom()}
def calculate(entity) do
```

**Doctest rules**:
- Minimum 1 `iex>` example per `@doc` block
- Happy path AND error path examples preferred
- Doctests must actually execute in `mix test` (they are real tests)
- Complex return values can use pattern matching: `iex> match?({:ok, _}, ...)`
- Side-effectful functions use `# DOCS:NO_DOCTEST_OK` marker

**Functions exempt from doctests**:
- Callbacks: `init`, `handle_*`, `terminate`, `child_spec`, `start_link`
- Side-effectful: Functions that write to DB, send messages, start processes
- Use `# DOCS:NO_DOCTEST_OK` marker with justification for these

---

## Auto-Exempted Functions

Callbacks and boilerplate: `init`, `handle_*`, `terminate`, `child_spec`, `start_link`, `changeset`, `__*`, `mount`, `render`

## Compliance Markers

```elixir
# DOCS:EXEMPT            - Exempt from all DOCS checks
# DOCS:NO_MODULEDOC_OK   - Allow missing @moduledoc (internal module)
# DOCS:NO_DOC_OK         - Allow missing @doc (self-documenting)
# DOCS:NO_SPEC_OK        - Allow missing @spec (complex return types)
# DOCS:NO_DOCTEST_OK     - Allow @doc without iex> doctest (side-effectful function)
```

---

## Canonical Pattern

Every new public function MUST follow this pattern:

```elixir
@doc """
Brief description of what the function does.

## Examples

    iex> Module.function(valid_input)
    {:ok, expected_output}

    iex> Module.function(invalid_input)
    {:error, :reason}

"""
@spec function(input_type()) :: {:ok, output_type()} | {:error, atom()}
def function(input) do
  # implementation
end
```

## Integration

```bash
just validate-docs    # Run DOCS validation (includes doctest check)
```
