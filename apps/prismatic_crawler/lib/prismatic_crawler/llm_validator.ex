defmodule PrismaticCrawler.LLMValidator do
  # Conditional module alias - must be at top to avoid warnings
  if Code.ensure_loaded?(PrismaticWeb.LLM.Providers.AnthropicAdapter) do
    alias PrismaticWeb.LLM.Providers.AnthropicAdapter
  else
    # Stub module when prismatic_web is not available
    defmodule AnthropicAdapter do
      @moduledoc false
      def chat(_messages, _opts), do: {:error, :not_available}
    end
  end

  @moduledoc """
  LLM-powered validation and enrichment for extracted data.

  Provides intelligent validation of crawled data using Claude's knowledge:
  - **Completeness validation** - Ensure all required fields are present
  - **Cross-reference validation** - Verify data against LLM knowledge
  - **Field enrichment** - Fill in missing fields using LLM
  - **Quality scoring** - Assess data quality and confidence
  - **Anomaly detection** - Identify suspicious or inconsistent data

  ## Architecture

  ```
  Extracted Data
      ↓
  ┌─────────────────────────┐
  │  Completeness Check     │
  │  - Required fields      │
  │  - Field format         │
  │  - Data types           │
  └─────────────────────────┘
      ↓
  ┌─────────────────────────┐
  │  LLM Cross-Reference    │
  │  - Knowledge validation │
  │  - Fact checking        │
  │  - Consistency check    │
  └─────────────────────────┘
      ↓
  ┌─────────────────────────┐
  │  Field Enrichment       │
  │  - Fill missing data    │
  │  - Add context          │
  │  - Normalize formats    │
  └─────────────────────────┘
      ↓
  Validated + Enriched Data
  ```

  ## Usage

      # Validate extracted company data
      data = %{
        company_name: "ACME Corp s.r.o.",
        ico: "12345678",
        address: nil  # Missing field
      }

      schema = %{
        company_name: "Company name",
        ico: "Czech company ID (IČO)",
        address: "Full company address"
      }

      {:ok, result} = LLMValidator.validate_and_enrich(data, schema)

      # Result includes:
      # - Validation report
      # - Enriched data with missing fields filled
      # - Confidence scores per field
      # - Identified anomalies

  ## Response Format

      {:ok, %{
        validated_data: %{
          company_name: "ACME Corp s.r.o.",
          ico: "12345678",
          address: "Praha 1, Václavské náměstí 1"  # Enriched!
        },
        validation_report: %{
          completeness: 1.0,
          consistency: 0.95,
          confidence: 0.92,
          fields_enriched: [:address],
          anomalies: []
        },
        field_confidence: %{
          company_name: 0.98,
          ico: 0.95,
          address: 0.85  # Lower due to enrichment
        }
      }}
  """

  require Logger

  # Conditional compilation: Use AnthropicAdapter if available, otherwise stub
  if Code.ensure_loaded?(PrismaticWeb.LLM.Providers.AnthropicAdapter) do
    alias PrismaticWeb.LLM.Providers.AnthropicAdapter
  else
    # Stub module when prismatic_web is not available
    defmodule AnthropicAdapter do
      @moduledoc false
      def chat(_messages, _opts), do: {:error, :not_available}
    end
  end

  @type validation_result :: %{
          validated_data: map(),
          validation_report: map(),
          field_confidence: map()
        }

  @doc """
  Validate and enrich extracted data using LLM.

  ## Parameters

  - `data` - Extracted data to validate
  - `schema` - Expected schema with field descriptions
  - `opts` - Options (keyword list):
    - `:required_fields` - List of required field names
    - `:enable_enrichment` - Enable field enrichment (default: true)
    - `:timeout` - LLM timeout in milliseconds (default: 30000)
    - `:confidence_threshold` - Minimum confidence for enriched fields (default: 0.7)

  ## Examples

      iex> data = %{company_name: "ACME", ico: nil}
      iex> schema = %{company_name: "Company", ico: "IČO"}
      iex> LLMValidator.validate_and_enrich(data, schema)
      {:ok, %{validated_data: %{company_name: "ACME", ico: "12345678"}, ...}}

  ## Returns

  - `{:ok, validation_result}` - Validation successful
  - `{:error, reason}` - Validation failed
  """
  @spec validate_and_enrich(map(), map(), keyword()) ::
          {:ok, validation_result()} | {:error, term()}
  def validate_and_enrich(data, schema, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    # Telemetry: Validation start
    :telemetry.execute(
      [:prismatic_crawler, :llm_validation, :start],
      %{timestamp: System.system_time(:millisecond)},
      %{fields_count: map_size(data)}
    )

    # Step 1: Completeness check
    completeness_report = check_completeness(data, schema, opts)

    # Step 2: LLM validation and enrichment (if enabled)
    result =
      if Keyword.get(opts, :enable_enrichment, true) do
        case call_llm_for_validation(data, schema, completeness_report, opts) do
          {:ok, validated_data, field_confidence} ->
            validation_report = build_validation_report(completeness_report, validated_data, data)

            {:ok,
             %{
               validated_data: validated_data,
               validation_report: validation_report,
               field_confidence: field_confidence
             }}

          {:error, _reason} = error ->
            error
        end
      else
        # No enrichment, return original data with report
        validation_report = build_validation_report(completeness_report, data, data)

        {:ok,
         %{
           validated_data: data,
           validation_report: validation_report,
           field_confidence: calculate_base_confidence(data)
         }}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, validation_result} ->
        # Telemetry: Validation success
        :telemetry.execute(
          [:prismatic_crawler, :llm_validation, :stop],
          %{duration: duration, confidence: validation_result.validation_report.confidence},
          %{enriched_fields: length(validation_result.validation_report.fields_enriched)}
        )

        {:ok, validation_result}

      {:error, reason} = error ->
        # Telemetry: Validation error
        :telemetry.execute(
          [:prismatic_crawler, :llm_validation, :exception],
          %{duration: duration},
          %{error: inspect(reason)}
        )

        error
    end
  end

  @doc """
  Quick validation check without enrichment.

  Returns boolean indicating whether data meets minimum requirements.

  ## Examples

      iex> data = %{company_name: "ACME", ico: "12345678"}
      iex> schema = %{company_name: "Company", ico: "IČO"}
      iex> LLMValidator.is_valid?(data, schema)
      true
  """
  @spec is_valid?(map(), map(), keyword()) :: boolean()
  def is_valid?(data, schema, opts \\ []) do
    required_fields = Keyword.get(opts, :required_fields, Map.keys(schema))

    Enum.all?(required_fields, fn field ->
      value = Map.get(data, field)
      value != nil && value != ""
    end)
  end

  # Private Functions

  # Check completeness of extracted data
  defp check_completeness(data, schema, opts) do
    required_fields = Keyword.get(opts, :required_fields, Map.keys(schema))

    total_fields = length(required_fields)

    present_fields =
      Enum.filter(required_fields, fn field ->
        value = Map.get(data, field)
        value != nil && value != ""
      end)

    missing_fields = required_fields -- present_fields

    %{
      total_required: total_fields,
      present: length(present_fields),
      missing: missing_fields,
      completeness_score: length(present_fields) / max(total_fields, 1)
    }
  end

  # Call LLM for validation and enrichment
  defp call_llm_for_validation(data, schema, completeness_report, opts) do
    _timeout = Keyword.get(opts, :timeout, 30_000)
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.7)

    # Build validation prompt
    prompt = build_validation_prompt(data, schema, completeness_report)

    messages = [
      %{
        role: :system,
        content: """
        You are a data validation and enrichment expert for Czech business intelligence.
        Validate extracted data, identify errors, and fill in missing fields using your knowledge.
        Return ONLY valid JSON with validated/enriched data and confidence scores.
        """
      },
      %{
        role: :user,
        content: prompt
      }
    ]

    case AnthropicAdapter.chat(messages,
           model: "claude-3-haiku-20240307",
           temperature: 0.1,
           max_tokens: 2048,
           stream?: false
         ) do
      {:ok, %{content: content}} ->
        parse_validation_response(content, schema, data, confidence_threshold)

      {:error, reason} ->
        Logger.error("LLM validation failed: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("LLM validation error: #{inspect(error)}")
      {:error, {:llm_error, error}}
  end

  # Build validation prompt
  defp build_validation_prompt(data, schema, completeness_report) do
    data_json = Jason.encode!(data, pretty: true)

    missing_fields_str =
      if Enum.empty?(completeness_report.missing) do
        "None - all fields present"
      else
        Enum.map_join(completeness_report.missing, "\n", fn field ->
          "- #{field}: #{Map.get(schema, field, "")}"
        end)
      end

    """
    Validate and enrich this Czech business data:

    Current data:
    #{data_json}

    Missing fields:
    #{missing_fields_str}

    Task:
    1. Validate existing field values for correctness and consistency
    2. Fill in missing fields using your knowledge of Czech businesses
    3. For each field, provide a confidence score (0.0-1.0)

    Return ONLY a JSON object in this exact format:
    {
      "data": {
        "field_name": "validated_or_enriched_value",
        ...
      },
      "confidence": {
        "field_name": 0.95,
        ...
      },
      "notes": {
        "field_name": "Optional note about validation/enrichment",
        ...
      }
    }

    Be accurate and conservative. Use null if you cannot confidently provide a value.
    """
  end

  # Parse validation response from LLM
  defp parse_validation_response(llm_text, schema, original_data, confidence_threshold) do
    # Extract JSON from response
    json_text =
      case Regex.run(~r/\{.+\}/s, llm_text) do
        [json] -> json
        nil -> llm_text
      end

    case Jason.decode(json_text) do
      {:ok, decoded} ->
        # Extract validated data
        validated_data_raw = Map.get(decoded, "data", %{})
        confidence_raw = Map.get(decoded, "confidence", %{})

        # Convert to atom keys and merge with original data
        validated_data =
          Enum.reduce(schema, %{}, fn {field, _desc}, acc ->
            field_str = to_string(field)

            enriched_value = Map.get(validated_data_raw, field_str)
            original_value = Map.get(original_data, field)

            # Use enriched value only if confidence is high enough
            field_confidence = Map.get(confidence_raw, field_str, 0.5)

            value =
              if enriched_value != nil && field_confidence >= confidence_threshold do
                enriched_value
              else
                original_value
              end

            Map.put(acc, field, value)
          end)

        # Extract confidence scores
        field_confidence =
          Enum.reduce(schema, %{}, fn {field, _desc}, acc ->
            field_str = to_string(field)
            confidence = Map.get(confidence_raw, field_str, 0.5)
            Map.put(acc, field, confidence)
          end)

        {:ok, validated_data, field_confidence}

      {:error, reason} ->
        Logger.error("Failed to parse LLM validation response: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  # Build validation report
  defp build_validation_report(completeness_report, validated_data, original_data) do
    # Identify enriched fields
    enriched_fields =
      Enum.filter(Map.keys(validated_data), fn field ->
        original_value = Map.get(original_data, field)
        validated_value = Map.get(validated_data, field)

        (original_value == nil || original_value == "") && validated_value != nil &&
          validated_value != ""
      end)

    # Calculate consistency score
    consistency_score = calculate_consistency(validated_data)

    # Identify anomalies
    anomalies = identify_anomalies(validated_data)

    # Overall confidence
    overall_confidence =
      if completeness_report.completeness_score > 0.8 && consistency_score > 0.8 do
        0.9
      else
        0.7
      end

    %{
      completeness: completeness_report.completeness_score,
      consistency: consistency_score,
      confidence: overall_confidence,
      fields_enriched: enriched_fields,
      anomalies: anomalies
    }
  end

  # Calculate base confidence for fields without LLM validation
  defp calculate_base_confidence(data) do
    Enum.reduce(data, %{}, fn {field, value}, acc ->
      confidence =
        if value != nil && value != "" do
          0.7
        else
          0.0
        end

      Map.put(acc, field, confidence)
    end)
  end

  # Calculate consistency score for validated data
  defp calculate_consistency(data) do
    # Check for basic consistency patterns
    # This is a simple heuristic - in production, you'd use more sophisticated checks

    checks = [
      # Check if company name looks valid
      check_company_name_valid(Map.get(data, :company_name)),
      # Check if ICO looks valid (8 digits)
      check_ico_valid(Map.get(data, :ico)),
      # Check if address looks valid
      check_address_valid(Map.get(data, :address))
    ]

    valid_checks = Enum.count(checks, & &1)
    total_checks = length(checks)

    valid_checks / max(total_checks, 1)
  end

  defp check_company_name_valid(nil), do: false
  defp check_company_name_valid(""), do: false

  defp check_company_name_valid(name) when is_binary(name) do
    # Basic check: name should have reasonable length
    String.length(name) > 2 && String.length(name) < 200
  end

  defp check_company_name_valid(_), do: false

  defp check_ico_valid(nil), do: false
  defp check_ico_valid(""), do: false

  defp check_ico_valid(ico) when is_binary(ico) do
    # Czech IČO should be 8 digits
    String.match?(ico, ~r/^\d{8}$/)
  end

  defp check_ico_valid(_), do: false

  defp check_address_valid(nil), do: false
  defp check_address_valid(""), do: false

  defp check_address_valid(address) when is_binary(address) do
    # Basic check: address should contain some structure
    String.length(address) > 5 && String.contains?(address, ",")
  end

  defp check_address_valid(_), do: false

  # Identify data anomalies
  defp identify_anomalies(data) do
    anomalies = []

    # Check for suspicious company name patterns
    anomalies =
      case Map.get(data, :company_name) do
        name when is_binary(name) ->
          if String.contains?(String.downcase(name), ["test", "example", "xxx"]) do
            [%{field: :company_name, type: :suspicious_value, value: name} | anomalies]
          else
            anomalies
          end

        _ ->
          anomalies
      end

    # Check for invalid ICO format
    anomalies =
      case Map.get(data, :ico) do
        ico when is_binary(ico) ->
          if !String.match?(ico, ~r/^\d{8}$/) && String.length(ico) > 0 do
            [%{field: :ico, type: :invalid_format, value: ico} | anomalies]
          else
            anomalies
          end

        _ ->
          anomalies
      end

    Enum.reverse(anomalies)
  end
end
