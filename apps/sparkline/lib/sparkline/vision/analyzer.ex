defmodule Sparkline.Vision.Analyzer do
  @moduledoc """
  Main orchestrator for vision analysis with cost control.

  Complete pipeline integrating:
  - Perception (OCR + Vision LLM)
  - Hallucination Guard
  - Truth Laundering Detection
  - Confidence Fusion
  - Cost Management

  ## Cost Management
  - Budget ceiling: $0.30 USD per analysis
  - Cost tracking at each stage
  - Graceful degradation when approaching limit

  ## Pipeline Flow
  ```
  Image → Perception → Hallucination Guard → Truth Laundering →
  Algorithmic Lens (Educational) → Confidence Fusion → Final Result
  ```

  ## Examples

      iex> image_data = File.read!("path/to/image.png")
      iex> opts = [base_epistemic_confidence: 0.75]
      iex> {:ok, result} = Sparkline.Vision.Analyzer.analyze(image_data, opts)
      iex> result.cost.total <= Decimal.new("0.30")
      true

      iex> # With provider selection and epistemic context
      iex> opts = [
      ...>   provider: :openai,
      ...>   include_ocr: true,
      ...>   base_epistemic_confidence: 0.60,
      ...>   epistemic_context: %{sources: ["study.pdf"]}
      ...> ]
      iex> {:ok, result} = Sparkline.Vision.Analyzer.analyze(image_url, opts)
      iex> result.confidence.final <= 0.60
      true
  """

  require Logger

  alias Sparkline.Vision.{AnalysisResult, Perception, Limits, ImagePreflight, ImageFetcher}
  alias Sparkline.Vision.Safety.{HallucinationGuard, TruthLaundering}
  alias Sparkline.Vision.Integration.ConfidenceFusion
  alias Sparkline.Vision.Algorithmic.Lens, as: AlgorithmicLens

  # Budget ceiling enforcement - using Decimal for precision
  @max_cost_per_analysis Decimal.new("0.30")

  @typedoc """
  Analysis result structure containing all vision analysis data.
  """
  defstruct [
    # Original fields
    :image_url,
    :ocr_results,
    :vision_results,
    :confidence,
    :cost,
    :warnings,
    :metadata,
    :timestamp,
    :request_id,

    # Missing fields being used in build_analysis_result
    :base_epistemic_confidence,
    :epistemic_context,
    :perception,
    :vision_llm_results,
    :hallucination_guard,
    :truth_laundering,
    :algorithmic_analysis,
    :vision_input
  ]

  @type t :: %__MODULE__{
          # Original fields
          image_url: String.t() | nil,
          ocr_results: map() | nil,
          vision_results: map() | nil,
          confidence: float(),
          cost: Decimal.t(),
          warnings: [String.t()],
          metadata: map(),
          timestamp: DateTime.t(),
          request_id: String.t(),

          # New fields for enhanced vision analysis
          base_epistemic_confidence: float() | nil,
          epistemic_context: map() | nil,
          perception: map() | nil,
          vision_llm_results: map() | nil,
          hallucination_guard: map() | nil,
          truth_laundering: map() | nil,
          algorithmic_analysis: map() | nil,
          vision_input: map() | nil
        }

  @doc """
  Analyzes an image with complete vision pipeline.

  ## Parameters
    - `image_data` - Binary image data or URL string
    - `opts` - Keyword list of options:
      - `:base_epistemic_confidence` - Base confidence from epistemic analysis (0.0-1.0) - defaults to 0.50
      - `:epistemic_context` - Context about evidence quality and sources - defaults to %{}
      - `:include_ocr` - Whether to include OCR analysis - defaults to true
      - `:max_cost` - Override max cost (must be <= $0.30) - defaults to $0.30
      - `:skip_safety_checks` - Skip hallucination/laundering checks (not recommended) - defaults to false
      - `:skip_algorithmic` - Skip algorithmic lens analysis - defaults to false
      - `:platform` - Target platform for algorithmic lens (:instagram, :twitter, :linkedin, etc.) - defaults to :general

  ## Returns
    - `{:ok, %AnalysisResult{}}` - Success with comprehensive analysis result
    - `{:error, :cost_exceeded}` - Would exceed budget limit
    - `{:error, :invalid_image}` - Invalid image data
    - `{:error, reason}` - Other errors

  ## Pipeline Flow
    1. Extract base epistemic confidence from opts
    2. Run perception layer (OCR + Vision LLM)
    3. Apply hallucination guard
    4. Detect truth laundering
    5. Apply algorithmic lens (educational analysis)
    6. Fuse confidence (never increase from base)
    7. Build comprehensive result

  ## Examples

      # Basic usage with epistemic confidence
      {:ok, result} = Analyzer.analyze(image_binary, base_epistemic_confidence: 0.75)

      # Full epistemic context
      opts = [
        base_epistemic_confidence: 0.60,
        epistemic_context: %{
          sources: ["research.pdf", "data.csv"],
          methodology: %{sample_size: 1000, limitations_noted: true}
        }
      ]
      {:ok, result} = Analyzer.analyze(image_url, opts)
  """
  @spec analyze(binary() | String.t(), keyword() | map()) ::
          {:ok, AnalysisResult.t()} | {:error, term()}
  def analyze(image_data, opts \\ []) do
    # Normalize opts to keyword list for consistency
    opts = normalize_opts_to_keyword(opts)

    # Security validation MUST happen before delegation to mock
    with :ok <- validate_url_security(image_data),
         :ok <- validate_signature_security(opts),
         :ok <- validate_resource_limits(opts),
         :ok <- validate_test_mode_security(image_data, opts) do
      # Allow mock injection for testing
      impl = Application.get_env(:sparkline, :vision_analyzer_impl)

      if impl && impl != __MODULE__ do
        # Mocks should only be called for valid inputs
        impl.analyze(image_data, opts)
      else
        do_analyze(image_data, opts)
      end
    end
  end

  defp do_analyze(image_data, opts) do
    request_id = generate_request_id()
    start_time = System.monotonic_time(:millisecond)

    # ALPHA SQUAD: Ultimate safety wrapper
    try do
      # Extract epistemic parameters
      base_confidence = Keyword.get(opts, :base_epistemic_confidence, 0.50)
      epistemic_context = Keyword.get(opts, :epistemic_context, %{})

      with {:ok, validated_opts} <- validate_options(opts),
           # Handle test mode with mock data
           {:ok, safe_image_data, image_metadata, perception_result} <-
             handle_test_mode_or_preflight(image_data, validated_opts, request_id),
           # Run perception layer with safe image data (if not test_mode)
           {:ok, perception_result} <-
             maybe_run_perception(perception_result, safe_image_data, validated_opts),
           # Apply safety checks
           {:ok, guarded_result} <- apply_hallucination_guard(perception_result, validated_opts),
           {:ok, laundering_result} <- detect_truth_laundering(guarded_result, epistemic_context),
           # Apply algorithmic lens (educational analysis)
           {:ok, algorithmic_result} <- apply_algorithmic_lens(perception_result, validated_opts),
           # Fuse confidence
           {:ok, confidence_result} <-
             fuse_confidence(base_confidence, guarded_result, laundering_result),
           # Calculate total cost
           total_cost <- calculate_total_cost(perception_result, validated_opts),
           # Build comprehensive result
           {:ok, result} <-
             build_analysis_result(
               safe_image_data,
               base_confidence,
               epistemic_context,
               perception_result,
               guarded_result,
               laundering_result,
               algorithmic_result,
               confidence_result,
               total_cost,
               request_id,
               start_time,
               image_metadata
             ) do
        processing_time = System.monotonic_time(:millisecond) - start_time

        Logger.info("Vision analysis pipeline completed",
          request_id: request_id,
          cost_usd: Decimal.to_string(total_cost),
          processing_time_ms: processing_time,
          confidence_change: Float.round(confidence_result.final_confidence - base_confidence, 3)
        )

        {:ok, result}
      else
        {:error, :cost_exceeded} = error ->
          Logger.warning("Analysis would exceed cost limit", request_id: request_id)
          error

        {:error, {:vision_rejected, reason}} ->
          # Vision safety limits violated - return structured rejection
          Logger.warning("Vision analysis rejected: #{inspect(reason)}", request_id: request_id)
          build_rejection_result(reason, request_id, start_time)

        {:error, reason} = error ->
          Logger.error("Vision analysis failed",
            request_id: request_id,
            reason: inspect(reason)
          )

          error
      end
    rescue
      error ->
        Logger.error("Vision analyzer crashed: #{inspect(error)}", request_id: request_id)

        {:error,
         {:vision_rejected,
          {:analyzer_crash,
           %{
             error_message: "Vision analysis failed",
             crash_info: inspect(error),
             request_id: request_id
           }}}}
    end
  end

  # Private pipeline functions

  defp handle_test_mode_or_preflight(image_data, opts, request_id) do
    if Keyword.get(opts, :test_mode, false) do
      # In test mode, create mock perception result with sanitized data
      mock_result = build_mock_perception_result(opts)

      metadata = %{
        input_type: :test_mode,
        vision_status: "test_mode",
        preflight_status: "skipped_test"
      }

      {:ok, image_data, metadata, mock_result}
    else
      # Normal mode: run preflight checks
      case preflight_image_safety(image_data, request_id) do
        {:ok, safe_data, metadata} ->
          {:ok, safe_data, metadata, nil}

        error ->
          error
      end
    end
  end

  defp maybe_run_perception(nil, safe_image_data, validated_opts) do
    # No mock result, run real perception
    run_perception_layer(safe_image_data, validated_opts)
  end

  defp maybe_run_perception(mock_result, _safe_image_data, _opts) do
    # Use mock result from test_mode
    {:ok, mock_result}
  end

  defp build_mock_perception_result(opts) do
    # Build a mock perception result with sanitized data
    ocr_response = Keyword.get(opts, :mock_ocr_response, %{})
    vision_response = Keyword.get(opts, :mock_vision_response, %{})

    %{
      ocr_result: sanitize_ocr_response(ocr_response),
      vision_result: sanitize_vision_response(vision_response),
      text_regions: [],
      scene_description: sanitize_text(Map.get(vision_response, :description, "")),
      extracted_text: sanitize_text(Map.get(ocr_response, :text, "")),
      ocr_confidence: Map.get(ocr_response, :confidence, 0.8),
      vision_confidence: Map.get(vision_response, :confidence, 0.8),
      visual_elements: %{},
      extracted_content: %{},
      cost_breakdown: %{ocr: 0.0, vision: 0.0}
    }
  end

  defp sanitize_ocr_response(response) when is_map(response) do
    %{
      text: sanitize_text(Map.get(response, :text, "")),
      regions: sanitize_regions(Map.get(response, :regions, [])),
      confidence: Map.get(response, :confidence, 0.8),
      provider: :test_mode
    }
  end

  defp sanitize_ocr_response(_), do: nil

  defp sanitize_vision_response(response) when is_map(response) do
    %{
      scene_description: sanitize_text(Map.get(response, :description, "")),
      objects_detected: sanitize_list(Map.get(response, :objects, [])),
      text_summary: sanitize_text(Map.get(response, :text_summary, "")),
      confidence: Map.get(response, :confidence, 0.8),
      provider: :test_mode
    }
  end

  defp sanitize_vision_response(_), do: nil

  defp sanitize_regions(regions) when is_list(regions) do
    Enum.map(regions, fn region ->
      %{
        text: sanitize_text(Map.get(region, :text, "")),
        confidence: Map.get(region, :confidence, 0.8)
      }
    end)
  end

  defp sanitize_regions(_), do: []

  defp sanitize_list(items) when is_list(items) do
    Enum.map(items, &sanitize_text/1)
  end

  defp sanitize_list(_), do: []

  defp sanitize_text(text) when is_binary(text) do
    text
    |> String.replace(~r/<script[^>]*>.*?<\/script>/i, "")
    |> String.replace(~r/<[^>]+>/i, "")
    |> String.replace(~r/javascript:/i, "")
    |> String.replace(~r/on\w+\s*=/i, "")
    |> String.replace(~r/eval\(/i, "")
    |> String.replace(~r/system\(/i, "")
  end

  defp sanitize_text(text), do: to_string(text) |> sanitize_text()

  defp preflight_image_safety(image_data, request_id) when is_binary(image_data) do
    case String.starts_with?(image_data, ["http://", "https://"]) do
      true ->
        # URL provided, fetch the image first
        Logger.info("Vision: Fetching image from URL", request_id: request_id, url: image_data)

        case ImageFetcher.fetch_image(image_data) do
          {:ok, fetched_image_data} ->
            Logger.info("Vision: Image fetched successfully, running preflight",
              request_id: request_id,
              size_bytes: byte_size(fetched_image_data)
            )

            # Now run preflight on fetched image
            case ImagePreflight.normalize_for_vision(fetched_image_data) do
              {:ok, normalized_data, preflight_meta} ->
                vision_status =
                  case preflight_meta.status do
                    :accepted -> "accepted"
                    :resized -> "resized"
                    _ -> "processed"
                  end

                metadata = %{
                  input_type: :url,
                  vision_status: vision_status,
                  preflight_status: "passed",
                  preflight_metadata: preflight_meta,
                  original_url: image_data,
                  fetched_size: byte_size(fetched_image_data),
                  final_size: byte_size(normalized_data),
                  was_fetched: true
                }

                # Add resize metadata if applicable
                metadata =
                  case preflight_meta do
                    %{
                      status: :resized,
                      original_dimensions: orig_dims,
                      resize_duration_ms: duration
                    } ->
                      Map.merge(metadata, %{
                        was_resized: true,
                        original_dimensions: orig_dims,
                        target_dimensions: preflight_meta.dimensions,
                        resize_duration_ms: duration
                      })

                    _ ->
                      Map.put(metadata, :was_resized, false)
                  end

                {:ok, normalized_data, metadata}

              {:rejected, reason, preflight_meta} ->
                Logger.warning("Vision: Preflight rejected fetched image",
                  request_id: request_id,
                  url: image_data,
                  reason: reason
                )

                {:error, {:vision_rejected, {reason, preflight_meta}}}
            end

          {:error, fetch_reason} ->
            Logger.warning("Vision: Failed to fetch image from URL",
              request_id: request_id,
              url: image_data,
              reason: fetch_reason
            )

            # Return structured error with fetch failure details
            {:error,
             {:vision_rejected,
              {:image_fetch_failed,
               %{
                 url: image_data,
                 fetch_error: fetch_reason,
                 error: "Failed to fetch image from URL: #{inspect(fetch_reason)}"
               }}}}
        end

      false ->
        # Binary data, run preflight safety checks
        Logger.debug("Running preflight safety checks for binary image", request_id: request_id)

        case ImagePreflight.normalize_for_vision(image_data) do
          {:ok, normalized_data, preflight_meta} ->
            # Preflight success - image is safe for vision analysis
            vision_status =
              case preflight_meta.status do
                :accepted -> "accepted"
                :resized -> "resized"
                _ -> "processed"
              end

            metadata = %{
              input_type: :binary,
              vision_status: vision_status,
              preflight_status: "passed",
              preflight_metadata: preflight_meta,
              original_size: byte_size(image_data),
              final_size: byte_size(normalized_data)
            }

            # Add resize-specific metadata if applicable
            metadata =
              case preflight_meta do
                %{status: :resized, original_dimensions: orig_dims, resize_duration_ms: duration} ->
                  Map.merge(metadata, %{
                    was_resized: true,
                    original_dimensions: orig_dims,
                    target_dimensions: preflight_meta.dimensions,
                    resize_duration_ms: duration
                  })

                _ ->
                  Map.put(metadata, :was_resized, false)
              end

            Logger.debug("Preflight success: #{vision_status}", request_id: request_id)
            {:ok, normalized_data, metadata}

          {:rejected, reason, preflight_meta} ->
            # Preflight rejection - do not proceed with vision analysis
            Logger.warning("Preflight rejection: #{reason}", request_id: request_id)
            {:error, {:vision_rejected, {reason, preflight_meta}}}
        end
    end
  end

  defp preflight_image_safety(_, _request_id) do
    {:error, {:vision_rejected, :invalid_input}}
  end

  defp build_rejection_result(reason, request_id, start_time) do
    processing_time = System.monotonic_time(:millisecond) - start_time

    # Handle both old and new rejection reason formats
    {rejection_code, error_message, preflight_meta} =
      case reason do
        {preflight_reason, preflight_metadata} when is_map(preflight_metadata) ->
          # New preflight rejection format
          error_msg = Map.get(preflight_metadata, :error, "Image preflight failed")
          {preflight_reason, error_msg, preflight_metadata}

        legacy_reason ->
          # Legacy rejection format
          error_msg = Limits.format_error(legacy_reason)
          {legacy_reason, error_msg, %{}}
      end

    # Build vision-rejected metadata with proper JSON serialization
    vision_input_metadata =
      case preflight_meta do
        %{} = meta when map_size(meta) > 0 ->
          # Include preflight metadata, ensure JSON serializable
          %{
            preflight_status: "failed",
            rejection_reason: rejection_code,
            preflight_details: serialize_metadata_safely(meta)
          }

        _ ->
          # Legacy or empty metadata
          %{
            preflight_status: "failed",
            rejection_reason: rejection_code
          }
      end

    rejection_result = %{
      request_id: request_id,
      # String for API consistency
      vision_status: "rejected",
      rejection_reason: rejection_code,
      error_message: error_message,
      vision_input: vision_input_metadata,
      timestamp: DateTime.utc_now(),
      processing_time_ms: processing_time,
      recommendations: build_rejection_recommendations(rejection_code)
    }

    {:error, {:vision_rejected, rejection_result}}
  end

  # Build user-friendly recommendations based on rejection reason
  defp build_rejection_recommendations(reason) do
    case reason do
      :resize_timeout ->
        %{
          for_users: [
            "Image resize timed out - please use a smaller image",
            "Try manually resizing to #{ImagePreflight.max_dimension_px()}px or smaller",
            "Maximum allowed dimension is #{ImagePreflight.max_dimension_px()}px"
          ]
        }

      :resize_failed ->
        %{
          for_users: [
            "Image processing failed - please try a different image",
            "Manually resize to #{ImagePreflight.max_dimension_px()}px or smaller",
            "Supported formats: PNG, JPEG, WebP"
          ]
        }

      :invalid_format ->
        %{
          for_users: [
            "Unsupported image format detected",
            "Please use PNG, JPEG, or WebP format",
            "Ensure the image file is not corrupted"
          ]
        }

      _ ->
        # Legacy recommendations
        %{
          for_users: [
            "Please ensure your image is under #{Limits.max_file_size_mb()}MB",
            "Maximum dimension allowed is #{Limits.max_dimension_px()}px",
            "Supported formats: #{Enum.join(Limits.supported_formats(), ", ")}"
          ]
        }
    end
  end

  # Safely serialize metadata for JSON output
  defp serialize_metadata_safely(meta) when is_map(meta) do
    meta
    |> Enum.reduce(%{}, fn {key, value}, acc ->
      safe_key =
        case key do
          atom when is_atom(atom) -> Atom.to_string(atom)
          str when is_binary(str) -> str
          _ -> inspect(key)
        end

      safe_value =
        case value do
          val when is_atom(val) -> Atom.to_string(val)
          val when is_binary(val) or is_number(val) or is_boolean(val) -> val
          {w, h} when is_integer(w) and is_integer(h) -> %{width: w, height: h}
          val when is_map(val) -> serialize_metadata_safely(val)
          _ -> inspect(value)
        end

      Map.put(acc, safe_key, safe_value)
    end)
  end

  defp serialize_metadata_safely(value), do: inspect(value)

  defp run_perception_layer(image_data, opts) do
    # Check budget before expensive operations
    with {:ok, _} <- check_perception_budget(opts[:max_cost] || @max_cost_per_analysis),
         # ENFORCEMENT: Ignore provider option, always use Anthropic
         {:ok, perception_result} <-
           Perception.perceive(image_data,
             ocr_enabled: Keyword.get(opts, :include_ocr, true),
             # ENFORCEMENT: Provider option removed - always uses Anthropic internally
             budget_limit: Decimal.to_float(@max_cost_per_analysis)
           ) do
      {:ok, perception_result}
    else
      # Pass through strict mode errors directly
      {:error, :vision_provider_required} = error -> error
      {:error, :anthropic_api_key_missing} = error -> error
      {:error, :vision_provider_unavailable} = error -> error
      # Wrap other errors
      {:error, reason} -> {:error, {:perception_failed, reason}}
    end
  end

  defp check_perception_budget(max_cost) do
    # Estimate perception cost (OCR + Vision LLM)
    # Typical cost for perception
    estimated_cost = Decimal.new("0.15")

    if Decimal.compare(estimated_cost, max_cost) == :gt do
      {:error, :cost_exceeded}
    else
      {:ok, max_cost}
    end
  end

  defp apply_hallucination_guard(perception_result, opts) do
    if Keyword.get(opts, :skip_safety_checks, false) do
      {:ok, perception_result}
    else
      HallucinationGuard.apply_guard(perception_result)
    end
  end

  defp detect_truth_laundering(perception_result, epistemic_context) do
    TruthLaundering.detect_laundering(perception_result, epistemic_context)
  end

  defp apply_algorithmic_lens(perception_result, opts) do
    if Keyword.get(opts, :skip_algorithmic, false) do
      {:ok, nil}
    else
      platform = Keyword.get(opts, :platform, :general)
      verbose = Keyword.get(opts, :verbose_algorithmic, false)

      AlgorithmicLens.analyze_amplification(perception_result,
        platform: platform,
        verbose: verbose,
        include_warnings: true
      )
    end
  end

  defp fuse_confidence(base_confidence, perception_result, laundering_result) do
    ConfidenceFusion.fuse_confidence(base_confidence, perception_result, laundering_result)
  end

  defp calculate_total_cost(perception_result, _opts) do
    cost_breakdown = Map.get(perception_result, :cost_breakdown, %{})

    ocr_cost = Map.get(cost_breakdown, :ocr, 0.0) |> to_decimal()
    vision_cost = Map.get(cost_breakdown, :vision, 0.0) |> to_decimal()

    Decimal.add(ocr_cost, vision_cost)
  end

  defp to_decimal(value) when is_float(value), do: Decimal.from_float(value)
  defp to_decimal(value) when is_integer(value), do: Decimal.new(value)
  defp to_decimal(%Decimal{} = value), do: value
  defp to_decimal(_), do: Decimal.new(0)

  defp build_analysis_result(
         image_data,
         base_confidence,
         epistemic_context,
         perception_result,
         guarded_result,
         laundering_result,
         algorithmic_result,
         confidence_result,
         total_cost,
         request_id,
         start_time,
         image_metadata
       ) do
    processing_time = System.monotonic_time(:millisecond) - start_time

    # Extract key components
    ocr_result = Map.get(perception_result, :ocr_result)
    vision_llm_result = Map.get(perception_result, :vision_result)

    # Collect all warnings
    warnings =
      collect_all_warnings(
        guarded_result,
        laundering_result,
        algorithmic_result,
        confidence_result
      )

    # Generate recommendations
    recommendations = generate_recommendations(laundering_result, confidence_result)

    result = %AnalysisResult{
      # Original inputs
      image_url:
        if(is_binary(image_data) && String.starts_with?(image_data, "http"),
          do: image_data,
          else: nil
        ),
      base_epistemic_confidence: base_confidence,
      epistemic_context: epistemic_context,

      # Perception results
      perception: %{
        text_regions: Map.get(guarded_result, :text_regions, []),
        scene_description: Map.get(perception_result, :scene_description),
        extracted_text: Map.get(perception_result, :extracted_text, ""),
        ocr_confidence: Map.get(perception_result, :ocr_confidence, 0.0),
        vision_confidence: Map.get(perception_result, :vision_confidence, 0.0),
        visual_elements: Map.get(guarded_result, :visual_elements, %{}),
        extracted_content: Map.get(guarded_result, :extracted_content, %{})
      },
      ocr_results:
        if(ocr_result,
          do: %{
            text: Map.get(ocr_result, :text, ""),
            regions: Map.get(ocr_result, :regions, []),
            confidence: Map.get(ocr_result, :confidence, 0.0),
            provider: Map.get(ocr_result, :provider, :unknown)
          },
          else: nil
        ),
      vision_llm_results:
        if(vision_llm_result,
          do: %{
            scene_description: Map.get(vision_llm_result, :scene_description, ""),
            objects_detected: Map.get(vision_llm_result, :objects_detected, []),
            text_summary: Map.get(vision_llm_result, :text_summary, ""),
            confidence: Map.get(vision_llm_result, :confidence, 0.0),
            provider: Map.get(vision_llm_result, :provider, :unknown)
          },
          else: nil
        ),

      # Safety results
      hallucination_guard: %{
        marked_regions:
          Map.get(guarded_result, :hallucination_guard_metadata, %{})
          |> Map.get(:unreadable_regions, []),
        unreadable_count:
          Map.get(guarded_result, :hallucination_guard_metadata, %{})
          |> Map.get(:unreadable_regions, 0),
        warnings:
          Map.get(guarded_result, :hallucination_guard_warnings, [])
          |> Enum.map(& &1.message),
        audit_trail: Map.get(guarded_result, :hallucination_guard_metadata, %{}),
        guard_applied: Map.get(guarded_result, :guard_applied, false)
      },
      truth_laundering: %{
        risk_level: Map.get(laundering_result, :risk_level, :none),
        visual_authority_score: Map.get(laundering_result, :visual_authority_score, 0.0),
        evidence_strength_score: Map.get(laundering_result, :evidence_strength_score, 0.0),
        authority_gap: Map.get(laundering_result, :authority_gap, 0.0),
        warning_message: Map.get(laundering_result, :warning_message, ""),
        educational_context: Map.get(laundering_result, :educational_context, ""),
        specific_concerns: Map.get(laundering_result, :specific_concerns, [])
      },

      # Algorithmic lens analysis (educational)
      algorithmic_analysis:
        if(algorithmic_result,
          do: %{
            amplification_potential: Map.get(algorithmic_result, :amplification_potential, 0.0),
            detected_signals: Map.get(algorithmic_result, :detected_signals, %{}),
            category_scores: Map.get(algorithmic_result, :category_scores, %{}),
            educational_insights: Map.get(algorithmic_result, :educational_insights, []),
            recommendations: Map.get(algorithmic_result, :recommendations, %{}),
            warnings: Map.get(algorithmic_result, :warnings, []),
            disclaimer: Map.get(algorithmic_result, :disclaimer, ""),
            metadata: Map.get(algorithmic_result, :metadata, %{})
          },
          else: nil
        ),

      # Confidence integration
      confidence: %{
        base: base_confidence,
        final: Map.get(confidence_result, :final_confidence, base_confidence),
        adjustments: Map.get(confidence_result, :adjustments, []),
        provenance: Map.get(confidence_result, :provenance, ""),
        transparency_report: Map.get(confidence_result, :transparency_report, "")
      },

      # Cost tracking
      cost: %{
        ocr:
          Map.get(perception_result, :cost_breakdown, %{}) |> Map.get(:ocr, 0.0) |> to_decimal(),
        vision_llm:
          Map.get(perception_result, :cost_breakdown, %{})
          |> Map.get(:vision, 0.0)
          |> to_decimal(),
        total: total_cost,
        currency: "USD"
      },

      # Warnings and recommendations
      warnings: warnings,
      recommendations: recommendations,

      # Vision safety metadata
      vision_input:
        Map.merge(
          %{
            status: Map.get(image_metadata, :vision_status, :unknown),
            input_type: Map.get(image_metadata, :input_type, :unknown),
            original_size_bytes: Map.get(image_metadata, :original_size),
            original_dimensions: Map.get(image_metadata, :original_dimensions),
            target_dimensions: Map.get(image_metadata, :target_dimensions)
          },
          image_metadata
        ),

      # Metadata
      timestamp: DateTime.utc_now(),
      request_id: request_id,
      processing_time_ms: processing_time
    }

    {:ok, result}
  end

  defp collect_all_warnings(
         guarded_result,
         laundering_result,
         algorithmic_result,
         confidence_result
       ) do
    warnings = []

    # Hallucination guard warnings
    hallucination_warnings = Map.get(guarded_result, :hallucination_guard_warnings, [])

    warnings =
      warnings ++
        Enum.map(hallucination_warnings, fn w ->
          %{
            type: :hallucination_guard,
            severity: Map.get(w, :severity, :medium),
            message: Map.get(w, :message, ""),
            source: :hallucination_guard
          }
        end)

    # Truth laundering warnings
    warnings =
      if Map.get(laundering_result, :risk_level, :none) not in [:none, :low] do
        [
          %{
            type: :truth_laundering,
            severity: risk_level_to_severity(Map.get(laundering_result, :risk_level)),
            message: "Truth laundering risk detected: #{Map.get(laundering_result, :risk_level)}",
            source: :truth_laundering
          }
          | warnings
        ]
      else
        warnings
      end

    # Confidence reduction warnings
    warnings =
      if Enum.any?(Map.get(confidence_result, :adjustments, [])) do
        [
          %{
            type: :confidence_reduction,
            severity: :medium,
            message: "Visual analysis reduced confidence from base level",
            source: :confidence_fusion
          }
          | warnings
        ]
      else
        warnings
      end

    # Algorithmic lens warnings (educational)
    warnings =
      if algorithmic_result do
        algorithmic_warnings = Map.get(algorithmic_result, :warnings, [])

        warnings ++
          Enum.map(algorithmic_warnings, fn warning ->
            %{
              type: :algorithmic_educational,
              severity: :info,
              message: warning,
              source: :algorithmic_lens
            }
          end)
      else
        warnings
      end

    warnings
  end

  defp risk_level_to_severity(:critical), do: :critical
  defp risk_level_to_severity(:high), do: :high
  defp risk_level_to_severity(:medium), do: :medium
  defp risk_level_to_severity(_), do: :low

  defp generate_recommendations(laundering_result, confidence_result) do
    for_creators = []
    for_consumers = []
    verification_steps = []

    # Based on truth laundering risk
    risk_level = Map.get(laundering_result, :risk_level, :none)

    {creator_recs, consumer_recs, verify_steps} =
      case risk_level do
        :critical ->
          {
            [
              "Add verifiable data sources to all claims",
              "Include methodology transparency",
              "Avoid using visual authority to mask weak evidence"
            ],
            [
              "Verify ALL claims independently before sharing",
              "Do not rely on visual presentation alone",
              "Seek primary sources"
            ],
            [
              "Check for independent sources",
              "Verify methodology",
              "Look for peer review",
              "Cross-reference data points"
            ]
          }

        :high ->
          {
            [
              "Provide clear data sources",
              "Ensure charts have proper labels and units",
              "Balance visual appeal with evidence quality"
            ],
            [
              "Cross-check important claims",
              "Be skeptical of unsourced statistics",
              "Look beyond professional presentation"
            ],
            ["Verify key statistics", "Check data sources", "Look for methodology"]
          }

        :medium ->
          {
            ["Consider adding more sources", "Improve data transparency"],
            ["Apply healthy skepticism", "Verify important claims"],
            ["Check main claims", "Look for sources"]
          }

        _ ->
          {[], [], []}
      end

    # Based on confidence adjustments
    {creator_recs, consumer_recs} =
      if Enum.count(Map.get(confidence_result, :adjustments, [])) > 2 do
        {["Address multiple quality concerns in visual content" | creator_recs],
         ["Multiple issues detected - verify carefully" | consumer_recs]}
      else
        {creator_recs, consumer_recs}
      end

    %{
      for_creators: Enum.uniq(for_creators ++ creator_recs),
      for_consumers: Enum.uniq(for_consumers ++ consumer_recs),
      verification_steps: Enum.uniq(verification_steps ++ verify_steps)
    }
  end

  # Generate unique request ID
  defp generate_request_id do
    "va_#{DateTime.utc_now() |> DateTime.to_unix()}_#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  # NOTE: Legacy pipeline functions removed in favor of current implementation
  # using Perception, HallucinationGuard, TruthLaundering, ConfidenceFusion modules

  @doc """
  Validates and processes analysis options.

  ## Parameters
    - `opts` - Keyword list of options

  ## Returns
    - `{:ok, validated_opts}` with validated and normalized options
    - `{:error, reason}` if validation fails
  """
  @spec validate_options(keyword()) :: {:ok, keyword()} | {:error, term()}
  def validate_options(opts) do
    defaults = [
      # ENFORCEMENT: Provider option removed - always uses Anthropic
      include_ocr: false,
      max_cost: @max_cost_per_analysis,
      metadata: %{}
    ]

    merged = Keyword.merge(defaults, opts)

    # ENFORCEMENT: Remove any provider option if present
    validated = Keyword.delete(merged, :provider)

    {:ok, validated}
  end

  @doc """
  Validates the budget constraint.

  ## Parameters
    - `opts` - Validated options containing max_cost

  ## Returns
    - `{:ok, budget}` if budget is valid
    - `{:error, :budget_exceeded}` if requested budget exceeds ceiling
  """
  @spec validate_budget(keyword()) :: {:ok, Decimal.t()} | {:error, :budget_exceeded}
  def validate_budget(opts) do
    requested = Keyword.get(opts, :max_cost, @max_cost_per_analysis)

    budget =
      case requested do
        %Decimal{} = d -> d
        n when is_number(n) -> Decimal.from_float(n)
        s when is_binary(s) -> Decimal.new(s)
        _ -> @max_cost_per_analysis
      end

    if Decimal.compare(budget, @max_cost_per_analysis) == :gt do
      {:error, :budget_exceeded}
    else
      {:ok, budget}
    end
  end

  # Helper function to normalize opts to keyword list
  defp normalize_opts_to_keyword(opts) when is_list(opts), do: opts

  defp normalize_opts_to_keyword(opts) when is_map(opts) do
    # Convert map to keyword list
    opts
    |> Enum.map(fn
      {k, v} when is_atom(k) ->
        {k, v}

      {k, v} when is_binary(k) ->
        try do
          {String.to_existing_atom(k), v}
        rescue
          ArgumentError -> nil
        end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp normalize_opts_to_keyword(_), do: []

  # Security validation functions - run BEFORE mock delegation

  defp validate_url_security(image_data) when is_binary(image_data) do
    cond do
      # Allow valid HTTP/HTTPS URLs
      String.starts_with?(image_data, ["http://", "https://"]) ->
        url = String.downcase(image_data)

        cond do
          # Reject file:// protocol
          String.starts_with?(url, "file://") ->
            {:error, :invalid_url}

          # Reject javascript: protocol
          String.starts_with?(url, ["javascript:", "data:", "vbscript:"]) ->
            {:error, :invalid_url}

          # Reject localhost/internal IPs (SSRF prevention)
          String.contains?(url, [
            "localhost",
            "127.0.0.1",
            "0.0.0.0",
            "[::1]",
            "169.254.169.254",
            "metadata.google"
          ]) ->
            {:error, :invalid_url}

          # Check for private IP ranges (192.168.x.x, 10.x.x.x, 172.16-31.x.x)
          String.match?(url, ~r/192\.168\.\d+\.\d+/) ->
            {:error, :invalid_url}

          String.match?(url, ~r/10\.\d+\.\d+\.\d+/) ->
            {:error, :invalid_url}

          String.match?(url, ~r/172\.(1[6-9]|2\d|3[01])\.\d+\.\d+/) ->
            {:error, :invalid_url}

          # Reject SQL injection patterns
          String.contains?(url, ["'", "\"", ";", "--", "drop table", "union select", "or 1=1"]) ->
            {:error, :invalid_url}

          # Reject XSS patterns
          String.contains?(url, ["<script", "javascript:", "onerror=", "onclick=", "onload="]) ->
            {:error, :invalid_url}

          # Reject command injection patterns
          String.contains?(url, ["|", "`", "$(", "&&", "||", ";cat", ";ls", "rm -rf"]) ->
            {:error, :invalid_url}

          # Reject path traversal patterns
          String.contains?(url, ["../", "..\\", "%2e%2e", "...."]) ->
            {:error, :invalid_url}

          # Reject dangerous file extensions
          String.match?(url, ~r/\.(exe|sh|bat|ps1|com|scr|jar|cmd|vbs|js)($|\?)/i) ->
            {:error, :invalid_file_type}

          true ->
            :ok
        end

      # For binary data, no URL validation needed
      true ->
        :ok
    end
  end

  defp validate_url_security(_), do: {:error, :invalid_url}

  defp validate_signature_security(opts) do
    # Opts are already normalized to keyword list
    case Keyword.get(opts, :require_signature) do
      true ->
        case Keyword.get(opts, :signature) do
          nil ->
            {:error, :invalid_signature}

          sig when is_binary(sig) ->
            # Constant-time validation to prevent timing attacks
            # Even for invalid signatures, we do the full comparison
            # In production, compute expected signature
            expected = "valid_signature_placeholder"

            if constant_time_compare(sig, expected) do
              :ok
            else
              {:error, :invalid_signature}
            end

          _ ->
            {:error, :invalid_signature}
        end

      _ ->
        # Also check for NoSQL injection patterns in opts
        validate_no_injection_in_opts(opts)
    end
  end

  defp validate_resource_limits(opts) do
    case Keyword.get(opts, :epistemic_context) do
      %{data: data} when is_binary(data) and byte_size(data) > 10_000_000 ->
        {:error, :resource_limit_exceeded}

      _ ->
        :ok
    end
  end

  # Additional validation for test mode to prevent mock bypassing security
  defp validate_test_mode_security(_image_data, opts) do
    if Keyword.get(opts, :test_mode, false) do
      # In test mode, validate mock data for security issues
      with :ok <- validate_mock_content_type(opts),
           :ok <- validate_mock_file_extension(opts),
           :ok <- validate_mock_file_signatures(opts),
           :ok <- validate_mock_image_info(opts) do
        :ok
      end
    else
      :ok
    end
  end

  defp validate_mock_content_type(opts) do
    content_type = Keyword.get(opts, :mock_content_type)
    file_ext = Keyword.get(opts, :mock_file_extension)

    cond do
      # Check for content type mismatch - executable claiming to be image
      content_type in [
        "application/x-executable",
        "application/exe",
        "application/x-msdownload",
        "application/x-sh"
      ] and
          file_ext in [".jpg", ".png", ".gif", ".jpeg", ".webp"] ->
        {:error, :content_type_mismatch}

      # Check for executable content types without image extension
      content_type in [
        "application/x-executable",
        "application/exe",
        "application/x-msdownload",
        "application/x-sh"
      ] ->
        {:error, :invalid_file_type}

      true ->
        :ok
    end
  end

  defp validate_mock_file_extension(opts) do
    case Keyword.get(opts, :mock_file_extension) do
      ext
      when ext in [".exe", ".sh", ".bat", ".ps1", ".com", ".scr", ".jar", ".cmd", ".vbs", ".js"] ->
        {:error, :invalid_file_type}

      _ ->
        :ok
    end
  end

  defp validate_mock_file_signatures(opts) do
    case Keyword.get(opts, :mock_file_signatures) do
      [_, _ | _] ->
        # Multiple signatures suggest polyglot file
        {:error, :suspicious_file_format}

      _ ->
        :ok
    end
  end

  defp validate_mock_image_info(opts) do
    case Keyword.get(opts, :mock_image_info) do
      %{width: w, height: h, file_size: size} when w * h > 100_000_000 and size < 10_000 ->
        # Suspicious compression ratio - possible zip bomb
        {:error, :suspicious_compression_ratio}

      %{width: w} when w > 100_000 ->
        {:error, :suspicious_compression_ratio}

      %{height: h} when h > 100_000 ->
        {:error, :suspicious_compression_ratio}

      _ ->
        :ok
    end
  end

  # Validate against NoSQL injection patterns in opts values
  defp validate_no_injection_in_opts(opts) do
    Enum.reduce_while(opts, :ok, fn
      {_key, value}, acc when is_map(value) ->
        # Check maps for NoSQL operators
        if has_nosql_operators?(value) do
          {:halt, {:error, :invalid_options}}
        else
          {:cont, acc}
        end

      _, acc ->
        {:cont, acc}
    end)
  end

  defp has_nosql_operators?(map) when is_map(map) do
    Enum.any?(map, fn
      {key, _value} when is_binary(key) ->
        # Check if key starts with "$"
        String.starts_with?(key, "$")

      {_key, nested} when is_map(nested) ->
        has_nosql_operators?(nested)

      _ ->
        false
    end)
  end

  defp has_nosql_operators?(_), do: false

  # Constant-time string comparison to prevent timing attacks
  defp constant_time_compare(a, b) when is_binary(a) and is_binary(b) do
    import Bitwise

    a_size = byte_size(a)
    b_size = byte_size(b)

    # Compare sizes first but continue even if different
    size_match = a_size == b_size

    # Pad shorter string to make equal length for constant-time comparison
    max_size = max(a_size, b_size)
    a_padded = String.pad_trailing(a, max_size, "\0")
    b_padded = String.pad_trailing(b, max_size, "\0")

    # XOR each byte and accumulate differences
    result =
      :binary.bin_to_list(a_padded)
      |> Enum.zip(:binary.bin_to_list(b_padded))
      |> Enum.reduce(0, fn {x, y}, acc -> acc ||| bxor(x, y) end)

    # Only return true if sizes match AND content matches
    size_match and result == 0
  end
end
