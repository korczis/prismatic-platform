# ValidityGate LLM Classifier Implementation

## Overview

The LLM Text Classifier is a production-ready component of the ValidityGate system that uses Claude AI to determine if input text is meaningful human language suitable for content analysis.

## Architecture

### Module Structure

```
lib/sparkline/analysis/
├── validity_gate.ex          # Main gate orchestrator (calls LLM classifier)
├── llm_text_classifier.ex    # Dedicated LLM classification module
└── claude_integration.ex     # Existing Claude API infrastructure
```

### Integration Flow

```mermaid
graph TD
    A[API Request] --> B[ValidityGate]
    B --> C[Character Check]
    C --> D[Pattern Check]
    D --> E[LLM Classifier]
    E --> F{Claude API Available?}
    F -->|Yes| G[Claude Classification]
    F -->|No| H[Fallback Heuristics]
    G --> I[Parse Response]
    H --> I
    I --> J{Valid?}
    J -->|Yes| K[Continue to Analysis]
    J -->|No| L[Return 400 Error]
```

## Features

### 1. Claude AI Integration

- Uses `claude-3-haiku-20240307` model for fast, cost-effective classification
- Structured prompts for consistent classification
- JSON response parsing with fallback handling
- Automatic retry logic with exponential backoff
- Rate limit handling

### 2. Conservative Classification

The classifier follows a **conservative approach**: when uncertain, content is marked as INVALID.

**Confidence Thresholds:**
- `invalid`: confidence <= 0.3
- `uncertain`: 0.3 < confidence < 0.6 (marked as invalid)
- `valid`: confidence >= 0.6

### 3. Failure Codes

The classifier categorizes invalid content with specific failure codes:

| Code | Description | Example |
|------|-------------|---------|
| `nonsensical` | Random characters, keyboard mashing | "qwfqwfqw afgegweg" |
| `noise` | Repetitive patterns, meaningless sequences | "aaaaaaa", "123123123" |
| `too_short` | Empty or insufficient content | "", " ", "a" |
| `unclear_intent` | Cannot determine meaning or purpose | Mixed gibberish |

### 4. Fallback Classification

When Claude API is unavailable, the system falls back to heuristic classification:

- **Keyboard mash detection**: Identifies common keyboard patterns (qwerty, asdf, etc.)
- **Repetition detection**: Finds repetitive character sequences
- **Word-like pattern analysis**: Counts recognizable word structures
- **Conservative scoring**: Uncertain cases default to invalid

## API Response Format

### Successful Classification (Valid Content)

```json
{
  "valid": true,
  "confidence": 0.95,
  "failure_code": null,
  "reason": "Clear semantic content with proper grammar"
}
```

### Failed Classification (Invalid Content)

```json
{
  "valid": false,
  "confidence": 0.15,
  "failure_code": "nonsensical",
  "reason": "Content appears to be random characters without meaning"
}
```

## Configuration

### Environment Variables

```bash
# Claude API Key (checked in order)
CLAUDE_API_KEY=sk-ant-xxx
ANTHROPIC_API_KEY=sk-ant-xxx

# Application config alternative
config :sparkline,
  claude_api_key: "sk-ant-xxx",
  anthropic_api_key: "sk-ant-xxx"
```

### Feature Flag

```elixir
# Enable/disable ValidityGate globally
Application.put_env(:sparkline, :validity_gate_enabled, true)
```

## Usage Examples

### Direct Classification

```elixir
alias Sparkline.Analysis.LLMTextClassifier

# Valid content
{:ok, result} = LLMTextClassifier.classify("This is a great product")
# => %{"valid" => true, "confidence" => 0.95, ...}

# Invalid gibberish
{:ok, result} = LLMTextClassifier.classify("qwfqwfqw afgegweg")
# => %{"valid" => false, "confidence" => 0.15, "failure_code" => "nonsensical", ...}
```

### Through ValidityGate

```elixir
# API endpoint with ValidityGate enabled
POST /api/v1/analyze
{
  "input_content": "qwfqwfqw afgegweg",
  "input_metadata": {"platform": "twitter"}
}

# Response: 400 Bad Request
{
  "error": {
    "code": "INVALID_CONTENT",
    "message": "Content validation failed",
    "validation_details": {
      "valid": false,
      "stage": "llm_validation",
      "failure_code": "nonsensical",
      "confidence": 0.15
    }
  }
}
```

### Validate-Only Mode

```elixir
POST /api/v1/analyze
{
  "input_content": "Test content",
  "validate_only": true
}

# Response: 200 OK (validation result only)
{
  "validation": {
    "valid": true,
    "stage": "complete",
    "confidence": 0.85
  }
}
```

## Performance Characteristics

- **Timeout**: 5 seconds per Claude API call
- **Max retries**: 1 retry on failure
- **Token limit**: 200 max tokens (small responses)
- **Temperature**: 0.1 (low for consistent classification)
- **Fallback speed**: < 1ms for heuristic classification

## Error Handling

1. **API Key Missing**: Falls back to heuristic classification
2. **API Timeout**: Retries once, then falls back to heuristics
3. **Rate Limiting**: Exponential backoff with retry
4. **Parse Errors**: Conservative default (mark as invalid)
5. **Network Failures**: Graceful fallback to heuristics

## Testing

### Unit Tests
```bash
mix test test/sparkline/analysis/llm_text_classifier_test.exs
```

### Integration Tests
```bash
mix test test/sparkline_web/controllers/api/v1/analysis_validity_gate_integration_test.exs
```

### Test Coverage

- ✅ Valid content classification
- ✅ Gibberish detection
- ✅ Keyboard mashing patterns
- ✅ Repetitive patterns
- ✅ Empty/short content
- ✅ Unicode and special characters
- ✅ Mixed valid/invalid content
- ✅ API failure handling
- ✅ Fallback heuristics
- ✅ Conservative thresholds

## Monitoring

### Telemetry Events

The system tracks detailed telemetry for monitoring:

```json
{
  "telemetry": {
    "validity_gate": {
      "llm_validation": {
        "valid": false,
        "confidence": 0.15,
        "failure_code": "nonsensical",
        "duration_ms": 245,
        "provider": "claude"
      }
    }
  }
}
```

### Key Metrics

- Classification accuracy
- API response times
- Fallback usage rate
- Failure code distribution
- Confidence score distribution

## Best Practices

1. **Conservative by Default**: When uncertain, mark content as invalid
2. **Fast Fail**: Check obvious cases (empty, too short) before API call
3. **Graceful Degradation**: Always have fallback for API failures
4. **Cost Optimization**: Use cheapest suitable model (claude-3-haiku)
5. **Clear Feedback**: Provide specific failure codes and reasons

## Future Enhancements

1. **Caching**: Cache classification results for repeated content
2. **Batch Processing**: Support bulk classification requests
3. **Multi-Language**: Extend support for non-English content
4. **Custom Models**: Fine-tuned models for specific domains
5. **Metrics Dashboard**: Real-time classification analytics

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
