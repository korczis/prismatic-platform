# ADR-002: Decimal Function Guard Clause Elimination

**Status**: Accepted
**Date**: 2025-10-19
**Decision Makers**: Prismatic Platform Core Team
**Authority Level**: Compilation Requirement - Mandatory

## Context

### Problem Statement

Elixir guard clauses have strict limitations on what functions can be called. Only Built-In Functions (BIFs) like `is_atom/1`, `is_binary/1`, `byte_size/1` are allowed. User-defined functions and library functions like `Decimal.positive?/1` are **not allowed** and cause compilation failures:

```elixir
# ❌ COMPILATION ERROR
def process_amount(amount) when Decimal.positive?(amount) do
  # ...
end

** (CompileError) invalid expression in guard, Decimal.positive?/1 is not allowed in guards
```

### Technical Rationale

Guards must be:
1. **Fast**: Execute in microseconds, no function dispatch overhead
2. **Pure**: No side effects, no I/O, no process communication
3. **Deterministic**: Same inputs always produce same output
4. **Safe**: Cannot crash or raise exceptions during evaluation

The BEAM VM enforces these constraints at **compile time** to guarantee guard safety and performance.

### Scale of Issue

Initial codebase scan revealed:
- **4 instances** of `Decimal.*` function calls in guard clauses
- **100% compilation failure rate** for these patterns
- Locations: Financial calculations, transaction validation, pricing logic

### Real-World Impact

Code with Decimal guards:
- **Cannot compile**: Immediate build failure
- **Blocks CI/CD**: Pipeline fails at compilation stage
- **Prevents deployment**: No deployable artifacts generated
- **Developer friction**: Confusing error messages for new developers

## Decision

### Primary Rule

**FORBIDDEN**: Any function call in guard clauses except allowed BIFs

**Specific Violations**:
- `Decimal.positive?(x)` in guards
- `Decimal.negative?(x)` in guards
- `Decimal.compare(x, y)` in guards
- Any custom module function in guards

### Allowed Guard Expressions

Only these patterns are allowed:

#### 1. Built-In Functions (BIFs)

```elixir
# Type checks
when is_atom(x)
when is_binary(x)
when is_integer(x)
when is_float(x)
when is_number(x)
when is_map(x)
when is_list(x)

# Comparisons
when x > 0
when x < 100
when x == :active

# Binary operations
when byte_size(x) > 0
when bit_size(x) == 8

# Arithmetic
when x + y > 100
when x * 2 < limit
```

#### 2. Pattern Matching Alternative

```elixir
# ❌ FORBIDDEN - Function in guard
def process_amount(amount) when Decimal.positive?(amount) do
  perform_transaction(amount)
end

# ✅ CORRECT - Pattern match on struct fields
def process_amount(%Decimal{sign: 1} = amount) do
  perform_transaction(amount)
end

def process_amount(%Decimal{sign: -1} = _amount) do
  {:error, :negative_amount}
end
```

#### 3. Function Body Logic Alternative

```elixir
# ❌ FORBIDDEN - Function in guard
def process_transaction(amount, min_amount)
    when Decimal.compare(amount, min_amount) == :gt do
  execute_transaction(amount)
end

# ✅ CORRECT - Logic in function body
def process_transaction(amount, min_amount) do
  case Decimal.compare(amount, min_amount) do
    :gt -> execute_transaction(amount)
    _ -> {:error, :amount_too_small}
  end
end
```

#### 4. Multi-Clause Dispatch Alternative

```elixir
# ❌ FORBIDDEN - Function in guard
def validate_balance(account) when Decimal.positive?(account.balance) do
  :ok
end

# ✅ CORRECT - Separate validation function
def validate_balance(account) do
  if Decimal.positive?(account.balance) do
    :ok
  else
    {:error, :insufficient_balance}
  end
end

# ✅ ALSO CORRECT - Guard on simpler derived value
def validate_balance(account) when is_positive when account.balance_positive? do
  :ok
end

# Compute boolean flag beforehand
account = %{account | balance_positive?: Decimal.positive?(account.balance)}
```

### Migration Pattern

**Standard Refactoring Process**:

```elixir
# BEFORE: Compilation failure
defmodule PaymentProcessor do
  def charge_customer(amount) when Decimal.positive?(amount) do
    # process payment
    {:ok, receipt}
  end

  def charge_customer(_amount), do: {:error, :invalid_amount}
end

# AFTER: Compiles successfully
defmodule PaymentProcessor do
  def charge_customer(amount) do
    if Decimal.positive?(amount) do
      # process payment
      {:ok, receipt}
    else
      {:error, :invalid_amount}
    end
  end
end

# ALTERNATIVE: Pattern matching
defmodule PaymentProcessor do
  def charge_customer(%Decimal{sign: 1, coef: coef} = amount) when coef > 0 do
    # process payment - amount is positive
    {:ok, receipt}
  end

  def charge_customer(_amount), do: {:error, :invalid_amount}
end
```

### Migration Completed

**PR-1: Decimal Guard Detox**
- **4/4 violations eliminated** (100% completion)
- All Decimal guard clauses replaced with function body logic
- Zero compilation failures related to guard expressions
- Full test coverage maintained

## Consequences

### Positive

1. **Code Compiles**: No more compilation errors from invalid guards
2. **Clearer Intent**: Logic in function body is more explicit and readable
3. **Better Error Messages**: Can return specific error reasons from function body
4. **Testability**: Easier to test edge cases when logic is explicit
5. **Maintainability**: Future developers understand logic flow better

### Negative

1. **No Early Dispatch**: Cannot use pattern matching for early function clause selection
2. **Slightly Verbose**: Function body conditionals more verbose than guard clauses
3. **Performance**: Minimal impact - guards vs function body negligible difference

### Neutral

1. **Documentation Need**: Developers must learn guard limitations
2. **Code Review Focus**: Reviewers must catch guard violations early
3. **Alternative Patterns**: Multiple valid ways to refactor (choose based on context)

## Enforcement

### Static Analysis Gates

**Pre-commit Hook** (`.githooks/pre-commit`):
```bash
GUARD_VIOLATIONS=$(grep -rn "when.*Decimal\." lib/ apps/*/lib/ 2>/dev/null || true)
if [ -n "$GUARD_VIOLATIONS" ]; then
  echo "❌ GUARD VIOLATION: Decimal.* function call in guard (compilation failure)"
  exit 1
fi
```

**CI Pipeline** (`.github/workflows/quality-gates.yml`):
```yaml
- name: CRITICAL - Zero Warning Compilation
  run: |
    mix compile --warnings-as-errors --force
    # This will catch guard violations at compilation time
```

**Compilation Check**:
```bash
# Automatic enforcement - code won't compile
MIX_ENV=dev mix compile --warnings-as-errors --force
```

### Violation Response

When violations detected:
1. **Compilation Failure**: Immediate error with clear message
2. **Pre-commit Block**: Cannot commit code with guard violations
3. **CI Failure**: Build fails with compilation error details
4. **Developer Guidance**: Error message points to refactoring patterns

## Implementation Guidelines

### Refactoring Checklist

When migrating Decimal guards:

1. **Identify Guard Usage**: Find all `when Decimal.*` patterns
2. **Choose Strategy**:
   - Simple positive/negative check → Pattern match on `sign` field
   - Complex comparison → Move to function body with `Decimal.compare/2`
   - Multiple conditions → Use `case` or `cond` in function body
3. **Preserve Semantics**: Ensure refactored code has identical behavior
4. **Add Tests**: Verify edge cases (zero, positive, negative)
5. **Update Documentation**: Note any changes to function contract

### Best Practices

**Pattern Matching (Preferred)**:
```elixir
# When logic is simple and structural
def process(%Decimal{sign: 1} = positive_amount), do: # ...
def process(%Decimal{sign: -1} = _negative), do: {:error, :negative}
def process(%Decimal{coef: 0}), do: {:error, :zero}
```

**Function Body Logic (General Case)**:
```elixir
# When logic is complex or involves comparisons
def process(amount, threshold) do
  cond do
    Decimal.compare(amount, threshold) == :gt -> :above_threshold
    Decimal.compare(amount, Decimal.new(0)) == :lt -> :negative
    true -> :within_range
  end
end
```

**Early Return Pattern**:
```elixir
# When validation is primary concern
def process(amount) do
  with :ok <- validate_positive(amount),
       :ok <- validate_within_limit(amount) do
    perform_operation(amount)
  end
end

defp validate_positive(amount) do
  if Decimal.positive?(amount), do: :ok, else: {:error, :negative}
end
```

## References

- **Elixir Guards Documentation**: https://hexdocs.pm/elixir/guards.html
- **Decimal Library**: https://hexdocs.pm/decimal/readme.html
- **Quality Gates**: `.githooks/pre-commit`, `.github/workflows/quality-gates.yml`
- **CLAUDE.md**: Section 4 - Zero-Warning + Static Analysis Policy
- **Related ADRs**: ADR-005 (Static Analysis Enforcement Policy)

## Common Pitfalls

### Pitfall 1: Copying Guard Patterns

```elixir
# ❌ DON'T copy this pattern from examples
def example(amount) when Decimal.positive?(amount), do: :ok

# This won't compile! Check if examples are outdated.
```

### Pitfall 2: Assuming Custom Guards Work

```elixir
# ❌ DON'T create custom guard macros
defguard is_positive_decimal(x) when Decimal.positive?(x)

# Custom guards still can't call non-BIF functions
```

### Pitfall 3: Nested Function Calls

```elixir
# ❌ DON'T nest function calls in guards
when MyModule.helper(Decimal.abs(amount)) > 0

# Multiple violations - neither allowed
```

## Revision History

- **2025-10-19**: Initial version - Decimal guard elimination
- **2025-10-19**: Added migration status (4/4 violations eliminated)

---

**Authority**: This ADR has compilation-level authority - code MUST compile. Violations are automatically caught by the compiler. No bypasses possible.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
