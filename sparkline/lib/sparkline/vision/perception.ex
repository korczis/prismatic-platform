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

  @default_ocr_confidence_threshold 0.7
  @default_vision_confidence_threshold 0.8

  # Provider configurations
  @providers %{
    openai: Sparkline.Vision.Providers.OpenAI,
    anthropic: Sparkline.Vision.Providers.Anthropic,
    tesseract: Sparkline.Vision.Providers.Tesseract
  }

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
    with :ok <- validate_budget(opts[:budget_limit]),
         {:ok, perception_state} <- initialize_perception(image_data, opts),
         {:ok, perception_state} <- maybe_run_ocr(perception_state),
         {:ok, perception_state} <- maybe_run_vision_llm(perception_state),
         {:ok, result} <- build_result(perception_state) do
      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("Perception failed: #{inspect(reason)}")
        error
    end
  end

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

    vision_cost = if opts[:vision_enabled] != false do
      estimate_vision_cost(opts[:vision_provider] || :openai, image_size)
    else
      0.0
    end

    {:ok, %{
      ocr_cost: ocr_cost,
      vision_cost: vision_cost,
      total_cost: ocr_cost + vision_cost,
      currency: "USD"
    }}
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
      costs: %{ocr: 0.0, vision: 0.0},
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
          costs: Map.put(state.costs, :ocr, ocr_result[:cost] || 0.0)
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
    # Mock implementation for Tesseract OCR
    # In production, this would call actual Tesseract binary or service
    {:ok, %{
      text: "Mock OCR text extraction",
      regions: [
        %{
          text: "Mock text region",
          bbox: %{x: 10, y: 10, width: 100, height: 20},
          confidence: 0.92
        }
      ],
      confidence: 0.90,
      cost: 0.0,  # Tesseract is free
      provider: :tesseract,
      metadata: %{
        processing_time_ms: 150,
        language: "eng"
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
    provider = resolve_vision_provider(opts[:vision_provider])

    # Check budget before making expensive API call
    budget_check = if opts[:budget_limit] do
      estimated_cost = estimate_vision_cost(provider, byte_size(image_data))
      current_total = Map.get(state.costs, :ocr, 0.0) + estimated_cost

      if current_total > opts[:budget_limit] do
        {:error, {:budget_exceeded, %{
          limit: opts[:budget_limit],
          estimated: current_total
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
              costs: Map.put(state.costs, :vision, vision_result[:cost] || 0.0)
            }}

          {:error, reason} ->
            # Vision LLM failure is non-fatal if OCR succeeded
            if state.ocr_result && !Map.get(state.ocr_result, :error) do
              Logger.warning("Vision LLM failed, using OCR only: #{inspect(reason)}")
              {:ok, %{state | vision_result: %{error: reason, confidence: 0.0}}}
            else
              {:error, {:vision_failed, reason}}
            end
        end

      {:error, _} = error ->
        error
    end
  end

  defp perform_vision_analysis(:openai, image_data, _opts) do
    # Mock implementation for OpenAI GPT-4V
    # In production, this would make actual API call
    {:ok, %{
      scene_description: "A document containing text and diagrams",
      objects_detected: ["text", "diagram", "table"],
      text_summary: "The image contains structured data in tabular format",
      confidence: 0.95,
      cost: calculate_openai_cost(byte_size(image_data)),
      provider: :openai,
      metadata: %{
        provider: :openai,
        model: "gpt-4-vision-preview",
        tokens_used: %{
          prompt: 85,
          completion: 120,
          total: 205
        },
        processing_time_ms: 1250
      }
    }}
  end

  defp perform_vision_analysis(:anthropic, image_data, _opts) do
    # Mock implementation for Anthropic Claude Vision
    # In production, this would make actual API call
    {:ok, %{
      scene_description: "Document analysis via Claude Vision",
      objects_detected: ["text", "structured_data"],
      text_summary: "Structured document with multiple data fields",
      confidence: 0.93,
      cost: calculate_anthropic_cost(byte_size(image_data)),
      provider: :anthropic,
      metadata: %{
        provider: :anthropic,
        model: "claude-3-opus",
        tokens_used: %{
          input: 95,
          output: 110,
          total: 205
        },
        processing_time_ms: 980
      }
    }}
  end

  defp perform_vision_analysis(provider, _image_data, _opts) do
    {:error, {:unsupported_vision_provider, provider}}
  end

  # Resolves the vision provider, handling :auto by checking API key availability
  defp resolve_vision_provider(nil), do: resolve_vision_provider(:auto)
  defp resolve_vision_provider(:auto) do
    openai_key = System.get_env("OPENAI_API_KEY") || Application.get_env(:sparkline, :openai_api_key)
    anthropic_key = System.get_env("ANTHROPIC_API_KEY") || Application.get_env(:sparkline, :anthropic_api_key)

    cond do
      # Prefer OpenAI if available (most stable vision API)
      openai_key && openai_key != "" ->
        :openai

      # Fall back to Anthropic if available
      anthropic_key && anthropic_key != "" ->
        :anthropic

      # Default to OpenAI for graceful degradation
      # The provider itself will handle missing API key errors
      true ->
        :openai
    end
  end
  defp resolve_vision_provider(provider) when provider in [:openai, :anthropic], do: provider
  defp resolve_vision_provider(_invalid_provider), do: :openai  # Safe fallback

  defp build_result(state) do
    elapsed_ms = System.monotonic_time(:millisecond) - state.started_at

    result = %PerceptionResult{
      text_regions: extract_text_regions(state),
      scene_description: extract_scene_description(state),
      ocr_confidence: extract_confidence(state.ocr_result),
      vision_confidence: extract_confidence(state.vision_result),
      cost_breakdown: %{
        ocr: Map.get(state.costs, :ocr, 0.0),
        vision: Map.get(state.costs, :vision, 0.0),
        total: Map.get(state.costs, :ocr, 0.0) + Map.get(state.costs, :vision, 0.0),
        currency: "USD"
      },
      provider_metadata: %{
        ocr: extract_metadata(state.ocr_result),
        vision: extract_metadata(state.vision_result),
        processing_time_ms: elapsed_ms
      }
    }

    {:ok, result}
  end

  defp extract_text_regions(%{ocr_result: %{regions: regions}}) when is_list(regions) do
    regions
  end
  defp extract_text_regions(_), do: []

  defp extract_scene_description(%{vision_result: %{scene_description: desc}}) when is_binary(desc) do
    desc
  end
  defp extract_scene_description(_), do: nil

  defp extract_confidence(%{confidence: confidence}) when is_number(confidence), do: confidence
  defp extract_confidence(_), do: 0.0

  defp extract_metadata(%{metadata: metadata}) when is_map(metadata), do: metadata
  defp extract_metadata(_), do: %{}

  # Cost estimation functions (based on provider pricing as of 2025)

  defp estimate_ocr_cost(:tesseract, _size), do: 0.0
  defp estimate_ocr_cost(:google_vision, size) do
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
end

# PerceptionResult is defined in separate file: perception_result.ex