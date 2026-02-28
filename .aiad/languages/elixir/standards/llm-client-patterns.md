# LLM Client Return Type Standards

**Version**: 1.0.0
**Created**: 2025-11-24
**Source**: Operation Type Inference Fix learnings (Bravo Squad)
**Enforcement**: Quality gates + pattern matching verifier

---

## 🎯 Standard LLM Client Return Pattern

### Rule 1: All LLM Clients Return 3-Tuple
**Mandatory**: ✅ **ALL** LLM client implementations MUST return:

```elixir
# Success case - 3-tuple
{:ok, response :: String.t(), usage :: usage_stats()}

# Error case - 2-tuple
{:error, reason :: atom() | String.t()}
```

**Never** return 2-tuple for success!

---

### Rule 2: Pattern Matching Must Use 3-Tuple
**Example - WRONG**:
```elixir
case LLMClient.run(provider, prompt) do
  {:ok, content} -> {:ok, content}  # ❌ 2-tuple - CRASH!
  {:error, reason} -> {:error, reason}
end

# Result: FunctionClauseError at runtime!
```

**Example - CORRECT**:
```elixir
case LLMClient.run(provider, prompt) do
  {:ok, response, usage} -> {:ok, response}  # ✅ 3-tuple
  {:error, reason} -> {:error, reason}
end

# If usage not needed:
case LLMClient.run(provider, prompt) do
  {:ok, response, _usage} -> {:ok, response}  # ✅ Use _usage
  {:error, reason} -> {:error, reason}
end
```

---

### Rule 3: Always Document Return Types
**Requirement**: ✅ **DOCUMENT** 3-tuple returns in @doc and @spec

**Example**:
```elixir
@doc """
Runs LLM provider with given prompt.

## Returns

- `{:ok, response, usage}` - Success with response content and usage statistics
- `{:error, reason}` - Failure with error reason
"""
@spec run(provider(), prompt(), options()) ::
  {:ok, String.t(), usage_stats()} | {:error, atom()}
def run(provider, prompt, opts \\ [])
```

---

### Rule 4: Never Discard Usage
**Requirement**: ✅ **ALWAYS** capture usage (even if unused with `_usage`)

**Rationale**: Usage tracking is critical for cost monitoring, rate limiting, and analytics.

**Example**:
```elixir
# WRONG: Pattern doesn't capture usage
{:ok, content} -> process(content)

# CORRECT: Capture usage even if unused
{:ok, content, _usage} -> process(content)

# BEST: Track usage
{:ok, content, usage} ->
  track_usage(usage)
  process(content)
```

---

### Rule 5: Consistent Error Handling
**Requirement**: ✅ **EXPLICIT** error case handling

**Example**:
```elixir
case LLMClient.run(provider, prompt) do
  {:ok, response, usage} ->
    {:ok, response}

  {:error, :rate_limit} ->
    # Handle rate limiting
    {:error, :rate_limit_exceeded}

  {:error, :timeout} ->
    # Handle timeouts
    {:error, :provider_timeout}

  {:error, reason} ->
    # Catch-all for other errors
    {:error, reason}
end
```

---

## 📊 Quality Gate Integration

### Automated Checks

#### LLM Client Contract Validator
```bash
mix quality.llm_client.contracts
```

Verifies:
- All LLM client implementations return 3-tuple
- All pattern matches use 3-tuple destructuring
- Usage is captured (not discarded)
- Error cases are handled

---

## 🔧 Implementation Checklist

All LLM client implementations must:

- [ ] Return `{:ok, response, usage}` on success
- [ ] Return `{:error, reason}` on failure
- [ ] Have @spec showing 3-tuple return
- [ ] Document 3-tuple in @doc with examples
- [ ] Pattern matches use 3-tuple destructuring
- [ ] Usage is tracked or explicitly ignored with `_usage`
- [ ] Error cases are explicitly handled
- [ ] Regression tests cover all return cases

---

## 🐛 Common Bugs Prevented

### Bug 1: FunctionClauseError from Arity Mismatch
**Problem**: 2-tuple pattern, 3-tuple return
**Detection**: `/verify-patterns` command
**Prevention**: This standard + quality gates

### Bug 2: Usage Not Tracked
**Problem**: Usage stats lost/ignored
**Detection**: Manual code review
**Prevention**: Explicit `_usage` requirement

### Bug 3: Inconsistent Returns
**Problem**: Some providers return 2-tuple, some 3-tuple
**Detection**: Pattern matching audit
**Prevention**: Standard enforces 3-tuple for ALL

---

## ✅ Validation Workflow

```bash
# 1. Run pattern matching verification
/verify-patterns apps/prismatic_agents/

# 2. Run LLM client contract validator
mix quality.llm_client.contracts

# 3. Run tests including LLM client integration tests
mix test

# 4. Verify Dialyzer passes
mix dialyzer
```

---

**Maintained by**: AIAD Language Standards Committee
**Enforcement**: Automated quality gates + `/verify-patterns` command
**Status**: ✅ Validation Phase

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
