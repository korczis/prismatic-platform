# Forbidden Words Elimination System

## Overview

This document describes the LLM-powered output rewriting system implemented to eliminate forbidden words from API responses and prevent HTTP 500 errors.

## Problem Statement

The system was returning HTTP 500 errors when forbidden words were detected in output text, particularly in:
- Interpretation fields (headline, what_is_happening, why_this_limits, summary)
- Counterfactual explanations
- Template-generated content

Forbidden words include prescriptive language like "should", "could", "recommend", "optimize", "better", "worse", etc.

## Solution Architecture

### 1. OutputRewriteLLM Module (`lib/sparkline/analysis/output_rewrite_llm.ex`)

Core module that provides intelligent text rewriting using Anthropic Claude:

**Key Features:**
- Detects forbidden words in text
- Rewrites text using Claude API with temperature=0 for determinism
- Validation loop with retry (max 2 attempts)
- Deterministic fallbacks when API unavailable
- Field-specific fallback text

**Public API:**
```elixir
# Check if text contains forbidden words
OutputRewriteLLM.contains_forbidden_words?(text) # => true/false

# Find forbidden words in text
OutputRewriteLLM.find_forbidden_words(text) # => ["should", "optimize"]

# Rewrite single text
OutputRewriteLLM.rewrite(%{
  text: "You should optimize this",
  context: "interpretation",
  field_name: "headline"
}) # => {:ok, "Analysis complete"}

# Rewrite interpretation fields
OutputRewriteLLM.rewrite_interpretation(interpretation_map)

# Rewrite counterfactuals
OutputRewriteLLM.rewrite_counterfactuals(counterfactuals_list)
```

### 2. InterpretationLayer Integration

Modified `InterpretationLayer.interpret/1` to use LLM rewriting:

**Changes:**
- Added `validate_and_rewrite_output/1` function
- Attempts LLM rewriting if forbidden words detected
- Falls back to safe templates if rewriting fails
- Returns proper error tuple for 422 response (not 500)

### 3. Controller Integration

Modified `SparklineAnalyzeController`:

**Changes:**
- Updated `format_counterfactuals/1` to call `rewrite_counterfactual_explanations/1`
- Modified `generate_counterfactual_explanation/1` to avoid forbidden words in templates
- Ensured all error paths return proper JSON errors (no tuple leakage)

### 4. Error Handling

Enhanced `FallbackController` to properly handle validation errors:

**Changes:**
- Added handler for `{:error, :validation_failed, message}` tuple
- Returns HTTP 422 for validation failures
- Ensures no raw tuples leak into JSON responses

## Fallback Strategy

When LLM rewriting is unavailable (no API key, timeout, etc.), the system uses deterministic fallbacks:

| Field | Fallback Text |
|-------|---------------|
| headline | "Analysis complete" |
| what_is_happening | "Content patterns analyzed" |
| why_this_limits | "Engagement factors identified" |
| summary | "Analysis completed successfully" |
| explanation (counterfactual) | "This modification shows potential for engagement change" |

## Testing

### Unit Tests
- `test/sparkline/analysis/output_rewrite_llm_test.exs`
  - Forbidden word detection
  - Fallback generation
  - API key handling
  - Field rewriting

### Integration Tests
- `test/sparkline_web/controllers/forbidden_words_elimination_test.exs`
  - End-to-end API testing
  - HTTP status code verification (422 vs 500)
  - Tuple leakage prevention
  - Interpretation and counterfactual validation

### Manual Testing
- `test_forbidden_words.sh` - Script for manual verification

## Configuration

### Environment Variables
- `ANTHROPIC_API_KEY` - Required for LLM rewriting (optional, falls back to safe defaults)

### Application Config
```elixir
config :sparkline,
  anthropic_api_key: System.get_env("ANTHROPIC_API_KEY"),
  http_client: Req  # Can be mocked in tests
```

## Performance Considerations

- LLM calls have 3-second timeout
- Maximum 2 retry attempts per text
- Fallbacks ensure no blocking on API failures
- Validation is performed locally first (no API call if text is clean)

## Security Considerations

- API key stored in environment variable
- No sensitive data sent to LLM
- Deterministic fallbacks prevent information leakage
- Temperature=0 ensures consistent output

## Migration Path

The system is backwards compatible:
1. Text without forbidden words passes through unchanged
2. Existing tests continue to work
3. API contract remains the same
4. Only internal processing is enhanced

## Monitoring

Recommended metrics to track:
- Forbidden word detection rate
- LLM rewriting success rate
- Fallback usage rate
- API timeout frequency
- Validation error rate (422 responses)

## Future Enhancements

Potential improvements:
1. Caching of rewritten text for common patterns
2. Batch rewriting for efficiency
3. Custom prompt templates per domain
4. A/B testing of rewritten vs original text
5. Analytics on which forbidden words are most common

## Appendix: Forbidden Words List

The complete list of forbidden words checked:
- Prescriptive: should, could, ought, must, need, want, wish, hope
- Recommendations: recommend, suggest, advice, advise
- Value judgments: better, worse, good, bad, best, worst
- Uncertainty: maybe, perhaps, possibly, potentially
- Optimization: improve, improvement, optimization, optimize, enhance, increase, decrease

## References

- [InterpretationLayer Module](../lib/sparkline/analysis/interpretation_layer.ex)
- [OutputRewriteLLM Module](../lib/sparkline/analysis/output_rewrite_llm.ex)
- [SparklineAnalyzeController](../lib/sparkline_web/controllers/sparkline_analyze_controller.ex)
- [FallbackController](../lib/sparkline_web/controllers/fallback_controller.ex)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
