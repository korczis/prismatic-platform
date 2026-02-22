# Pattern Matching Standards

**Version**: 1.0.0
**Created**: 2025-11-24
**Source**: Operation Type Inference Fix learnings (Bravo Squad)
**Enforcement**: Quality gates + automated pattern verification

---

## 🎯 Core Principles

### 1. Verify Arity Matches Return Type
**Rule**: ✅ **ALWAYS** verify pattern arity matches function return type

**Common Bug**:
```elixir
# Function returns 3-tuple
def get_data() do
  {:ok, result, metadata}
end

# Pattern expects 2-tuple - CRASH!
case get_data() do
  {:ok, result} -> process(result)  # ❌ FunctionClauseError!
end

# Fix - match 3-tuple
case get_data() do
  {:ok, result, _metadata} -> process(result)  # ✅
end
```

---

### 2. Specific Patterns Before General Catch-Alls
**Rule**: ✅ **ORDER** patterns from specific to general

**Example - WRONG**:
```elixir
def process(data) do
  case data do
    %{type: :user} -> handle_user(data)
    %{type: _} -> handle_generic(data)  # ← Catches everything
    %{type: :admin} -> handle_admin(data)  # ← UNREACHABLE!
  end
end
```

**Example - CORRECT**:
```elixir
def process(data) do
  case data do
    %{type: :user} -> handle_user(data)
    %{type: :admin} -> handle_admin(data)  # ← Now reachable
    %{type: _} -> handle_generic(data)  # ← Catch-all at end
  end
end
```

---

### 3. Avoid Unreachable Clauses
**Rule**: ❌ **NEVER** have unreachable pattern clauses

**Detection**:
```bash
# Compiler warnings
warning: this clause for foo/1 cannot match because a previous clause at line X always matches
```

**Prevention**: Order clauses correctly, use pattern specificity analysis

---

### 4. Comprehensive Pattern Coverage
**Rule**: ✅ **COVER** all possible cases or use explicit catch-all

**Example - WRONG** (missing cases):
```elixir
case result do
  {:ok, data} -> process(data)
  # Missing {:error, reason} case!
end
```

**Example - CORRECT**:
```elixir
case result do
  {:ok, data} -> process(data)
  {:error, reason} -> handle_error(reason)
end
```

---

### 5. Explicit Error Handling
**Rule**: ✅ **EXPLICIT** error case handling - never ignore errors

**Example**:
```elixir
# GOOD: All cases handled
case operation() do
  {:ok, result} -> {:ok, result}
  {:error, :not_found} -> {:error, :resource_not_found}
  {:error, :timeout} -> {:error, :operation_timeout}
  {:error, reason} -> {:error, reason}  # Catch-all for other errors
end
```

---

## 📊 Quality Gate Integration

### Automated Checks

#### Pattern Match Arity Verifier
```bash
mix quality.patterns.arity
```
Detects 2-tuple vs 3-tuple mismatches.

#### Unreachable Clause Detector
```bash
mix quality.patterns.reachability
```
Finds unreachable pattern clauses.

#### Pattern Coverage Analyzer
```bash
mix quality.patterns.coverage
```
Ensures all cases are handled.

---

## 🔧 Best Practices

### 1. Pin Operator for Constants
```elixir
expected = :ok

case result do
  {:ok, ^expected} -> success()  # Pin to match specific value
  {:ok, _} -> other_success()
end
```

### 2. Guard Clauses for Additional Checks
```elixir
def process(data) when is_list(data) and length(data) > 0 do
  # Process non-empty list
end

def process(_), do: {:error, :invalid_input}
```

### 3. Pattern Matching in Function Heads
```elixir
# GOOD: Pattern in function head
def handle_response({:ok, data, _usage}), do: process(data)
def handle_response({:error, reason}), do: log_error(reason)

# vs case statement in body
def handle_response(result) do
  case result do
    {:ok, data, _usage} -> process(data)
    {:error, reason} -> log_error(reason)
  end
end
```

---

## ✅ Validation Checklist

Before committing pattern matching code:

- [ ] Arity matches function return types
- [ ] Specific patterns before general ones
- [ ] No unreachable clauses
- [ ] All cases covered or explicit catch-all
- [ ] Error cases explicitly handled
- [ ] Tests for each pattern clause
- [ ] `/verify-patterns` passes

---

## 🐛 Common Bugs Prevented

### Bug 1: Arity Mismatch
**Problem**: Pattern expects wrong tuple size
**Prevention**: `/verify-patterns` command

### Bug 2: Unreachable Clauses
**Problem**: Catch-all hides specific cases
**Prevention**: Compiler warnings + pattern ordering

### Bug 3: Missing Error Handling
**Problem**: Only success case handled
**Prevention**: Pattern coverage analyzer

---

**Maintained by**: AIAD Language Standards Committee
**Enforcement**: Automated quality gates + `/verify-patterns` command
**Status**: ✅ Validation Phase

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
