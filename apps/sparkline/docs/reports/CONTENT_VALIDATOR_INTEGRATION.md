# ContentValidator Integration Guide

## Overview

The `Sparkline.Analysis.ContentValidator` module provides strict content validation to prevent nonsensical or garbage input from being processed by the analysis system. It should be used as the primary validation gate BEFORE any content analysis.

## Features

### Validation Checks
- **Gibberish Detection**: Catches random characters, lorem ipsum, programming placeholders
- **Keyboard Mashing**: Detects qwerty patterns, home row mashing, repeated keys
- **Language Coherence**: Validates natural language patterns, vowel/consonant distribution
- **Semantic Meaning**: Checks for real words, sentence structure, common vocabulary
- **Repetition Analysis**: Identifies excessive word/pattern repetition
- **Confidence Scoring**: Provides 0-1 confidence score (≥0.6 is valid)

### Key Improvements Over NonsenseDetector
- Stricter validation (catches "fdsfdsfdsfds", "blah blah blah", etc.)
- Confidence scoring for borderline cases
- Detailed failure reasons with suggestions
- Comprehensive gibberish pattern matching
- Language coherence validation

## Usage

### Basic Integration

```elixir
alias Sparkline.Analysis.ContentValidator

# In your controller or service
def analyze(content) do
  case ContentValidator.validate_content(content) do
    {:ok, %{content: validated_content, confidence: confidence}} ->
      # Content is valid, proceed with analysis
      perform_analysis(validated_content)

    {:error, %{reason: reason, confidence: confidence, details: details, suggestion: suggestion}} ->
      # Content is invalid, return error response
      {:error, :invalid_content, %{
        reason: reason,
        confidence: confidence,
        message: details,
        suggestion: suggestion
      }}
  end
end
```

### Controller Integration Example

Update `SparklineWeb.SparklineAnalyzeController`:

```elixir
defmodule SparklineWeb.SparklineAnalyzeController do
  alias Sparkline.Analysis.{ContentValidator, NonsenseDetector}

  # Replace or supplement the existing check_for_nonsense_input/1
  defp check_for_content_validity(%Input{input_type: :image}), do: :ok

  defp check_for_content_validity(%Input{content: content}) do
    # Use the new ContentValidator for stricter validation
    case ContentValidator.validate_content(content) do
      {:ok, _} ->
        :ok

      {:error, %{reason: reason, details: details, suggestion: suggestion}} ->
        {:error, {:invalid_content, reason, details, suggestion}}
    end
  end

  # Update the error response builder
  defp build_invalid_content_response(reason, details, suggestion, %Input{} = input, _params) do
    request_id = input.request_id

    %{
      meta: %{
        engine_version: "1.3.0",
        request_id: request_id,
        deterministic: true,
        warnings: [
          %{
            code: "invalid_content",
            message: details,
            details: %{
              reason: reason,
              suggestion: suggestion
            }
          }
        ]
      },
      interpretation: %{
        headline: "Invalid Content Detected",
        what_is_happening: details,
        why_this_limits: "Content lacks meaningful information for analysis",
        summary: suggestion
      },
      telemetry: %{
        request_id: request_id,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        validation_failed: true,
        failure_reason: reason
      }
    }
  end
end
```

### API Controller Integration

For `SparklineWeb.Api.V1.AnalysisController`:

```elixir
defp validate_analysis_input(params) do
  with {:ok, content} <- fetch_content(params),
       {:ok, validated} <- ContentValidator.validate_content(content) do
    {:ok, Map.put(params, :validated_content, validated)}
  else
    {:error, %{reason: reason} = error_data} ->
      {:error, :unprocessable_entity, format_validation_error(error_data)}
  end
end

defp format_validation_error(%{reason: reason, details: details, suggestion: suggestion}) do
  %{
    error: "invalid_content",
    reason: to_string(reason),
    message: details,
    suggestion: suggestion
  }
end
```

## Validation Examples

### What Gets Rejected (Invalid)
```elixir
# Gibberish
"blhbhlbkb"           # → {:error, :too_short}
"asdfasdfasdf"        # → {:error, :keyboard_mashing}
"fdsfdsfdsfdsfdsfds"  # → {:error, :gibberish}

# Repetitive
"test test test test" # → {:error, :gibberish}
"blah blah blah"      # → {:error, :gibberish}
"aaaaaaaaaa"          # → {:error, :repetitive_characters}

# Nonsensical
"qwertyuiop"          # → {:error, :keyboard_mashing}
"!!!??###"            # → {:error, :gibberish}
"a b c d e f"         # → {:error, :invalid_word_structure}

# Placeholders
"lorem ipsum dolor"   # → {:error, :gibberish}
"foo bar baz"         # → {:error, :gibberish}
```

### What Gets Accepted (Valid)
```elixir
# Meaningful content
"This is a valid sentence"              # → {:ok, confidence: 0.78}
"How does AI work?"                     # → {:ok, confidence: 0.97}
"Meeting at 3 PM tomorrow"              # → {:ok, confidence: 0.77}
"The API returns JSON with status 200"  # → {:ok, confidence: 0.82}

# Even short but meaningful
"Buy milk today"                        # → {:ok, confidence: 0.72}
"Check server logs"                     # → {:ok, confidence: 0.69}
```

## Confidence Thresholds

| Confidence | Meaning | Action |
|------------|---------|--------|
| ≥ 0.6 | Valid content | Process normally |
| 0.4 - 0.59 | Borderline | Rejected (too risky) |
| < 0.4 | Clearly invalid | Rejected with specific reason |

## Migration Strategy

### Phase 1: Parallel Validation (Recommended Start)
Run both validators, log differences, but use existing NonsenseDetector for decisions:

```elixir
defp check_for_nonsense_input(input) do
  # Existing check
  nonsense_result = NonsenseDetector.detect(input.content)

  # New check (for logging/monitoring)
  validator_result = ContentValidator.validate_content(input.content)

  # Log differences for analysis
  if nonsense_result != validator_result do
    Logger.info("Validation difference", %{
      content: String.slice(input.content, 0, 50),
      nonsense: nonsense_result,
      validator: validator_result
    })
  end

  # Use existing for now
  case nonsense_result do
    {:ok, :valid} -> :ok
    {:nonsense, reason} -> {:error, {:nonsense_input, reason}}
  end
end
```

### Phase 2: Shadow Mode
Use ContentValidator but fall back to NonsenseDetector if needed:

```elixir
defp check_for_content_validity(input) do
  case ContentValidator.validate_content(input.content) do
    {:ok, _} -> :ok
    {:error, %{confidence: conf} = error} when conf > 0.4 ->
      # Borderline case - double check with original
      case NonsenseDetector.detect(input.content) do
        {:ok, :valid} ->
          Logger.warn("ContentValidator rejected but NonsenseDetector accepted", error)
          :ok  # Be lenient for now
        {:nonsense, _} ->
          {:error, error}
      end
    {:error, error} ->
      {:error, error}
  end
end
```

### Phase 3: Full Migration
Replace NonsenseDetector with ContentValidator completely.

## Testing

Run the included test suite:
```bash
mix test test/sparkline/analysis/content_validator_test.exs
```

Test specific inputs:
```elixir
iex> Sparkline.Analysis.ContentValidator.validate_content("blhbhlbkb")
{:error, %{reason: :too_short, confidence: 0.1, ...}}

iex> Sparkline.Analysis.ContentValidator.validate_content("How does this work?")
{:ok, %{content: "How does this work?", confidence: 0.82, ...}}
```

## Performance

- Average validation time: < 1ms for typical inputs
- Memory usage: Minimal (no external dependencies)
- Suitable for real-time validation in web requests

## Configuration

Currently uses hardcoded thresholds optimized for English content. Future versions could support:
- Configurable confidence thresholds
- Language-specific validation rules
- Custom gibberish patterns
- Domain-specific vocabulary

## Support

For issues or questions about the ContentValidator:
1. Check the test suite for examples
2. Review the module documentation
3. Check validation_details in the response for debugging

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
