# Code-Comment Consistency Standards

**Version**: 1.0.0
**Created**: 2025-11-24
**Source**: Operation Type Inference Fix learnings
**Key Lesson**: **Comments can lie, code is truth**

---

## 🎯 Core Principle: Code is Source of Truth

**Rule**: ✅ **CODE** is the authoritative source, not comments

**From Real Bug**:
```elixir
# COMMENT SAID:
# TODO: Current LLM client returns {:ok, content, usage}  # 3-tuple!

# CODE DID:
{:ok, content} -> {:ok, content}  # 2-tuple pattern!

# RESULT: Comment was correct, code was wrong! FunctionClauseError at runtime.
```

**Lesson**: Always verify code matches documentation through static analysis and testing.

---

## 📋 Standards

### 1. Verify Examples in Documentation
**Rule**: ✅ **TEST** all code examples in @doc

```elixir
@doc """
## Examples

    iex> MyModule.add(1, 2)
    3

    iex> MyModule.add(-1, 1)
    0
"""
```

**Requirement**: These examples must be tested (doctests or explicit tests).

---

### 2. Update Comments When Code Changes
**Rule**: ✅ **SYNCHRONIZE** documentation with code changes

**Process**:
1. Change code
2. Update @doc
3. Update @spec
4. Update inline comments
5. Update examples
6. Run tests

---

### 3. Never Rely on TODOs for Critical Info
**Rule**: ❌ **NEVER** put critical information only in TODO comments

**Wrong**:
```elixir
# TODO: This function returns 3-tuple now
{:ok, content} -> ...  # But code still uses 2-tuple!
```

**Right**:
```elixir
@spec run(provider(), prompt()) :: {:ok, String.t(), usage_stats()} | {:error, atom()}
@doc """
Returns 3-tuple: {:ok, response, usage} on success.
"""
def run(provider, prompt) do
  case do_run(provider, prompt) do
    {:ok, response, usage} -> {:ok, response, usage}
  end
end
```

---

### 4. Static Analysis for Consistency
**Rule**: ✅ **AUTOMATE** code-comment consistency checks

**Quality Gate**:
```bash
mix quality.docs.consistency
```

Checks:
- @doc examples match implementation
- @spec matches actual function signature
- Return types in docs match code
- Examples are testable and correct

---

### 5. Code Review for Documentation
**Rule**: ✅ **REVIEW** documentation changes with code changes

**Checklist**:
- [ ] @doc updated?
- [ ] @spec updated?
- [ ] Examples still correct?
- [ ] Inline comments accurate?
- [ ] Related docs updated?

---

## ✅ Validation Workflow

```bash
# 1. Run documentation consistency checker
mix quality.docs.consistency

# 2. Run doctests
mix test --only doctest

# 3. Verify examples
mix docs
# Open docs and manually verify examples make sense

# 4. Run full test suite
mix test
```

---

**Status**: ✅ Validation Phase

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
