# ENGINE V1.6 LLM JUDGE AUDIT REPORT

## Executive Summary
Comprehensive audit of current Anthropic LLM usage in the Sparkline platform to assess integration points for Engine v1.6 LLM Judge implementation.

## Current LLM Usage Analysis

### 1. Existing Anthropic Integrations

#### A. LLMTextClassifier (`lib/sparkline/analysis/llm_text_classifier.ex`)
- **Model**: claude-3-haiku-20240307
- **Temperature**: 0.1 (deterministic)
- **Purpose**: Validity gate for input text classification
- **Timeout**: 5000ms
- **Fallback**: Heuristic classification when API unavailable
- **JSON Output**: Strict schema with valid/confidence/failure_code/reason

#### B. InterpretationLLM (`lib/sparkline/analysis/interpretation_llm.ex`)
- **Model**: claude-3-haiku-20240307
- **Temperature**: 0.3 (low variation)
- **Purpose**: Post-processing for human-readable explanations
- **Timeout**: 5000ms
- **Fallback**: Static interpretation when API unavailable
- **JSON Output**: headline/what_is_happening/why_this_limits/summary

#### C. Vision Providers (`lib/sparkline/vision/providers/anthropic.ex`)
- **Model**: Configurable (claude-3 variants)
- **Temperature**: 0.7 (creative)
- **Purpose**: Image analysis and perception
- **Timeout**: Configurable
- **Integration**: Full provider abstraction

### 2. Determinism Configuration

#### Current Temperature Settings:
```
- LLMTextClassifier: 0.1 (highly deterministic)
- InterpretationLLM: 0.3 (mostly deterministic)
- Vision: 0.7 (creative, non-deterministic)
- ClaudeIntegration: 0.3 (mostly deterministic)
```

#### Deterministic Guarantees:
- **Present**: Low temperatures (0.1-0.3)
- **Missing**: No explicit caching mechanism
- **Missing**: No seed parameter usage
- **Present**: Structured JSON prompts for consistent output

### 3. API Key Management

#### Configuration Sources (in order):
1. `CLAUDE_API_KEY` environment variable
2. `ANTHROPIC_API_KEY` environment variable
3. `:claude_api_key` application config
4. `:anthropic_api_key` application config

#### Current Implementation:
```elixir
defp get_api_key do
  System.get_env("CLAUDE_API_KEY") ||
    System.get_env("ANTHROPIC_API_KEY") ||
    Application.get_env(:sparkline, :claude_api_key) ||
    Application.get_env(:sparkline, :anthropic_api_key)
end
```

## Engine v1.6 LLM Judge Requirements

### Required Schema
```json
{
  "coherence": "coherent|weak|nonsense|spam",
  "genre": "insight|reflection|how_to|announcement|story|rant|other",
  "tier1_specificity_ok": true,
  "notes": "internal only"
}
```

### Integration Points Identified

#### 1. Decision Layer Integration (`response_formatter.ex`)
- **Current**: Lines 22-27 handle confidence-based decision
- **Required Change**: Add LLM Judge call before decision for confidence 0.30-0.65 range
- **Implementation**: Insert coherence check before `do_not_post` determination

#### 2. Counterfactual Filtering (`analysis_json.ex`)
- **Current**: Lines 1620-1664 build stratified counterfactuals
- **Required Change**: Filter based on genre from LLM Judge
- **Implementation**: Add genre-aware suppression logic

#### 3. Tier 1 Specificity Check
- **Current**: Generic advice detection not implemented
- **Required Change**: LLM Judge validates Tier 1 isn't generic
- **Implementation**: Return empty Tier 1 when judge says too generic

### Determinism Analysis

#### Current Gaps:
1. **No seed parameter** - Anthropic API supports seeds but not used
2. **No response caching** - Same input could get different results
3. **No fingerprinting** - No hash-based caching of LLM responses

#### Recommendations for Determinism:
1. **Add seed parameter**: Use content hash as seed
2. **Implement response cache**: ETS-based with 24h TTL
3. **Add temperature=0**: For maximum determinism
4. **Use `max_tokens` constraint**: Limit variation

### Revertability Assessment

#### Clean Revert Points:
1. **Feature flag exists**: Can gate LLM Judge via config
2. **Modular design**: LLM Judge as separate module
3. **Fallback path**: Can default to current behavior if disabled
4. **Version marking**: v1.6.0 → v1.6.1 transition clear

#### Required for Clean Revert:
1. Preserve all current code paths
2. Gate new behavior behind feature flag
3. Ensure no data migrations
4. Keep contract unchanged

## Implementation Readiness

### ✅ Ready
- Anthropic API integration patterns established
- JSON parsing and validation in place
- Timeout and fallback handling proven
- HTTP client abstraction for testing

### ⚠️ Needs Implementation
- Deterministic caching mechanism
- Seed parameter for reproducibility
- LLM Judge specific module
- Integration into decision flow

### ❌ Risks
- No current determinism guarantee without caching
- Temperature settings vary across modules
- No unified LLM configuration management

## Recommendations

### 1. Create LLMJudgeV1 Module
- Inherit patterns from LLMTextClassifier
- Use temperature=0 for determinism
- Add content-based seeding
- Implement ETS cache with hash keys

### 2. Integration Strategy
- Add as pre-processor to decision logic
- Call only when confidence in [0.30, 0.65]
- Cache results for 24 hours
- Feature flag: `:llm_judge_enabled`

### 3. Determinism Enforcement
```elixir
defp make_deterministic_request(content, api_key) do
  cache_key = :crypto.hash(:sha256, content) |> Base.encode16()

  case EtsCache.get(:llm_judge, cache_key) do
    {:ok, cached} -> {:ok, cached}
    :miss ->
      result = make_claude_request(prompt, api_key, temperature: 0, seed: cache_key)
      EtsCache.put(:llm_judge, cache_key, result, ttl: 86400)
      result
  end
end
```

## Audit Conclusion

The platform has robust Anthropic integration infrastructure. The LLM Judge can be cleanly integrated by:
1. Creating a new module following existing patterns
2. Using temperature=0 and caching for determinism
3. Gating behind feature flag for revertability
4. Preserving all contracts to avoid breaking changes

**Next Step**: Implement LLMJudgeV1 module with deterministic caching and integrate into decision flow.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
