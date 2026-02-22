# Elixir Typespec Best Practices

**Version**: 1.0.0
**Created**: 2025-11-24
**Source**: Operation Type Inference Fix learnings
**Enforcement**: Quality gates + pre-commit hooks

---

## 🎯 Core Principles

### 1. Ban Vague Typespecs in Public APIs
**Rule**: ❌ **NEVER** use `@spec function(term(), term()) :: term()` in public APIs

**Rationale**: Vague typespecs override specific union types, breaking Dialyzer type inference.

**Example - WRONG**:
```elixir
# Line 51: Specific typespec (CORRECT)
@spec run(provider(), prompt(), options()) :: result()

# Line 54: Vague typespec (WRONG - overrides above!)
@spec run(term(), term(), term()) :: term()

# Result: Dialyzer infers term() :: term(), loses all type information
```

**Example - CORRECT**:
```elixir
# One specific typespec only
@spec run(provider(), prompt(), options()) :: result()
def run(provider, prompt, opts \\ [])
```

---

### 2. One Authoritative Typespec Per Function
**Rule**: ✅ **ONE** @spec per function signature - no conflicts

**Rationale**: Multiple @spec declarations confuse Dialyzer and override each other unpredictably.

**Detection**:
```bash
# Find duplicate @spec for same function
grep -n "@spec run" my_module.ex
```

**Fix**: Keep most specific typespec, remove all others.

---

### 3. Prefer Union Types Over Broad Types
**Rule**: ✅ **PREFER** specific union types over `term()`, `any()`, or overly-broad types

**Example**:
```elixir
# WRONG:
@spec process(term()) :: term()

# CORRECT:
@spec process(String.t() | atom()) :: {:ok, result()} | {:error, reason()}
```

---

### 4. Document Complex Return Types
**Rule**: ✅ **USE** @typedoc for complex custom types

**Example**:
```elixir
@typedoc """
Result of LLM client run operation.

Contains response content, usage statistics, and metadata.
"""
@type result :: {:ok, response :: String.t(), usage :: usage_stats()} | {:error, reason :: atom()}
```

---

### 5. Avoid Typespec Conflicts in Delegation
**Rule**: ✅ **PRESERVE** type specificity through delegation chains

**Example - WRONG**:
```elixir
# Public API - specific types
@spec run(provider(), prompt()) :: result()
def run(provider, prompt), do: do_run(provider, prompt)

# Private delegation - vague types (TYPE INFO LOST!)
@spec do_run(term(), term()) :: term()
defp do_run(provider, prompt) ...
```

**Example - CORRECT**:
```elixir
# Public API
@spec run(provider(), prompt()) :: result()
def run(provider, prompt), do: do_run(provider, prompt)

# Private delegation - preserve types
@spec do_run(provider(), prompt()) :: result()
defp do_run(provider, prompt) ...
```

---

## 📊 Quality Gate Integration

### Automated Checks

#### 1. Typespec Conflict Detector
```bash
mix quality.typespecs.conflicts
```
Detects multiple @spec for same function.

#### 2. Vague Typespec Detector
```bash
mix quality.typespecs.vague
```
Finds `term() :: term()` patterns in public APIs.

#### 3. Delegation Chain Validator
```bash
mix quality.typespecs.delegation
```
Ensures types preserved through delegation.

---

## 🔧 Troubleshooting Guide

### Problem: Dialyzer Warning "Function has no local return"
**Cause**: Conflicting typespecs causing Dialyzer to infer `none()`
**Fix**: Remove vague typespecs, keep specific ones

### Problem: "The contract ... conflicts with the success typing"
**Cause**: @spec doesn't match actual implementation
**Fix**: Update @spec to match code or fix implementation

### Problem: Type information lost through delegation
**Cause**: Private functions have vague typespecs
**Fix**: Add specific typespecs to all delegation chain functions

---

## ✅ Checklist

Before committing code with typespecs:

- [ ] One @spec per function (no duplicates)
- [ ] No `term() :: term()` in public APIs
- [ ] Union types for multiple possible returns
- [ ] @typedoc for complex custom types
- [ ] Types preserved through delegation
- [ ] Dialyzer passes with zero warnings
- [ ] Quality gates pass

---

## 📚 Further Reading

- [Elixir Typespecs Documentation](https://hexdocs.pm/elixir/typespecs.html)
- [Dialyzer User Guide](https://www.erlang.org/doc/man/dialyzer.html)
- [Operation Type Inference Fix Session](.claude/session-context/2025-11-24-operation-type-inference-fix-complete.md)

---

**Maintained by**: AIAD Language Standards Committee
**Enforcement**: Automated quality gates + CI/CD pipeline
**Status**: ✅ Validation Phase

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
