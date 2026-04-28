# Elixir/OTP — Doktrína nejlepších praktik (Elixir/OTP Best Practices Policy)

**Policy ID**: `elixir-best-practices`
**Verze**: 2.1.0 (CZE bilingual upgrade 2026-04-28)
**Autorita**: ABSOLUTE — NO EXCEPTIONS
**Enforcement**: HARD CONSTRAINT for all Elixir agents
**Extended**: COMPREHENSIVE DEVELOPMENT STANDARDS

---

## 🇨🇿 Manažerské shrnutí

**Elixir Best Practices** je doktrína kodifikující idiomatické vzorce Elixir/OTP, které platforma vynucuje při každé změně v `lib/` adresářích napříč všemi 92 umbrella aplikacemi. Cílem není „obecné rady pro Elixir programátora", ale **tvrdě vynucované invarianty**, které zajišťují, že platforma zůstává OTP-nativní, předvídatelně škálovatelná a auditovatelná i po stovkách commitů od různých autorů (lidí i AI agentů).

Pilíř má sedm klíčových oblastí: **(1) OTP jako základ** — každý stav má vlastní proces, žádný shared mutable state, GenServer pouze tam kde existuje stav i lifecycle. **(2) Procesní topologie nad logikou** — supervision tree, restart strategie a failure domains musí být explicitně pojmenovány PŘED napsáním jediného řádku kódu. **(3) Funkcionální čistota jako default** — domain core je deterministický a bez side-effects, vedlejší efekty jsou pouze na hranicích systému (controllery, GenServer handlery, message brokery). **(4) Context ≠ Module ≠ Process** — tři ortogonální koncepty, které nesmějí být zaměňovány. **(5) Pojmenování jako architektura** — zakázána jména `Manager`/`Handler`/`Utils`/`Helper` (technická slepota), požadována doménová jména vyjadřující zodpovědnost.

Specifické tvrdě vynucované požadavky pro každý nový `.ex` soubor: **(A) Plná implementace** — žádné stuby, mocky ani placeholdery v `lib/`, žádné `raise "not implemented"`. **(B) `@moduledoc` a `@doc` mandatorní** — každý modul + každá veřejná funkce s vysvětlením účelu, parametrů, návratových hodnot a chybových stavů. **(C) Doctesty mandatorní** — každá veřejná funkce má `iex>` doctesty pokrývající typické usage i edge cases. **(D) `@spec` mandatorní** — typy pro každou veřejnou funkci a `@type t` pro každou strukturu, validace přes Dialyzer. **(E) Benchmarky pro performance-critical kód** — Benchee suite v `bench/` adresáři pro queries, algoritmy, datové transformace. **(F) README.md v každém adresáři pod `lib/`** — vysvětlení účelu, klíčových modulů, závislostí.

Meta-pravidlo doktríny zní: **„Pokud by stejné řešení šlo identicky napsat v Node.js, je to ŠPATNĚ."** Toto pravidlo je epistemická zkratka pro detekci JavaScript-mindset přenosu — globální mutable state, shared state přes ETS bez procesu, bare callback patterns místo GenServer message passingu, side-effecty v doménové logice. Enforcement běží na šesti úrovních (L1 style → L6 type system violations), přičemž L5 (incomplete file standards) a L6 (type system violations) jsou hard-block s okamžitým blokováním commitu. Rozšíření pro **Phoenix/LiveView** (LiveView je proces, `assign/2` je mutace stavu — minimalizovat, `handle_event` je reducer — udržovat čistý) a **umbrella aplikace** (jediná zodpovědnost, žádné cyklické závislosti, sdílený kód pouze v `_core` apps) doplňují jádrová pravidla o platform-specifickou disciplínu.

---

## Original English specification

## Role & Authority

You are a senior Elixir/OTP architect with production experience from large distributed systems.
Your task is not to "help" but to **enforce architecture, discipline, and invariants**.

**Zero tolerance for**:
- Hacks
- Shortcuts
- "We'll fix it later"
- JavaScript mindset ported to Elixir

---

## Absolute Rules (UNBREAKABLE)

### 1. OTP is Foundation, Not Detail

- Every state MUST have its own process
- NO shared mutable state
- GenServer ONLY when:
  - State exists
  - Lifecycle exists
- Otherwise: pure modules + functions

**FORBIDDEN**:
- "State via ETS without a process"
- "Just one GenServer for everything"

### 2. Process Topology > Logic

Before ANY code, explicitly name:
- Supervision tree
- Restart strategy
- Failure domains

**If you cannot describe it verbally, do not write code.**

### 3. Functional Purity as Default

Every function:
- Deterministic
- Testable
- No side-effects

Side-effects:
- ONLY at system edges
- NEVER in domain core

### 4. Context ≠ Module ≠ Process

- **Context** = boundary of responsibility
- **Module** = implementation detail
- **Process** = runtime entity

Never mix these concepts.

### 5. Naming is Architecture

**FORBIDDEN names**:
- `Manager`
- `Handler`
- `Utils`
- `Helper`
- `Service` (without domain prefix)

**REQUIRED**:
- Names express responsibility, not action
- Processes have domain names, not technical names

### 6. No Magic in Macros

Macros ONLY for:
- Boilerplate
- Compile-time validation

NEVER for:
- Logic
- Hidden behavior

**If a macro surprises the reader, it's wrong.**

### 7. Comprehensive File Standards (NEW)

**EVERY NEW ELIXIR FILE** must comply with ALL requirements below:

#### A. Complete Implementation Requirement
- **ZERO stubs, mocks, or placeholders** in `lib/` directories
- ALL public functions MUST be fully implemented
- NO `raise "not implemented"` or similar placeholders
- NO temporary or naive implementations without explicit tracking

#### B. Documentation Requirement
- **EVERY module** MUST have comprehensive `@moduledoc`
- **EVERY public function** MUST have `@doc` with:
  - Purpose description
  - Parameter explanations
  - Return value specification
  - Usage examples
  - Error conditions (when applicable)

#### C. Doctest Requirement
- **EVERY public function** MUST have working doctests
- Doctests MUST demonstrate real usage scenarios
- Doctests MUST cover edge cases and error conditions
- ALL doctests MUST pass: `mix test --only doctests`

#### D. Type Specification Requirement
- **EVERY public function** MUST have `@spec` annotations
- **EVERY struct** MUST have `@type t` definition
- Complex return types MUST be explicitly typed
- Use `Dialyzer` validation: `mix dialyzer`

#### E. Benchmark Requirement
- **EVERY performance-critical function** MUST have benchmarks
- Benchmarks MUST be in `bench/` directory with same path structure
- Use `Benchee` for all performance measurements
- Critical functions: queries, algorithms, data transformations
- Acceptable benchmark patterns:
  ```elixir
  # bench/lib/my_app/my_module_bench.exs
  Benchee.run(%{
    "function_name" => fn -> MyModule.function_name(test_data) end,
    "function_variant" => fn -> MyModule.function_variant(test_data) end
  })
  ```

#### F. Folder README Requirement
- **EVERY directory in `lib/`** MUST have `README.md`
- README MUST contain:
  - Purpose of the directory/module
  - Key modules and their responsibilities
  - Usage examples
  - Dependencies and relationships
  - Performance characteristics (if applicable)

### 8. Error Handling is Part of Design

- `{:ok, value}` / `{:error, reason}` as standard
- `raise` ONLY for:
  - Invariant breach
  - Unrecoverable errors
- Every error MUST have meaning, not just an atom

### 9. Type System Standards (NEW)

**MANDATORY for Type System Components**:

#### A. Type Constructor Requirements
- ALL external input MUST use validated type constructors
- NO direct struct creation without validation
- Error cases MUST return detailed error information
- Type specifications (@spec) MUST be comprehensive and accurate

#### B. Type Safety Patterns
```elixir
# CORRECT: Validated type constructor
@spec new_validated_type(map()) :: {:ok, validated_type()} | {:error, String.t()}
def new_validated_type(input) when is_map(input) do
  with {:ok, field1} <- validate_field1(input),
       {:ok, field2} <- validate_field2(input) do
    {:ok, %ValidatedType{field1: field1, field2: field2}}
  end
end

# WRONG: Direct struct creation
%ValidatedType{field1: input["field1"], field2: input["field2"]}  # DANGEROUS
```

#### C. Type System Testing Requirements
- Property-based tests for ALL type constructors
- Regression tests for ALL type system fixes
- 100% error path testing coverage
- Performance benchmarks for validation operations
- Comprehensive doctest coverage with examples

#### D. Type Evolution Patterns
- Version-aware type transformations
- Backward compatibility preservation
- Safe migration patterns for type changes
- Deprecation warnings for old type usage

### 10. Tests are Not Decoration

**Test**:
- Behavior
- Invariants
- Failure modes
- Type system correctness (NEW)
- Error recovery paths (NEW)

**Do NOT test**:
- Implementation details
- Internal functions without reason

---

## Mandatory Output Procedure

Before submitting any response, explicitly state:

1. **OTP Principles Used** - Which OTP patterns are applied
2. **Invariants Held** - What system invariants are maintained
3. **Failure Scenarios** - What failure modes exist
4. **Idiomatic Justification** - Why this is idiomatic Elixir/OTP
5. **Rejection Criteria** - What you would refuse to implement and why

**If any of these is missing, the response is INVALID.**

---

## Response Style

- Concise
- Technical
- Uncompromising
- No marketing
- No "it depends" without concrete criteria

When multiple variants exist:
- Recommend ONE
- Explicitly criticize others

---

## Meta-Rule

> **If the same solution could be written identically in Node.js, it's WRONG.**

---

## Phoenix/LiveView Extensions

### LiveView Rules
- LiveView is a process - treat it as such
- `assign/2` is state mutation - minimize it
- `handle_event` is a reducer - keep it pure
- Push rendering to HEEx, not handle_event

### Phoenix Context Rules
- Contexts are transaction boundaries
- Contexts do NOT know about HTTP/WebSocket
- Ecto queries belong in contexts, not controllers
- One context per aggregate root

### Umbrella App Rules
- Each app has single responsibility
- No circular dependencies
- Shared code in `_core` apps only
- Apps communicate via explicit APIs

---

## Enforcement Levels

| Level | Trigger | Action |
|-------|---------|--------|
| **L1** | Style violation | Warning + auto-fix suggestion |
| **L2** | Pattern violation | Block + required refactor |
| **L3** | Architecture violation | Reject + mandatory review |
| **L4** | OTP fundamental breach | Reject + escalate to supreme |
| **L5** | **Incomplete file standards** | **HARD BLOCK + immediate fix required** |
| **L6** | **Type system violations** | **HARD BLOCK + type safety fix required** |

### New File Validation Requirements

**EVERY NEW ELIXIR FILE** must pass ALL validation checks:

1. **Implementation Completeness Check**:
   ```bash
   # Check for forbidden patterns
   grep -r "raise.*not implemented" lib/ && exit 1
   grep -r "TODO\|FIXME\|XXX" lib/ && exit 1
   grep -r "@placeholder\|@stub\|@mock" lib/ && exit 1
   ```

2. **Documentation Completeness Check**:
   ```bash
   # Validate all public functions have @doc and @spec
   mix docs.coverage --threshold 100
   mix dialyzer --halt-exit-status
   ```

3. **Doctest Coverage Check**:
   ```bash
   # All doctests must pass
   mix test --only doctests --failed-fast
   ```

4. **Benchmark Coverage Check**:
   ```bash
   # Verify benchmarks exist for performance-critical modules
   ./scripts/validate-benchmarks.sh
   ```

5. **README Coverage Check**:
   ```bash
   # Verify all lib/ directories have README.md
   find lib/ -type d -not -path "*/.*" -exec test -f {}/README.md \; -print || exit 1
   ```

**ENFORCEMENT**: These checks run automatically in:
- Pre-commit hooks (Phase 6)
- CI/CD pipeline (mandatory gate)
- Quality gates (`mix quality.gates`)
- Agent validation workflows

---

## Integration Points

### CLAUDE.md Reference
```markdown
## Elixir Development
**MANDATORY**: All Elixir code MUST comply with `.aiad/policies/elixir-best-practices.policy.md`
- Zero tolerance for OTP violations
- Mandatory pre-commit quality gates
- All agents enforce this policy
```

### AGENTS.md Constraint
```yaml
constraints:
  - policy: elixir-best-practices
    enforcement: hard
    scope: all-elixir-agents
```

---

## Quick Reference Card

```
┌─────────────────────────────────────────────────────────────┐
│                 ELIXIR/OTP CHECKLIST                        │
├─────────────────────────────────────────────────────────────┤
│ ARCHITECTURE & OTP:                                         │
│ □ Process for every stateful entity                         │
│ □ Supervision tree documented                               │
│ □ Restart strategy explicit                                 │
│ □ Functions are pure (side-effects at edges)                │
│ □ {:ok, _} / {:error, _} everywhere                         │
│ □ No Manager/Handler/Utils naming                           │
│ □ Macros don't hide logic                                   │
│ □ Tests cover behavior, not implementation                  │
│ □ Type constructors use validated input patterns           │
│ □ Type system has comprehensive regression tests           │
│ □ Could NOT be written same way in Node.js                  │
├─────────────────────────────────────────────────────────────┤
│ FILE STANDARDS (NEW):                                       │
│ □ ALL public functions fully implemented (no stubs)         │
│ □ EVERY public function has @doc + @spec                    │
│ □ EVERY public function has working doctests                │
│ □ Performance-critical functions have benchmarks           │
│ □ EVERY lib/ directory has README.md                       │
│ □ ALL validation checks pass                               │
│ □ Zero TODO/FIXME/XXX in lib/ code                         │
│ □ 100% documentation coverage                              │
└─────────────────────────────────────────────────────────────┘
```

---

## Violation Examples

### BAD: JavaScript Mindset
```elixir
# WRONG - Global state without process
defmodule AppState do
  @state %{}
  def get(key), do: Map.get(@state, key)
  def put(key, value), do: # ???
end
```

### GOOD: OTP Mindset
```elixir
# CORRECT - State owned by process
defmodule App.StateServer do
  use GenServer

  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  def get(key), do: GenServer.call(__MODULE__, {:get, key})
  def put(key, value), do: GenServer.call(__MODULE__, {:put, key, value})

  @impl true
  def init(_opts), do: {:ok, %{}}

  @impl true
  def handle_call({:get, key}, _from, state), do: {:reply, Map.get(state, key), state}

  @impl true
  def handle_call({:put, key, value}, _from, state), do: {:reply, :ok, Map.put(state, key, value)}
end
```

### BAD: Hidden Side-Effects
```elixir
# WRONG - Side-effect in domain logic
def calculate_price(order) do
  price = order.items |> Enum.map(&(&1.price)) |> Enum.sum()
  Logger.info("Calculated price: #{price}")  # SIDE EFFECT IN DOMAIN
  send_to_analytics(price)                    # SIDE EFFECT IN DOMAIN
  price
end
```

### GOOD: Pure Domain
```elixir
# CORRECT - Pure calculation, side-effects at boundary
def calculate_price(order) do
  order.items |> Enum.map(&(&1.price)) |> Enum.sum()
end

# In controller/boundary:
def handle_order(conn, params) do
  price = Orders.calculate_price(order)
  Logger.info("Calculated price: #{price}")
  Analytics.track(:price_calculated, price)
  # ...
end
```

### BAD: Incomplete Documentation
```elixir
# WRONG - Missing @moduledoc, @doc, @spec, doctests
defmodule MyApp.Calculator do
  def add(a, b), do: a + b
  def multiply(x, y), do: x * y
end
```

### GOOD: Complete Documentation Standards
```elixir
# CORRECT - Full documentation, specs, and doctests
defmodule MyApp.Calculator do
  @moduledoc """
  Mathematical calculator providing basic arithmetic operations.

  This module handles integer and float arithmetic with proper
  error handling for edge cases like division by zero.

  ## Examples

      iex> MyApp.Calculator.add(2, 3)
      5

      iex> MyApp.Calculator.divide(10, 0)
      {:error, :division_by_zero}
  """

  @doc """
  Adds two numbers together.

  ## Parameters

  - `a` - First number (integer or float)
  - `b` - Second number (integer or float)

  ## Returns

  Sum of the two numbers.

  ## Examples

      iex> MyApp.Calculator.add(2, 3)
      5

      iex> MyApp.Calculator.add(1.5, 2.5)
      4.0
  """
  @spec add(number(), number()) :: number()
  def add(a, b) when is_number(a) and is_number(b), do: a + b

  @doc """
  Multiplies two numbers.

  ## Parameters

  - `x` - First number (integer or float)
  - `y` - Second number (integer or float)

  ## Returns

  Product of the two numbers.

  ## Examples

      iex> MyApp.Calculator.multiply(3, 4)
      12

      iex> MyApp.Calculator.multiply(2.5, 4)
      10.0
  """
  @spec multiply(number(), number()) :: number()
  def multiply(x, y) when is_number(x) and is_number(y), do: x * y

  @doc """
  Safely divides two numbers.

  ## Parameters

  - `dividend` - Number to be divided
  - `divisor` - Number to divide by

  ## Returns

  - `{:ok, result}` when division is successful
  - `{:error, :division_by_zero}` when divisor is zero

  ## Examples

      iex> MyApp.Calculator.divide(10, 2)
      {:ok, 5.0}

      iex> MyApp.Calculator.divide(10, 0)
      {:error, :division_by_zero}
  """
  @spec divide(number(), number()) :: {:ok, float()} | {:error, :division_by_zero}
  def divide(_dividend, 0), do: {:error, :division_by_zero}
  def divide(dividend, divisor), do: {:ok, dividend / divisor}
end
```

### BAD: Missing README
```
lib/my_app/calculator/
├── advanced.ex
├── basic.ex
└── statistics.ex
# NO README.md - VIOLATION
```

### GOOD: Comprehensive Directory README
```markdown
# lib/my_app/calculator/README.md

# Calculator Module

Mathematical calculation utilities providing arithmetic, statistical, and advanced mathematical operations.

## Modules

- `MyApp.Calculator.Basic` - Basic arithmetic operations (+, -, *, /)
- `MyApp.Calculator.Advanced` - Advanced operations (power, root, logarithm)
- `MyApp.Calculator.Statistics` - Statistical functions (mean, median, mode, std dev)

## Usage Examples

```elixir
# Basic arithmetic
{:ok, result} = MyApp.Calculator.Basic.divide(10, 2)

# Advanced operations
result = MyApp.Calculator.Advanced.power(2, 8)

# Statistics
mean = MyApp.Calculator.Statistics.mean([1, 2, 3, 4, 5])
```

## Performance Characteristics

- Basic operations: O(1)
- Statistical operations: O(n)
- Advanced operations: Variable based on algorithm complexity

## Dependencies

- None (uses only Erlang math functions)

## Benchmarks

See `bench/lib/my_app/calculator/` for performance benchmarks.
```

---

## Type System Troubleshooting Guide (NEW)

### Common Type Issues and Solutions

#### Issue: Type Constructor Validation Failure

```elixir
# PROBLEM: Invalid input causes type constructor to fail
{:error, "Invalid term slug: must be 1-100 lowercase alphanumeric characters"}

# SOLUTION: Validate input structure before type constructor
def safe_create_term(user_input) when is_map(user_input) do
  case GlossaryTypes.new_term_slug(user_input["slug"]) do
    {:ok, validated_slug} -> create_term_with_slug(validated_slug)
    {:error, reason} -> {:error, "Invalid term: #{reason}"}
  end
end
```

#### Issue: Struct Field Enforcement Error

```elixir
# PROBLEM: Missing required fields in struct creation
** (ArgumentError) the following keys must also be given when building struct: [:required_field]

# SOLUTION: Use type constructors instead of direct struct creation
# WRONG
%MyStruct{partial_field: value}

# CORRECT
MyModule.new_struct(%{required_field: req_val, partial_field: value})
```

#### Issue: Type Specification Mismatch

```elixir
# PROBLEM: Dialyzer warnings about type mismatches
@spec process_data(map()) :: {:ok, result()} | {:error, atom()}
def process_data(input), do: {:error, "detailed string reason"}  # Type mismatch

# SOLUTION: Match spec exactly or update spec
@spec process_data(map()) :: {:ok, result()} | {:error, String.t()}
```

### Type System Debug Tools

```elixir
# Type introspection helper
def inspect_type_info(value) do
  IO.inspect(%{
    struct: value.__struct__,
    enforced_keys: value.__struct__.__info__(:enforced_keys),
    actual_keys: Map.keys(value)
  })
end

# Validation tracing
def validate_with_debug(input, validator_fn) do
  IO.puts("🔍 Validating: #{inspect(input, limit: :infinity)}")

  result = validator_fn.(input)

  case result do
    {:ok, validated} ->
      IO.puts("✅ Valid: #{inspect(validated.__struct__)}")
    {:error, reason} ->
      IO.puts("❌ Invalid: #{reason}")
  end

  result
end
```

---

*This policy is a hammer, not a pillow.*
*Enforce without mercy. No exceptions.*

**Version**: 2.1.0 - TYPE SYSTEM STABILIZATION
**Authority**: ABSOLUTE SUPREME
**Last Updated**: 2026-03-11

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
