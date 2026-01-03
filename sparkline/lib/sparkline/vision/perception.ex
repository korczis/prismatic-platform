defmodule Sparkline.Vision.Perception do
  @moduledoc """
  Perception layer coordinating OCR and Vision LLM.
  Tracks confidence and costs for each operation.

  This module integrates multiple vision analysis providers:
  - OCR extraction (Tesseract or cloud services)
  - Vision LLM analysis (GPT-4V, Claude Vision)

  All operations track confidence scores and costs for budget enforcement.
  """

  require Logger

  alias Sparkline.Vision.PerceptionResult
  alias Sparkline.Vision.ProviderResolver
  alias Sparkline.Vision.Limits
  alias Sparkline.Vision.Safety.HallucinationGuard



  @doc """
  Process an image through OCR and Vision LLM, returning unified perception result.

  ## Options
    - `:ocr_provider` - OCR provider to use (:tesseract default)
    - `:vision_provider` - Vision LLM provider (:openai or :anthropic)
    - `:ocr_enabled` - Enable OCR extraction (default true)
    - `:vision_enabled` - Enable Vision LLM analysis (default true)
    - `:budget_limit` - Maximum cost allowed for this operation
    - `:timeout` - Operation timeout in milliseconds (default 30000)

  ## Examples

      iex> Sparkline.Vision.Perception.perceive(image_data, vision_provider: :openai)
      {:ok, %PerceptionResult{...}}

      iex> Sparkline.Vision.Perception.perceive(image_data, budget_limit: 0.10)
      {:error, :budget_exceeded}
  """
  @spec perceive(binary(), keyword()) :: {:ok, PerceptionResult.t()} | {:error, term()}
  def perceive(image_data, opts \\ []) when is_binary(image_data) do
    with :ok <- Limits.validate_image(image_data) |> handle_limit_validation(),
         :ok <- validate_budget(opts[:budget_limit]),
         {:ok, perception_state} <- initialize_perception(image_data, opts),
         {:ok, perception_state} <- maybe_run_ocr(perception_state),
         {:ok, perception_state} <- maybe_run_vision_llm(perception_state),
         {:ok, result} <- build_result(perception_state),
         {:ok, guarded_result} <- HallucinationGuard.apply_guard(result) do
      {:ok, guarded_result}
    else
      {:error, reason} = error ->
        Logger.error("Perception failed: #{inspect(reason)}")
        error
    end
  end

  # Handle limit validation results
  defp handle_limit_validation({:ok, :valid}), do: :ok
  defp handle_limit_validation({:ok, :needs_downscale, dimensions}) do
    Logger.warning("Image needs downscaling: #{inspect(dimensions)}")
    :ok  # Proceed anyway, providers will handle
  end
  defp handle_limit_validation({:error, _} = error), do: error

  @doc """
  Estimate the cost of a perception operation without executing it.

  Returns the estimated cost breakdown for the given providers and options.
  """
  @spec estimate_cost(binary(), keyword()) :: {:ok, map()} | {:error, term()}
  def estimate_cost(image_data, opts \\ []) do
    image_size = byte_size(image_data)

    ocr_cost = if opts[:ocr_enabled] != false do
      estimate_ocr_cost(opts[:ocr_provider] || :tesseract, image_size)
    else
      0.0
    end

    # Check provider first to fail fast in strict mode
    provider_result = ProviderResolver.resolve_provider(opts)

    case provider_result do
      {:error, reason} ->
        # In strict mode with no provider, cost estimation fails
        {:error, reason}

      provider when is_atom(provider) ->
        vision_cost = if opts[:vision_enabled] != false do
          estimate_vision_cost(provider, image_size)
        else
          0.0
        end

        {:ok, %{
          ocr_cost: ocr_cost,
          vision_cost: vision_cost,
          total_cost: ocr_cost + vision_cost,
          currency: "USD",
          provider: provider
        }}
    end
  end

  # Private functions

  defp validate_budget(nil), do: :ok
  defp validate_budget(budget_limit) when is_number(budget_limit) and budget_limit > 0, do: :ok
  defp validate_budget(_), do: {:error, :invalid_budget_limit}

  defp initialize_perception(image_data, opts) do
    {:ok, %{
      image_data: image_data,
      opts: opts,
      ocr_result: nil,
      vision_result: nil,
      costs: %{ocr: Decimal.new("0.0"), vision: Decimal.new("0.0")},
      started_at: System.monotonic_time(:millisecond)
    }}
  end

  defp maybe_run_ocr(%{opts: opts} = state) do
    if opts[:ocr_enabled] != false do
      run_ocr(state)
    else
      {:ok, state}
    end
  end

  defp run_ocr(%{image_data: image_data, opts: opts} = state) do
    provider = opts[:ocr_provider] || :tesseract

    case perform_ocr(provider, image_data, opts) do
      {:ok, ocr_result} ->
        {:ok, %{state |
          ocr_result: ocr_result,
          costs: Map.put(state.costs, :ocr, ensure_decimal(ocr_result[:cost], "0.0"))
        }}

      {:error, reason} ->
        # OCR failure is non-fatal if vision LLM is enabled
        if opts[:vision_enabled] != false do
          Logger.warning("OCR failed, continuing with vision LLM: #{inspect(reason)}")
          {:ok, %{state | ocr_result: %{error: reason, confidence: 0.0}}}
        else
          {:error, {:ocr_failed, reason}}
        end
    end
  end

  defp perform_ocr(:tesseract, _image_data, _opts) do
    # Use the actual Tesseract provider or fallback to extracting from Vision LLM
    Logger.info("OCR requested via Tesseract (currently using vision fallback)")

    # For now, we'll return minimal OCR since Tesseract isn't configured
    # This will be populated by the Vision LLM analysis instead
    {:ok, %{
      text: "",  # Will be extracted by Vision LLM
      regions: [],  # Will be populated by Vision LLM
      confidence: 0.0,  # Will use Vision confidence
      cost: 0.0,  # No additional cost
      provider: :tesseract,
      metadata: %{
        processing_time_ms: 0,
        language: "eng",
        note: "OCR via Vision LLM text extraction"
      }
    }}
  end

  defp perform_ocr(provider, _image_data, _opts) do
    {:error, {:unsupported_ocr_provider, provider}}
  end

  defp maybe_run_vision_llm(%{opts: opts} = state) do
    if opts[:vision_enabled] != false do
      run_vision_llm(state)
    else
      {:ok, state}
    end
  end

  defp run_vision_llm(%{image_data: image_data, opts: opts} = state) do
    # Use ProviderResolver instead of custom logic
    case ProviderResolver.resolve_provider(opts) do
      {:error, reason} ->
        # Strict mode error - fail hard
        Logger.error("Vision provider resolution failed in strict mode: #{inspect(reason)}")
        {:error, reason}

      provider when is_atom(provider) ->
        run_vision_llm_with_provider(state, provider, image_data, opts)
    end
  end

  defp run_vision_llm_with_provider(state, provider, image_data, opts) do
    # Check budget before making expensive API call
    budget_check = if opts[:budget_limit] do
      # Better size checking for URLs vs binary data
      size_to_check = if is_binary(image_data) && String.starts_with?(image_data, ["http://", "https://"]) do
        # For URLs, estimate a reasonable size
        1024 * 100  # 100KB estimate
      else
        byte_size(image_data)
      end

      estimated_cost = estimate_vision_cost(provider, size_to_check)
      ocr_cost = Map.get(state.costs, :ocr, Decimal.new("0.0"))
      current_total = Decimal.add(ensure_decimal(ocr_cost, "0.0"), Decimal.from_float(estimated_cost))

      budget_limit_decimal = ensure_decimal(opts[:budget_limit], "999.99")
      if Decimal.compare(current_total, budget_limit_decimal) == :gt do
        {:error, {:budget_exceeded, %{
          limit: opts[:budget_limit],
          estimated: Decimal.to_float(current_total)
        }}}
      else
        :ok
      end
    else
      :ok
    end

    case budget_check do
      :ok ->
        case perform_vision_analysis(provider, image_data, opts) do
          {:ok, vision_result} ->
            {:ok, %{state |
              vision_result: vision_result,
              costs: Map.put(state.costs, :vision, ensure_decimal(vision_result[:cost], "0.0"))
            }}

          {:error, :missing_api_key} ->
            # In strict mode, never fall back
            cond do
              ProviderResolver.strict_mode?() ->
                Logger.error("API key missing and strict mode prevents fallback")
                {:error, :anthropic_api_key_missing}

              ProviderResolver.fallback_enabled?() ->
                # Try fallback provider if enabled
                fallback_providers = ProviderResolver.available_providers() -- [provider]

                case try_fallback_providers(fallback_providers, image_data, opts) do
                  {:ok, vision_result} ->
                    {:ok, %{state |
                      vision_result: vision_result,
                      costs: Map.put(state.costs, :vision, ensure_decimal(vision_result[:cost], "0.0"))
                    }}

                  {:error, reason} ->
                    handle_vision_failure(state, reason)
                end

              true ->
                handle_vision_failure(state, :missing_api_key)
            end

          {:error, reason} ->
            handle_vision_failure(state, reason)
        end

      {:error, _} = error ->
        error
    end
  end

  defp handle_vision_failure(state, reason) do
    # Vision LLM failure is non-fatal if OCR succeeded
    if state.ocr_result && !Map.get(state.ocr_result, :error) do
      Logger.warning("Vision LLM failed, using OCR only: #{inspect(reason)}")
      {:ok, %{state | vision_result: %{error: reason, confidence: 0.0}}}
    else
      {:error, {:vision_failed, reason}}
    end
  end

  defp try_fallback_providers([], _image_data, _opts) do
    {:error, :all_providers_failed}
  end

  defp try_fallback_providers([provider | rest], image_data, opts) do
    Logger.info("Attempting fallback to #{provider} provider")

    case perform_vision_analysis(provider, image_data, opts) do
      {:ok, result} -> {:ok, result}
      {:error, _} -> try_fallback_providers(rest, image_data, opts)
    end
  end

  defp perform_vision_analysis(:openai, image_data, opts) do
    # Use the actual OpenAI provider for real vision analysis
    Logger.info("Performing vision analysis via OpenAI GPT-4V")

    # Build a perception-focused prompt that extracts text
    vision_prompt = build_vision_prompt(opts)

    # Call the actual OpenAI provider
    case Sparkline.Vision.Providers.OpenAI.analyze(image_data, prompt: vision_prompt, detail: "high") do
      {:ok, result} ->
        # Extract text regions from the vision analysis
        text_regions = extract_text_regions_from_vision(result)
        extracted_text = Map.get(result, :text_summary, "") || ""

        {:ok, %{
          scene_description: Map.get(result, :scene_description, ""),
          objects_detected: Map.get(result, :objects_detected, []),
          text_summary: extracted_text,
          extracted_text: extracted_text,  # Add explicit extracted text field
          text_regions: text_regions,  # Add parsed text regions
          confidence: Map.get(result, :confidence, 0.8),
          cost: Map.get(result, :cost, calculate_openai_cost(byte_size(image_data))),
          provider: :openai,
          metadata: Map.get(result, :metadata, %{})
        }}

      {:error, :missing_api_key} ->
        if ProviderResolver.strict_mode?() do
          # In strict mode, never use mock
          Logger.error("OpenAI API key not configured and strict mode prevents mock")
          {:error, :missing_api_key}
        else
          # Fallback to a detailed mock if no API key
          Logger.warning("OpenAI API key not configured, using detailed mock response")
          perform_vision_analysis_mock(image_data, opts)
        end

      {:error, reason} = error ->
        Logger.error("OpenAI vision analysis failed: #{inspect(reason)}")
        error
    end
  end

  defp perform_vision_analysis(:anthropic, image_data, opts) do
    Logger.info("Performing vision analysis via Anthropic Claude Vision")

    # Build a perception-focused prompt that extracts text
    vision_prompt = build_vision_prompt(opts)

    # Call the Anthropic provider with standardized interface
    case Sparkline.Vision.Providers.Anthropic.analyze(image_data, prompt: vision_prompt) do
      {:ok, result} ->
        # Result is already in standardized format from analyze_image/2
        {:ok, result}

      {:error, :missing_api_key} ->
        Logger.warning("Anthropic API key not configured")
        {:error, :missing_api_key}

      {:error, reason} = error ->
        Logger.error("Anthropic vision analysis failed: #{inspect(reason)}")
        error
    end
  end

  defp perform_vision_analysis(:mock, image_data, opts) do
    Logger.info("Using mock vision provider")

    # Use mock provider for testing/development
    case Sparkline.Vision.Providers.Mock.analyze(image_data, opts) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  end

  defp perform_vision_analysis(provider, _image_data, _opts) do
    {:error, {:unsupported_vision_provider, provider}}
  end

  defp build_vision_prompt(opts) do
    caption = opts[:caption] || ""

    """
    Analyze this image with focus on TEXT EXTRACTION and content understanding.

    Your PRIMARY TASK is to extract ALL visible text from the image.

    Please provide a JSON response with the following structure:
    {
      "scene_description": "Brief description of what you see",
      "objects_detected": ["list", "of", "objects"],
      "text_content": "ALL text visible in the image, preserving layout where possible",
      "confidence": 0.0 to 1.0
    }

    CRITICAL REQUIREMENTS:
    1. Extract EVERY piece of text you can see, including:
       - Headlines, titles, captions
       - Body text, quotes, labels
       - Watermarks, credits, attributions
       - Text in images, memes, screenshots
       - Small text, footnotes, disclaimers

    2. For memes and quote cards:
       - Extract the main message/quote text
       - Include any attribution or source
       - Note text overlays on images

    3. If text is partially obscured or unclear:
       - Extract what you can see
       - Mark unclear portions with [unclear]

    4. Preserve text structure:
       - Use newlines to separate distinct text blocks
       - Maintain relative positioning if meaningful

    #{if caption != "", do: "User provided context: #{caption}", else: ""}

    Remember: Your primary job is TEXT EXTRACTION. The text_content field should contain ALL visible text.
    """
  end

  defp extract_text_regions_from_vision(vision_result) do
    # Parse the text_content or text_summary into regions
    text = Map.get(vision_result, :text_content, "") || Map.get(vision_result, :text_summary, "") || ""

    if text != "" do
      # Split into lines/regions and create text region structs
      text
      |> String.split("\n", trim: true)
      |> Enum.with_index()
      |> Enum.map(fn {line, index} ->
        %{
          text: String.trim(line),
          bbox: %{x: 0, y: index * 20, width: 100, height: 20},  # Approximate positioning
          confidence: Map.get(vision_result, :confidence, 0.8)
        }
      end)
      |> Enum.filter(fn region -> region.text != "" end)
    else
      []
    end
  end

  defp perform_vision_analysis_mock(_image_data, _opts) do
    # Detailed mock for when API is not available
    {:ok, %{
      scene_description: "Mock: Image analysis unavailable (no API key)",
      objects_detected: ["text", "image"],
      text_summary: "Mock: Text extraction requires OpenAI API key",
      extracted_text: "",
      text_regions: [],
      confidence: 0.0,
      cost: 0.0,
      provider: :openai,
      metadata: %{
        mock: true,
        reason: "missing_api_key"
      }
    }}
  end

  defp build_result(state) do
    elapsed_ms = System.monotonic_time(:millisecond) - state.started_at

    # Extract the actual text content
    extracted_text = extract_text_content(state)
    text_regions = extract_text_regions(state)

    # Build enhanced result with extracted text
    result = %PerceptionResult{
      text_regions: text_regions,
      scene_description: extract_scene_description(state),
      extracted_text: extracted_text,  # Add extracted text field
      ocr_confidence: extract_confidence(state.ocr_result),
      vision_confidence: extract_confidence(state.vision_result),
      cost_breakdown: %{
        ocr: Decimal.to_float(Map.get(state.costs, :ocr, Decimal.new("0.0"))),
        vision: Decimal.to_float(Map.get(state.costs, :vision, Decimal.new("0.0"))),
        total: Decimal.to_float(
          Decimal.add(
            Map.get(state.costs, :ocr, Decimal.new("0.0")),
            Map.get(state.costs, :vision, Decimal.new("0.0"))
          )
        ),
        currency: "USD"
      },
      provider_metadata: %{
        ocr: extract_metadata(state.ocr_result),
        vision: extract_metadata(state.vision_result),
        processing_time_ms: elapsed_ms,
        has_extracted_text: extracted_text != "",
        text_regions_count: length(text_regions)
      }
    }

    {:ok, result}
  end

  defp extract_text_regions(state) do
    # Combine text regions from both OCR and Vision analysis
    ocr_regions = case state.ocr_result do
      %{regions: regions} when is_list(regions) -> regions
      _ -> []
    end

    vision_regions = case state.vision_result do
      %{text_regions: regions} when is_list(regions) -> regions
      _ -> []
    end

    # If we have vision regions, prefer those (they're from actual analysis)
    # Otherwise fall back to OCR regions
    if length(vision_regions) > 0 do
      vision_regions
    else
      ocr_regions
    end
  end

  defp extract_scene_description(%{vision_result: %{scene_description: desc}}) when is_binary(desc) do
    desc
  end
  defp extract_scene_description(_), do: nil

  # Add helper to extract the actual text content
  defp extract_text_content(state) do
    # Try to get extracted text from vision result first
    vision_text = case state.vision_result do
      %{extracted_text: text} when is_binary(text) and text != "" -> text
      %{text_content: text} when is_binary(text) and text != "" -> text
      %{text_summary: text} when is_binary(text) and text != "" -> text
      _ -> nil
    end

    # Fall back to OCR text if available
    ocr_text = case state.ocr_result do
      %{text: text} when is_binary(text) and text != "" -> text
      _ -> nil
    end

    vision_text || ocr_text || ""
  end

  defp extract_confidence(%{confidence: confidence}) when is_number(confidence), do: confidence
  defp extract_confidence(_), do: 0.0

  defp extract_metadata(%{metadata: metadata}) when is_map(metadata), do: metadata
  defp extract_metadata(_), do: %{}

  # Cost estimation functions (based on provider pricing as of 2025)

  defp estimate_ocr_cost(:tesseract, _size), do: 0.0
  defp estimate_ocr_cost(:google_vision, _size) do
    # Google Cloud Vision pricing: ~$1.50 per 1000 images
    0.0015
  end
  defp estimate_ocr_cost(_, _), do: 0.001

  defp estimate_vision_cost(:openai, size) do
    calculate_openai_cost(size)
  end
  defp estimate_vision_cost(:anthropic, size) do
    calculate_anthropic_cost(size)
  end
  defp estimate_vision_cost(:mock, _size), do: 0.0
  defp estimate_vision_cost(_, _), do: 0.01

  defp calculate_openai_cost(image_size_bytes) do
    # OpenAI GPT-4V pricing estimate
    # Base cost + size-based scaling
    base_cost = 0.01
    size_factor = image_size_bytes / (1024 * 1024)  # Per MB
    base_cost + (size_factor * 0.005)
  end

  defp calculate_anthropic_cost(image_size_bytes) do
    # Anthropic Claude Vision pricing estimate
    # Similar to OpenAI but slightly different rates
    base_cost = 0.008
    size_factor = image_size_bytes / (1024 * 1024)  # Per MB
    base_cost + (size_factor * 0.004)
  end

  # Helper function to ensure a value is a Decimal
  defp ensure_decimal(nil, default), do: Decimal.new(default)
  defp ensure_decimal(%Decimal{} = decimal, _default), do: decimal
  defp ensure_decimal(value, _default) when is_float(value), do: Decimal.from_float(value)
  defp ensure_decimal(value, _default) when is_integer(value), do: Decimal.new(value)
  defp ensure_decimal(value, default) when is_binary(value) do
    case Decimal.parse(value) do
      {decimal, _remaining} -> decimal
      :error -> Decimal.new(default)
    end
  end
  defp ensure_decimal(_value, default), do: Decimal.new(default)
end

# PerceptionResult is defined in separate file: perception_result.ex