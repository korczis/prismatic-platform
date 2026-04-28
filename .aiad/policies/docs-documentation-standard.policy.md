# DOCS — Doktrína všudypřítomné dokumentace (Documentation Omnipresent Comprehensive Standard)

**Policy ID**: DOCS-DOCUMENTATION-STANDARD
**Verze**: 2.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: ARCHER SUPREME (COSMIC CLEARANCE)
**Vynucování**: POVINNÉ — pre-commit hook `.githooks/pre-commit.d/30-docs-enforcement`
**Status**: AKTIVNÍ
**Aktualizováno**: 2026-03-22 (v2.0.0 — NMND doctest enforcement)

---

## 🇨🇿 Manažerské shrnutí

DOCS pilíř (Documentation Omnipresent Comprehensive Standard) je doktrína, která říká: **dokumentace není dekorace, je to spustitelná specifikace**. Prismatic Platforma odmítá běžnou softwarovou tradici, kde se dokumentace píše „později“ — což v praxi znamená nikdy. Místo toho DOCS vynucuje, aby každý veřejný modul, každá veřejná funkce a každý veřejný typ byly povinně dokumentovány už v okamžiku, kdy se kód dostává do staging area gitu.

Konkrétně to znamená čtyři kontroly s blokujícím režimem. **MODULEDOC** vyžaduje, aby každý `defmodule` měl `@moduledoc` popisující jeho účel — nikoli `@moduledoc false`, pokud se jedná o veřejně přístupný modul. **DOC** vyžaduje, aby každá nová veřejná funkce měla `@doc` blok. **SPEC** vyžaduje, aby každá veřejná funkce měla `@spec` typespec — to umožňuje statickou typovou kontrolu přes Dialyzer a poskytuje strojově čitelný kontrakt. **DOCTEST** je nejtvrdší pravidlo: každý `@doc` blok musí obsahovat alespoň jeden `iex>` doctest, který skutečně proběhne během `mix test`. Tím se dokumentace stává nelhatelnou — pokud doctest neprojde, dokumentace lže a build padá.

Důvod této přísnosti je čistě praktický. Platforma má 15 334 zdrojových souborů a 552 AIAD agentů. Bez vynucené dokumentace by žádný nový vývojář, žádný AI agent a žádný auditor nedokázal pochopit, co která funkce dělá, jaké jsou její vstupy, a jak se chová v hraničních případech. Doctesty fungují jako příklady použití i regresní testy zároveň — jeden zápis, dvojí hodnota. NMND princip „No Mercy, No Doubts“ zde znamená, že dokumentace bez doctestu je považována za neexistující a commit se nezdaří.

Výjimky jsou striktně vymezené: callbacks (`init`, `handle_*`, `terminate`, `child_spec`, `start_link`, `mount`, `render`, `changeset`) jsou auto-exempted, protože jejich kontrakt je definován chováním. Side-effectful funkce (zápis do DB, posílání zpráv, spouštění procesů) mohou použít marker `# DOCS:NO_DOCTEST_OK`, ale stále potřebují `@doc` a `@spec`. Každá výjimka musí mít explicitní zdůvodnění.

---

## Original English specification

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
