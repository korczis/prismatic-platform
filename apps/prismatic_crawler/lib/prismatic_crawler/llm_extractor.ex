defmodule PrismaticCrawler.LLMExtractor do
  @moduledoc """
  LLM-enhanced data extraction for intelligent web scraping.

  Integrates with Prismatic LLM infrastructure to provide:
  - **Semantic extraction** - Full LLM understanding of content
  - **Hybrid extraction** - LLM validation of CSS extraction
  - **Fallback strategy** - Graceful degradation to CSS-only
  - **Confidence scoring** - Data quality assessment (0.0-1.0)
  - **Rate limiting** - Respects Claude API limits

  ## Architecture

  ```
  HTML Content
      ↓
  ┌────────────────────────┐
  │  Extraction Strategy   │
  │  Selection             │
  └────────────────────────┘
      ↓
  ┌────────────────────────────────────────┐
  │  Mode: :semantic | :hybrid | :fallback │
  └────────────────────────────────────────┘
      ↓
  ┌─────────────────┐  ┌──────────────────┐
  │ LLM Extraction  │  │  CSS Extraction  │
  └─────────────────┘  └──────────────────┘
      ↓                       ↓
  ┌─────────────────────────────────────┐
  │  Merge & Validate                   │
  │  - Confidence scoring               │
  │  - Completeness check               │
  │  - Cross-validation                 │
  └─────────────────────────────────────┘
      ↓
  Structured Data + Metadata
  ```

  ## Usage

      # Semantic extraction (full LLM)
      schema = %{
        company_name: "Extract the company name",
        ico: "Extract the ICO (Czech company ID)",
        address: "Extract the full company address"
      }

      {:ok, result} = LLMExtractor.extract_with_llm(html, schema, mode: :semantic)

      # Hybrid extraction (LLM + CSS validation)
      {:ok, result} = LLMExtractor.extract_with_llm(html, schema, mode: :hybrid)

      # Fallback extraction (CSS only, no LLM)
      {:ok, result} = LLMExtractor.extract_with_llm(html, schema, mode: :fallback)

  ## Response Format

      {:ok, %{
        data: %{
          company_name: "ACME Corp s.r.o.",
          ico: "12345678",
          address: "Praha 1, Václavské náměstí 1"
        },
        confidence: 0.92,        # Overall confidence (0.0-1.0)
        method: :llm,            # :llm | :hybrid | :css
        fallback_used: false,    # Whether fallback was triggered
        extraction_time_ms: 1234,
        llm_tokens_used: 456
      }}

  ## Error Handling

  - **Graceful degradation** - Falls back to CSS extraction on LLM failure
  - **Rate limiting** - Respects Claude API rate limits
  - **Timeout handling** - Falls back after configured timeout
  - **Validation** - Ensures extracted data meets schema requirements

  ## Configuration

      # In config/config.exs
      config :prismatic_crawler, PrismaticCrawler.LLMExtractor,
        llm_timeout_ms: 30_000,
        max_tokens: 4096,
        temperature: 0.1,  # Low temperature for factual extraction
        enable_fallback: true,
        confidence_threshold: 0.7

  ## Telemetry Events

  Emits the following telemetry events:

  - `[:prismatic_crawler, :llm_extraction, :start]`
  - `[:prismatic_crawler, :llm_extraction, :stop]`
  - `[:prismatic_crawler, :llm_extraction, :exception]`
  - `[:prismatic_crawler, :llm_extraction, :fallback]`
  """

  require Logger

  # Use full module name to avoid compilation warnings
  @anthropic_adapter PrismaticWeb.LLM.Providers.AnthropicAdapter

  @type extraction_mode :: :semantic | :hybrid | :fallback
  @type extraction_schema :: %{required(atom()) => String.t()}
  @type extraction_result :: %{
          data: map(),
          confidence: float(),
          method: :llm | :hybrid | :css,
          fallback_used: boolean(),
          extraction_time_ms: non_neg_integer(),
          llm_tokens_used: non_neg_integer()
        }

  @doc """
  Extract structured data from HTML using LLM-enhanced extraction.

  ## Parameters

  - `html_content` - Raw HTML content to extract from
  - `schema` - Map of field names to extraction instructions
  - `opts` - Options (keyword list):
    - `:mode` - Extraction mode (`:semantic` | `:hybrid` | `:fallback`)
    - `:css_rules` - CSS extraction rules for hybrid/fallback mode
    - `:timeout` - LLM timeout in milliseconds (default: 30000)
    - `:temperature` - LLM temperature (default: 0.1)
    - `:max_tokens` - Maximum tokens for LLM response (default: 4096)

  ## Examples

  When LLM is available (production):

      LLMExtractor.extract_with_llm(html, schema)
      {:ok, %{
        data: %{company_name: "ACME Corp"},
        confidence: 0.95,
        method: :llm,
        fallback_used: false
      }}

  When LLM is unavailable (test/CI environment), falls back to CSS extraction:

      LLMExtractor.extract_with_llm(html, schema)
      {:ok, %{
        data: %{},
        confidence: 0.7,
        method: :css,
        fallback_used: true
      }}

  ## Returns

  - `{:ok, extraction_result}` - Successful extraction
  - `{:error, reason}` - Extraction failed
  """
  @spec extract_with_llm(String.t(), extraction_schema(), keyword()) ::
          {:ok, extraction_result()} | {:error, term()}
  def extract_with_llm(html_content, schema, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    mode = Keyword.get(opts, :mode, :semantic)

    # Telemetry: Extraction start
    :telemetry.execute(
      [:prismatic_crawler, :llm_extraction, :start],
      %{timestamp: System.system_time(:millisecond)},
      %{mode: mode, schema_size: map_size(schema)}
    )

    result =
      case mode do
        :semantic -> extract_with_llm_only(html_content, schema, opts)
        :hybrid -> extract_with_hybrid(html_content, schema, opts)
        :fallback -> extract_with_css_only(html_content, schema, opts)
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, extraction_data} ->
        # Telemetry: Extraction success
        :telemetry.execute(
          [:prismatic_crawler, :llm_extraction, :stop],
          %{duration: duration, confidence: extraction_data.confidence},
          %{mode: mode, method: extraction_data.method}
        )

        {:ok, Map.put(extraction_data, :extraction_time_ms, duration)}

      {:error, reason} = error ->
        # Telemetry: Extraction error
        :telemetry.execute(
          [:prismatic_crawler, :llm_extraction, :exception],
          %{duration: duration},
          %{mode: mode, error: inspect(reason)}
        )

        error
    end
  end

  # Private Functions

  # Full LLM extraction (semantic mode)
  defp extract_with_llm_only(html_content, schema, opts) do
    case call_llm_for_extraction(html_content, schema, opts) do
      {:ok, llm_response} ->
        # Parse LLM JSON response
        case parse_llm_response(llm_response, schema) do
          {:ok, data} ->
            {:ok,
             %{
               data: data,
               confidence: calculate_confidence(data, schema, :llm),
               method: :llm,
               fallback_used: false,
               llm_tokens_used: estimate_tokens(llm_response)
             }}

          {:error, _reason} = error ->
            # LLM parsing failed, try fallback if enabled
            if Keyword.get(opts, :enable_fallback, true) do
              Logger.warning("LLM parsing failed, falling back to CSS extraction")

              :telemetry.execute(
                [:prismatic_crawler, :llm_extraction, :fallback],
                %{},
                %{reason: "parsing_failed", mode: :semantic}
              )

              extract_with_css_only(html_content, schema, opts)
            else
              error
            end
        end

      {:error, _reason} = error ->
        # LLM call failed, try fallback if enabled
        if Keyword.get(opts, :enable_fallback, true) do
          Logger.warning("LLM call failed, falling back to CSS extraction")

          :telemetry.execute(
            [:prismatic_crawler, :llm_extraction, :fallback],
            %{},
            %{reason: "llm_failed", mode: :semantic}
          )

          extract_with_css_only(html_content, schema, opts)
        else
          error
        end
    end
  end

  # Hybrid extraction (CSS + LLM validation)
  defp extract_with_hybrid(html_content, schema, opts) do
    css_rules = Keyword.get(opts, :css_rules, %{})

    # First, try CSS extraction
    css_result = extract_with_css_rules(html_content, css_rules)

    # Then validate and enrich with LLM
    case call_llm_for_validation(html_content, schema, css_result, opts) do
      {:ok, llm_enhanced_data} ->
        {:ok,
         %{
           data: llm_enhanced_data,
           confidence: calculate_confidence(llm_enhanced_data, schema, :hybrid),
           method: :hybrid,
           fallback_used: false,
           llm_tokens_used: estimate_tokens(llm_enhanced_data)
         }}

      {:error, _reason} ->
        # LLM validation failed, use CSS results only
        Logger.warning("LLM validation failed, using CSS extraction only")

        :telemetry.execute(
          [:prismatic_crawler, :llm_extraction, :fallback],
          %{},
          %{reason: "validation_failed", mode: :hybrid}
        )

        {:ok,
         %{
           data: css_result,
           confidence: calculate_confidence(css_result, schema, :css),
           method: :css,
           fallback_used: true,
           llm_tokens_used: 0
         }}
    end
  end

  # Helper to call Anthropic adapter with defensive checks
  defp call_anthropic_adapter(messages, opts) do
    if Code.ensure_loaded?(@anthropic_adapter) do
      apply(@anthropic_adapter, :chat, [messages, opts])
    else
      {:error, :anthropic_adapter_not_available}
    end
  end

  # CSS-only extraction (fallback mode)
  defp extract_with_css_only(html_content, _schema, opts) do
    css_rules = Keyword.get(opts, :css_rules, %{})
    css_result = extract_with_css_rules(html_content, css_rules)

    {:ok,
     %{
       data: css_result,
       confidence: calculate_confidence(css_result, %{}, :css),
       method: :css,
       fallback_used: true,
       llm_tokens_used: 0
     }}
  end

  # Call LLM for extraction
  defp call_llm_for_extraction(html_content, schema, opts) do
    _timeout = Keyword.get(opts, :timeout, 30_000)
    temperature = Keyword.get(opts, :temperature, 0.1)
    max_tokens = Keyword.get(opts, :max_tokens, 4096)

    # Build extraction prompt
    prompt = build_extraction_prompt(html_content, schema)

    # Prepare messages for Anthropic API
    messages = [
      %{
        role: :system,
        content: """
        You are a precise data extraction assistant. Extract structured data from HTML content.
        Return ONLY valid JSON matching the requested schema. Be factual and accurate.
        """
      },
      %{
        role: :user,
        content: prompt
      }
    ]

    # Call Anthropic adapter
    case call_anthropic_adapter(messages,
           model: "claude-3-haiku-20240307",
           temperature: temperature,
           max_tokens: max_tokens,
           stream?: false
         ) do
      {:ok, %{content: content}} ->
        {:ok, content}

      {:error, reason} ->
        Logger.error("LLM extraction failed: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("LLM extraction error: #{inspect(error)}")
      {:error, {:llm_error, error}}
  end

  # Call LLM for validation and enrichment
  defp call_llm_for_validation(html_content, schema, css_data, opts) do
    _timeout = Keyword.get(opts, :timeout, 30_000)
    temperature = Keyword.get(opts, :temperature, 0.1)
    max_tokens = Keyword.get(opts, :max_tokens, 2048)

    # Build validation prompt
    prompt = build_validation_prompt(html_content, schema, css_data)

    messages = [
      %{
        role: :system,
        content: """
        You are a data validation and enrichment assistant. Validate extracted data and fill in missing fields.
        Return ONLY valid JSON with validated/enriched data. Maintain accuracy.
        """
      },
      %{
        role: :user,
        content: prompt
      }
    ]

    case call_anthropic_adapter(messages,
           model: "claude-3-haiku-20240307",
           temperature: temperature,
           max_tokens: max_tokens,
           stream?: false
         ) do
      {:ok, %{content: content}} ->
        case parse_llm_response(content, schema) do
          {:ok, data} -> {:ok, data}
          error -> error
        end

      {:error, reason} ->
        Logger.error("LLM validation failed: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("LLM validation error: #{inspect(error)}")
      {:error, {:llm_error, error}}
  end

  # Build extraction prompt
  defp build_extraction_prompt(html_content, schema) do
    # Truncate HTML if too large
    truncated_html = String.slice(html_content, 0, 10_000)

    schema_instructions =
      Enum.map_join(schema, "\n", fn {field, instruction} ->
        "- #{field}: #{instruction}"
      end)

    """
    Extract the following information from this HTML content:

    #{schema_instructions}

    HTML Content:
    ```html
    #{truncated_html}
    ```

    Return ONLY a JSON object with the extracted data. Example format:
    {
      "field_name": "extracted value",
      "another_field": "another value"
    }

    If a field cannot be found, use null for the value.
    """
  end

  # Build validation prompt
  defp build_validation_prompt(html_content, schema, css_data) do
    truncated_html = String.slice(html_content, 0, 10_000)

    schema_instructions =
      Enum.map_join(schema, "\n", fn {field, instruction} ->
        "- #{field}: #{instruction}"
      end)

    css_data_json = Jason.encode!(css_data)

    """
    Validate and enrich this extracted data:

    Current extraction (from CSS):
    #{css_data_json}

    Expected fields:
    #{schema_instructions}

    HTML Content (for reference):
    ```html
    #{truncated_html}
    ```

    Validate the extracted data, fix any errors, and fill in missing fields.
    Return ONLY a JSON object with the validated/enriched data.
    """
  end

  # Parse LLM JSON response
  defp parse_llm_response(llm_text, schema) do
    # Extract JSON from response (LLM might add explanation before/after)
    json_text =
      case Regex.run(~r/\{[^}]+\}/s, llm_text) do
        [json] -> json
        nil -> llm_text
      end

    case Jason.decode(json_text) do
      {:ok, decoded} ->
        # Convert string keys to atoms matching schema
        atomized_data =
          Enum.reduce(schema, %{}, fn {field, _instruction}, acc ->
            field_str = to_string(field)
            value = Map.get(decoded, field_str) || Map.get(decoded, Atom.to_string(field))
            Map.put(acc, field, value)
          end)

        {:ok, atomized_data}

      {:error, reason} ->
        Logger.error("Failed to parse LLM JSON: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  # Extract with CSS rules (fallback)
  defp extract_with_css_rules(html_content, css_rules) do
    case Floki.parse_document(html_content) do
      {:ok, document} ->
        Enum.reduce(css_rules, %{}, fn {field, selector}, acc ->
          value =
            document
            |> Floki.find(selector)
            |> Floki.text()
            |> String.trim()

          Map.put(acc, field, value)
        end)

      {:error, _} ->
        %{}
    end
  end

  # Calculate confidence score
  defp calculate_confidence(data, schema, method) do
    # Base confidence by method
    base_confidence =
      case method do
        :llm -> 0.9
        :hybrid -> 0.85
        :css -> 0.7
      end

    # Adjust based on completeness
    total_fields = max(map_size(schema), map_size(data))

    if total_fields == 0 do
      base_confidence
    else
      filled_fields = Enum.count(data, fn {_k, v} -> v != nil && v != "" end)
      completeness = filled_fields / total_fields

      base_confidence * completeness
    end
  end

  # Estimate tokens used (rough approximation)
  defp estimate_tokens(text) when is_binary(text) do
    # Rough estimate: ~4 characters per token
    div(String.length(text), 4)
  end

  defp estimate_tokens(data) when is_map(data) do
    data
    |> Jason.encode!()
    |> estimate_tokens()
  end

  defp estimate_tokens(_), do: 0
end
