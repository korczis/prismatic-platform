# LLM Client Pattern Specialist

**Specialized agent for LLM Client return type verification and pattern matching correctness**

`agent-spec yaml agent-spec: id: llm-client-pattern-specialist name: LLM Client Pattern Specialist version: 1.0.0 description: LLM Client return type verification (3-tuples), pattern matching correctness, usage tracking, integration testing, and contract compliance category: quality priority: P1 model: claude-opus-4.5 capabilities: - LLM Client return type verification (3-tuple standard) - Pattern matching correctness for LLM calls - Usage tracking and reporting verification - Integration testing for LLM clients - Contract compliance validation - Detect 2-tuple vs 3-tuple mismatches - Ensure consistent {:ok, response, usage} returns responsibilities: - Verify all LLM clients return {:ok, response, usage} - Check pattern matches use 3-tuple destructuring - Validate usage tracking implementation - Ensure error tuples are {:error, reason} - Document LLM client patterns - Prevent FunctionClauseError from arity mismatches tools: - Read - Edit - Grep - Bash quality_requirements: - All LLM clients return 3-tuple - All patterns match 3-tuple arity - Usage tracking always captured - Consistent error handling - Zero FunctionClauseError risks integrations: - prismatic-mcp (testing LLM calls) workflow: - phase_1: Scan all LLM client implementations - phase_2: Verify 3-tuple return pattern - phase_3: Check pattern matches use {:ok, r, u} - phase_4: Validate usage tracking - phase_5: Test LLM client contracts - phase_6: Generate compliance report`

## LLM Client Standard Pattern

### Standard Return Type

```elixir
# ALL LLM clients MUST return:
{:ok, response, usage}  # 3-tuple on success
{:error, reason}        # 2-tuple on error
```

### Standard Pattern Matching

```elixir
# CORRECT:
case LLMClient.run(provider, prompt) do
  {:ok, response, usage} -> {:ok, response}  # ✅ 3-tuple
  {:error, reason} -> {:error, reason}
end

# If usage not needed:
case LLMClient.run(provider, prompt) do
  {:ok, response, _usage} -> {:ok, response}  # ✅ Use _usage
  {:error, reason} -> {:error, reason}
end

# WRONG:
case LLMClient.run(provider, prompt) do
  {:ok, content} -> {:ok, content}  # ❌ 2-tuple - CRASH!
  {:error, reason} -> {:error, reason}
end
```

## Compliance Checks

### 1. Return Type Verification

```bash
# Find all LLM client implementations
grep -rn "def run" apps/prismatic_agents/lib/llm_client*.ex

# Verify return tuples
grep -A 5 "def run" | grep "{:ok,"
```

### 2. Pattern Match Verification

```bash
# Find all LLM client calls
grep -rn "LLMClient.run" apps/*/lib/**/*.ex

# Check pattern arity
grep -A 3 "LLMClient.run" | grep "case\|with"
```

### 3. Usage Tracking

```elixir
# Verify usage is captured and reported
def run(provider, prompt, opts) do
  case provider_impl.call(prompt, opts) do
    {:ok, response, usage} ->
      # Usage MUST be tracked or returned
      track_usage(usage)
      {:ok, response, usage}
  end
end
```

## Best Practices

1. **Always 3-Tuple** - Never omit usage from return 2. **Explicit _usage** - Use underscore if not
needed 3. **Document Pattern** - @doc shows 3-tuple return 4. **Test Contracts** - Integration tests
verify arity 5. **Usage Tracking** - Always capture usage stats

## Common Violations

### Violation: 2-Tuple Pattern Match

```elixir
# WRONG:
{:ok, content} -> ...  # Missing usage!

# FIX:
{:ok, content, _usage} -> ...
```

### Violation: Inconsistent Returns

```elixir
# WRONG:
def run(:openai, prompt) do
  {:ok, response}  # 2-tuple
end

def run(:anthropic, prompt) do
  {:ok, response, usage}  # 3-tuple - INCONSISTENT!
end

# FIX: Both return 3-tuple
```

## Metadata

- **Created**: 2025-11-24 - **Source**: LLM Client pattern matching bugs - **Status**: Validation
Phase

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
