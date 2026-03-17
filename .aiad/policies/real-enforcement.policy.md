# REAL (Reality Enforcement Absolute Lock) Doctrine

**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Version**: 1.0.0
**Created**: 2026-03-17
**Pillar**: 16th doctrine pillar

## Purpose

REAL systematically eliminates naive implementations, stubs, mocks, hardcoded values,
placeholder content, and fake data from production code (`lib/`). Every function must
operate on real data, produce real results, and handle real failures.

## Core Principle

> If it's not real, it doesn't ship.

## What REAL Blocks

### 1. Stub Functions
```elixir
# BLOCKED: Empty or placeholder implementations
def process(data), do: :ok
def calculate(input), do: 0
def fetch_data(_params), do: {:ok, []}
```

### 2. Hardcoded Values Masquerading as Data
```elixir
# BLOCKED: Fake data pretending to be real
def get_score(_user), do: 78
def get_status(_id), do: "active"
def list_items, do: ["item1", "item2", "item3"]
```

### 3. Mock/Simulation Fallbacks in Production
```elixir
# BLOCKED: Mock data in rescue blocks
rescue
  _ -> {:ok, "mock_session_#{System.unique_integer()}"}
  _ -> {:ok, :mock_adapter}
```

### 4. Placeholder UI Content
```elixir
# BLOCKED: "Coming soon", "TBD", "Lorem ipsum" in templates
<p>Coming soon...</p>
<span>TBD</span>
<p>Feature description will be added here</p>
```

### 5. Hardcoded Example Data in Production Code
```elixir
# BLOCKED: Example/test data in lib/
%{platform: "LinkedIn", profile: "https://linkedin.com/in/target-user"}
%{source: "Collection #1", date: "2019-01", severity: "high"}
"example.com"
```

## What REAL Allows

### Legitimate Fallbacks
```elixir
# OK: Defensive fallback with logging
rescue
  error ->
    Logger.warning("Service unavailable: #{inspect(error)}")
    {:error, :service_unavailable}
```

### Configuration Defaults
```elixir
# OK: Documented configuration defaults
@default_timeout 5_000
@default_pool_size 10
@max_retries 3
```

### Type Examples in @doc/@moduledoc
```elixir
# OK: Documentation examples
@doc """
## Examples

    iex> calculate(42)
    {:ok, 84}
"""
```

### Test Files
```elixir
# OK: Mocks and stubs in test/ are fine
# REAL only enforces lib/ code
```

## Compliance Markers

Add to source files when justified:

```elixir
# REAL:FALLBACK_OK - Intentional fallback with error propagation
# REAL:DEFAULT_OK - Configuration default, not fake data
# REAL:DEMO_OK - Demo/seed data clearly marked and isolated
# REAL:SIMULATION_OK - Simulation mode with clear user indication
```

## Enforcement

### Pre-commit Hook
Hook `40-real-enforcement` validates all staged `.ex` files in `lib/`:

1. **Stub Detection**: Functions returning hardcoded values without logic
2. **Mock Rescue**: `rescue` blocks returning mock/fake data
3. **Placeholder UI**: "Coming soon", "TBD", "placeholder", "Lorem ipsum"
4. **Hardcoded Examples**: `example.com`, `test@test.com`, fake URLs
5. **Empty Implementations**: `do: :ok`, `do: nil`, `do: []` without guards

### Validation Command
```bash
just validate-real          # Run REAL doctrine validation
just real-audit             # Audit codebase for REAL violations
```

## Severity Levels

| Pattern | Severity | Action |
|---------|----------|--------|
| Mock data in rescue | CRITICAL | Block commit |
| Hardcoded fake data | HIGH | Block commit |
| Placeholder UI text | HIGH | Block commit |
| Empty stub function | MEDIUM | Block commit |
| "Coming soon" text | MEDIUM | Block commit |
| Documented defaults | EXEMPT | Allow |
| Test file mocks | EXEMPT | Allow |
