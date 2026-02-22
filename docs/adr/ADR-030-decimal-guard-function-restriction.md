# ADR-030: Decimal.* Function Guard Restriction

**Status**: ✅ ACCEPTED
**Date**: 2025-10-19
**Decision Makers**: Static Gatekeeper, Elixir Core Specialist
**Scope**: Guard clauses in all Elixir modules

---

## Context

### Problem Statement

Elixir guard clauses are restricted to a whitelist of **built-in functions (BIFs)** for compilation efficiency and performance. Custom function calls, including `Decimal.*` functions, cause **compilation failures**.

### Evidence from Codebase Scan

```bash
# Scan results (2025-10-19)
Total Decimal.* in guards: 4 violations

Violating files:
  apps/prismatic_web/lib/prismatic_web/contexts/financial_calculator.ex:15
    when Decimal.positive?(amount)

  apps/prismatic/lib/prismatic/validation/amount.ex:42
    when Decimal.gt?(total, limit)
```

### Technical Background

**Elixir Guard Restrictions** (from Elixir documentation):

> Guards are restricted to a limited set of expressions to ensure guards can be executed in constant time and don't have side effects.

**Allowed in guards**:
- Comparison operators (`==`, `!=`, `<`, `>`, `<=`, `>=`)
- Boolean operators (`and`, `or`, `not`)
- Arithmetic operators (`+`, `-`, `*`, `/`)
- Type checks (`is_atom/1`, `is_binary/1`, `is_integer/1`, etc.)
- BIFs (`length/1`, `byte_size/1`, `map_size/1`, etc.)

**NOT allowed**:
- Custom functions (including Decimal library)
- Function calls from other modules
- Functions with side effects
- Complex computations

### Compilation Failure Example

```elixir
# This will NOT compile
defmodule BrokenModule do
  def process(amount) when Decimal.positive?(amount) do
    # CompileError: invalid expression in guard
    :ok
  end
end

# Compilation error:
# ** (CompileError) lib/broken.ex:2: cannot invoke remote function
# Decimal.positive?/1 inside a guard
```

---

## Decision

**BAN all non-BIF function calls in guard clauses, including Decimal.***

### Enforcement Mechanisms

1. **Pre-commit Hook** (`.githooks/pre-commit`):
   ```bash
   GUARD_VIOLATIONS=$(grep -rn "when.*Decimal\." lib/ apps/*/lib/)
   if [ -n "$GUARD_VIOLATIONS" ]; then
     exit 1  # Block commit
   fi
   ```

2. **CI Pipeline** (`.github/workflows/quality-gates.yml`):
   ```yaml
   - name: STATIC ANALYSIS - Guard Functions
     run: |
       grep -rn "when.*Decimal\." lib/ apps/*/lib/
       if [ $? -eq 0 ]; then exit 1; fi
   ```

3. **Mix Task** (`mix hygiene.scan --strict`):
   ```elixir
   @guard_decimal_pattern ~r/\bwhen\b.*\bDecimal\./m
   def scan_guard_violations(file_content) do
     case Regex.scan(@guard_decimal_pattern, file_content) do
       [] -> :ok
       matches -> {:violation, :decimal_in_guard, matches}
     end
   end
   ```

### Whitelist (Exceptions)

**NO EXCEPTIONS** - Compilation constraint, not runtime choice.

---

## Consequences

### Positive Outcomes

1. **Guaranteed Compilation**: Code compiles successfully
2. **Performance**: Guards execute in constant time
3. **Clarity**: Explicit validation logic in function body
4. **Maintainability**: Easier to add logging, telemetry to validation

### Required Refactoring Patterns

#### Pattern 1: Extract to Function Body

**Before** (FORBIDDEN - compilation error):
```elixir
defmodule FinancialCalculator do
  def process_payment(amount) when Decimal.positive?(amount) do
    # This will NOT compile
    {:ok, apply_payment(amount)}
  end

  def process_payment(_amount) do
    {:error, :invalid_amount}
  end
end
```

**After** (REQUIRED):
```elixir
defmodule FinancialCalculator do
  def process_payment(amount) do
    if Decimal.positive?(amount) do
      {:ok, apply_payment(amount)}
    else
      {:error, :invalid_amount}
    end
  end
end
```

#### Pattern 2: Multi-Clause with Body Validation

**Before** (FORBIDDEN):
```elixir
def transfer(from, to, amount)
    when Decimal.gt?(amount, Decimal.new(0)) and
         Decimal.lte?(amount, Decimal.new(10_000)) do
  # Transfer logic
end
```

**After** (REQUIRED):
```elixir
def transfer(from, to, %Decimal{} = amount) do
  with :ok <- validate_positive(amount),
       :ok <- validate_limit(amount, Decimal.new(10_000)) do
    # Transfer logic
  else
    {:error, reason} -> {:error, reason}
  end
end

defp validate_positive(amount) do
  if Decimal.positive?(amount) do
    :ok
  else
    {:error, :amount_must_be_positive}
  end
end

defp validate_limit(amount, limit) do
  if Decimal.lte?(amount, limit) do
    :ok
  else
    {:error, :amount_exceeds_limit}
  end
end
```

#### Pattern 3: Pattern Match on Decimal Structure

**Before** (FORBIDDEN):
```elixir
def discount(amount) when Decimal.positive?(amount) do
  Decimal.mult(amount, Decimal.new("0.9"))
end
```

**After** (ALTERNATIVE 1 - Pattern Match Sign):
```elixir
# Decimal struct: %Decimal{sign: 1 | -1, coef: integer, exp: integer}

def discount(%Decimal{sign: 1} = amount) do
  # sign: 1 = positive, -1 = negative
  Decimal.mult(amount, Decimal.new("0.9"))
end

def discount(%Decimal{sign: -1}) do
  {:error, :negative_amount}
end
```

**After** (ALTERNATIVE 2 - Validate in Body):
```elixir
def discount(%Decimal{} = amount) do
  cond do
    Decimal.positive?(amount) ->
      {:ok, Decimal.mult(amount, Decimal.new("0.9"))}
    true ->
      {:error, :negative_amount}
  end
end
```

#### Pattern 4: Comprehensive Validation Pipeline

**Before** (FORBIDDEN):
```elixir
def create_invoice(customer_id, amount)
    when is_binary(customer_id) and Decimal.positive?(amount) do
  # Create invoice
end
```

**After** (REQUIRED):
```elixir
def create_invoice(customer_id, amount)
    when is_binary(customer_id) do  # ✅ Only BIFs in guard
  with :ok <- validate_amount(amount),
       {:ok, customer} <- fetch_customer(customer_id),
       {:ok, invoice} <- build_invoice(customer, amount) do
    {:ok, invoice}
  else
    {:error, reason} -> {:error, reason}
  end
end

defp validate_amount(%Decimal{} = amount) do
  cond do
    Decimal.positive?(amount) -> :ok
    Decimal.equal?(amount, Decimal.new(0)) -> {:error, :zero_amount}
    true -> {:error, :negative_amount}
  end
end

defp validate_amount(_), do: {:error, :invalid_amount_type}
```

### Migration Impact

**Files Requiring Refactoring** (4 total):

```
High Priority (compilation blockers):
  - apps/prismatic_web/lib/prismatic_web/contexts/financial_calculator.ex
  - apps/prismatic/lib/prismatic/validation/amount.ex

Low Priority (test fixtures):
  - test/support/decimal_fixtures.ex (2 instances)
```

**Estimated Effort**: 1-2 hours (simple refactoring)

### Benefits of Body Validation

1. **Telemetry Integration**:
   ```elixir
   defp validate_amount(amount) do
     :telemetry.execute([:app, :validation, :amount, :start], %{}, %{amount: amount})

     result = if Decimal.positive?(amount), do: :ok, else: {:error, :negative}

     :telemetry.execute([:app, :validation, :amount, :stop], %{}, %{result: result})
     result
   end
   ```

2. **Enhanced Logging**:
   ```elixir
   defp validate_amount(amount) do
     if Decimal.positive?(amount) do
       :ok
     else
       Logger.warning("Invalid amount received",
         amount: Decimal.to_string(amount),
         sign: amount.sign
       )
       {:error, :negative_amount}
     end
   end
   ```

3. **Detailed Error Messages**:
   ```elixir
   defp validate_amount(amount) do
     cond do
       Decimal.positive?(amount) ->
         :ok
       Decimal.equal?(amount, Decimal.new(0)) ->
         {:error, :zero_amount, "Amount must be greater than zero"}
       true ->
         {:error, :negative_amount, "Amount cannot be negative: #{Decimal.to_string(amount)}"}
     end
   end
   ```

---

## Alternatives Considered

### Alternative 1: Custom Guard Macro

**Rejected**: Macros can't extend guard BIF whitelist. Elixir compiler restriction.

```elixir
# This doesn't work
defmacro is_positive_decimal(amount) do
  quote do
    Decimal.positive?(unquote(amount))  # Still not a BIF
  end
end
```

### Alternative 2: Compile-Time Guard Generation

**Rejected**: Would require modifying Decimal library source, fragile maintenance.

### Alternative 3: Pattern Match Only (No Runtime Validation)

**Rejected**: Insufficient - Decimal internals (sign, coef, exp) require understanding internal representation. Direct pattern matching on struct fields is fragile:

```elixir
# Fragile - relies on internal Decimal representation
def process(%Decimal{sign: 1, coef: coef, exp: exp})
    when coef > 0 do
  # What if Decimal changes internal representation?
end
```

---

## Compliance Verification

### Local Development
```bash
# Pre-commit hook scans staged files
git commit -m "fix: update amount validation"
# → Blocks if Decimal.* in guards
```

### Continuous Integration
```bash
# CI job fails on guard violations
.github/workflows/quality-gates.yml
  → STATIC ANALYSIS - Guard Functions job
  → Exit 1 if violations found
```

### Developer Education

**IDE Integration** (Elixir LS):
```json
{
  "elixirLS.dialyzerEnabled": true,
  "elixirLS.suggestSpecs": true,
  "elixirLS.signatureAfterComplete": true
}
```

**Compiler Feedback**:
```elixir
# Developer gets immediate feedback
** (CompileError) lib/broken.ex:2: cannot invoke remote function
Decimal.positive?/1 inside a guard

Hint: Move Decimal validation to function body:
  def process(amount) do
    if Decimal.positive?(amount) do
      # logic
    end
  end
```

---

## BIF Reference

### Allowed Guard Functions

**Type Checks**:
- `is_atom/1`, `is_binary/1`, `is_bitstring/1`, `is_boolean/1`
- `is_float/1`, `is_integer/1`, `is_list/1`, `is_map/1`
- `is_nil/1`, `is_number/1`, `is_pid/1`, `is_port/1`
- `is_reference/1`, `is_tuple/1`, `is_function/1`, `is_function/2`

**Arithmetic**:
- `abs/1`, `div/2`, `rem/2`
- Binary operators: `+`, `-`, `*`, `/`
- Comparison: `==`, `!=`, `<`, `>`, `<=`, `>=`, `===`, `!==`

**Binary/List**:
- `binary_part/3`, `bit_size/1`, `byte_size/1`
- `hd/1`, `tl/1`, `length/1`
- `elem/2`, `tuple_size/1`
- `map_size/1`

**Other**:
- `node/0`, `node/1`, `self/0`

**Full List**: https://hexdocs.pm/elixir/guards.html#list-of-allowed-functions-and-operators

---

## References

- **Elixir Guards Documentation**: https://hexdocs.pm/elixir/guards.html
- **Decimal Library**: https://hexdocs.pm/decimal/Decimal.html
- **Hygiene Implementation Report**: `/HYGIENE_IMPLEMENTATION_REPORT.md`
- **Pre-commit Hook**: `/.githooks/pre-commit`
- **CI Workflow**: `/.github/workflows/quality-gates.yml`

---

## Revision History

| Version | Date       | Author             | Changes                             |
|---------|------------|--------------------|-------------------------------------|
| 1.0     | 2025-10-19 | Static Gatekeeper  | Initial decision and enforcement    |

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
