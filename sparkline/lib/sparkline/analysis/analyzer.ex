defmodule Sparkline.Analysis.Analyzer do
  @moduledoc """
  Core epistemic analysis engine for SPARKLINE.

  IMPORTANT: LITE mode is INTERNAL ONLY - used as baseline validation for CORE.
  External API only exposes CORE and PRO modes.
  """

  alias Sparkline.Analysis.{
    Analysis,
    PlatformAdapter,
    WeakSignalDetector,
    EpistemicFramework,
    ClaudeIntegration,
    CoreContract,
    CoreEngine,
    ContentModeClassifier
  }

  alias Sparkline.Vision

  require Logger

  # 100ms for Lite mode
  @lite_mode_timeout 100

  @doc """
  Analyzes content using the appropriate mode (core/pro/auto).

  NOTE: "lite" mode is no longer publicly accessible. It's used internally by CORE.
  Any "lite" requests are automatically upgraded to "core".
  """
  def analyze(%Analysis{} = analysis) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Auto-upgrade lite to core (lite is internal-only)
      analysis_type =
        if analysis.analysis_type == "lite", do: "core", else: analysis.analysis_type

      result =
        case analysis_type do
          "core" -> analyze_core(analysis)
          "pro" -> analyze_pro(analysis)
          "auto" -> analyze_auto(analysis)
          # Default to core for unknown types
          _ -> analyze_core(analysis)
        end

      processing_time = System.monotonic_time(:millisecond) - start_time

      case result do
        {:ok, analysis_result} ->
          {:ok, Map.put(analysis_result, :processing_time_ms, processing_time)}

        error ->
          error
      end
    catch
      kind, reason ->
        Logger.error("Analysis failed: #{inspect({kind, reason})}")
        {:error, "Analysis failed: #{inspect(reason)}"}
    end
  end

  # Internal use only - not part of public API
  @doc false
  # INTERNAL ONLY: Used as baseline/validation for CORE analysis.
  # Provides deterministic epistemic analysis with <100ms response.
  # This function should NEVER be called directly from external APIs.
  defp analyze_lite_internal(%Analysis{} = analysis) do
    Task.async(fn ->
      # Extract basic features
      features = extract_features(analysis.input_content)

      # Detect weak signals
      weak_signals = WeakSignalDetector.detect(analysis.input_content, features)

      # Apply epistemic framework
      epistemic_result = EpistemicFramework.evaluate_lite(features, weak_signals)

      # Generate platform-specific recommendations
      platform_recommendations =
        case analysis.input_metadata["platform"] do
          nil -> %{}
          platform -> PlatformAdapter.adapt(platform, epistemic_result, analysis.input_content)
        end

      # Build final result
      %{
        mode: "lite",
        features: features,
        weak_signals: weak_signals,
        epistemic: epistemic_result,
        recommendations: platform_recommendations,
        confidence_score: epistemic_result.confidence,
        top_reasons: Enum.take(epistemic_result.evidence, 3)
      }
    end)
    |> Task.await(@lite_mode_timeout)
    |> wrap_result()
  rescue
    _ ->
      # Timeout or error, return basic analysis
      {:ok,
       %{
         mode: "lite",
         error: "Analysis timeout",
         fallback: true,
         confidence_score: 0.3,
         top_reasons: ["Content analyzed with basic heuristics"]
       }}
  end

  @doc """
  Core mode: Deterministic advanced analysis with Monte Carlo simulations.
  Internally uses LITE as a baseline for epistemic validation.
  """
  def analyze_core(%Analysis{} = analysis) do
    # Determine content mode early for proper scoring strategy
    {:ok, content_mode} = ContentModeClassifier.classify(%{
      has_image: analysis.input_type in ["image", "combined"],
      input_type: analysis.input_type,
      input_content: analysis.input_content,
      input_metadata: analysis.input_metadata
    })

    # Check if vision analysis is needed
    vision_result =
      if analysis.input_type in ["image", "combined"] and analysis.input_metadata["image_url"] do
        try do
          # Run vision analysis with base epistemic confidence from text
          base_confidence = if analysis.input_content, do: 0.65, else: 0.5

          # Fix: Properly resolve :auto provider based on API key availability
          vision_provider =
            case analysis.input_metadata["vision_provider"] do
              "anthropic" -> :anthropic
              "openai" -> :openai
              "auto" -> determine_best_vision_provider()
              nil -> determine_best_vision_provider()
              _ -> determine_best_vision_provider()
            end

          Vision.Analyzer.analyze(
            analysis.input_metadata["image_url"],
            base_epistemic_confidence: base_confidence,
            caption: analysis.input_metadata["vision_caption"],
            platform: analysis.input_metadata["platform"],
            provider: vision_provider
          )
        rescue
          e ->
            Logger.warning("Vision analysis failed: #{Exception.message(e)}")
            {:error, {:vision_failed, Exception.message(e)}}
        end
      else
        nil
      end

    # Determine vision status for scoring strategy
    vision_status = case vision_result do
      {:ok, _} -> :ok
      {:error, {:vision_failed, reason}} ->
        cond do
          String.contains?(reason, ["unavailable", "not available"]) -> :provider_unavailable
          String.contains?(reason, "timeout") -> :timeout
          String.contains?(reason, ["key", "authentication", "unauthorized"]) -> :provider_unavailable
          true -> :failed
        end
      _ -> :not_applicable
    end

    # First, run LITE internally as baseline (for validation/sanity check)
    # This is invisible to external users but ensures epistemic discipline
    lite_baseline =
      try do
        analyze_lite_internal(analysis)
      rescue
        _ -> {:ok, %{mode: "lite_baseline", fallback: true}}
      end

    # Build CORE input from analysis
    core_input = %CoreContract.CoreAnalysisInput{
      content: analysis.input_content || "",
      platform: analysis.input_metadata["platform"] || "x",
      analysis_type: "core",
      deterministic_seed: generate_deterministic_seed(analysis),
      target_audience: analysis.input_metadata["target_audience"] || "general",
      content_goal: analysis.input_metadata["content_goal"] || "engagement",
      simulation_iterations: analysis.input_metadata["simulation_iterations"] || 1000,
      counterfactual_depth: analysis.input_metadata["counterfactual_depth"] || 2,
      audience_archetypes: analysis.input_metadata["audience_archetypes"] || [],
      platform_priorities: analysis.input_metadata["platform_priorities"] || %{},
      time_constraints: analysis.input_metadata["time_constraints"] || %{},
      workspace_id: analysis.workspace_id,
      input_metadata: analysis.input_metadata
    }

    # Validate input
    case CoreContract.validate_input(Map.from_struct(core_input)) do
      {:ok, validated_input} ->
        # Extract features (reuse from LITE baseline)
        # Wave 4 fix: Include content and platform for epistemic checks
        features = extract_features(analysis.input_content)
        |> Map.put(:content, analysis.input_content || "")
        |> Map.put(:platform, get_in(analysis.input_metadata, ["platform"]) || "unknown")

        # Detect weak signals
        weak_signals = WeakSignalDetector.detect(analysis.input_content, features)

        # Get scoring strategy based on content mode and vision status
        scoring_strategy = ContentModeClassifier.get_scoring_strategy(content_mode, vision_status)

        # Run CORE engine with timeout
        task =
          Task.async(fn ->
            result = CoreEngine.analyze(validated_input, features, weak_signals)

            # Add content mode and vision status to result
            result = result
            |> Map.put(:content_mode, content_mode)
            |> Map.put(:vision_status, vision_status)

            # Add vision analysis results if present
            result =
              case vision_result do
                {:ok, vision_data} when is_map(vision_data) ->
                  result
                  |> Map.put(:vision_analysis, vision_data)
                  |> Map.put(:has_vision, true)
                  |> update_confidence_with_vision(vision_data, scoring_strategy)

                {:error, {:vision_failed, reason}} ->
                  # CRITICAL FIX: Preserve image context even when vision fails
                  # Do NOT degrade to text-only for image-first content
                  result
                  |> Map.put(:vision_analysis, %{
                    status: vision_status,
                    reason: reason,
                    has_image: true,
                    content_mode: content_mode,
                    fallback_mode: if(content_mode == :image_first, do: :image_aware, else: :text_only),
                    degradation_reason: categorize_vision_failure(reason)
                  })
                  |> Map.put(:has_vision, false)
                  |> Map.put(:has_image, true)  # PRESERVE image presence
                  |> apply_vision_failure_scoring(content_mode, scoring_strategy)
                  |> Map.update(:epistemic_warnings, [], fn warnings ->
                    if content_mode == :image_first do
                      ["Vision unavailable for image content: #{reason} (image-aware scoring applied)" | warnings]
                    else
                      ["Vision analysis unavailable: #{reason}" | warnings]
                    end
                  end)

                _ ->
                  result
              end

            # Optionally enhance CORE result with LITE baseline validation
            # (This is internal cross-validation, not exposed externally)
            case lite_baseline do
              {:ok, lite_data} when is_map(lite_data) ->
                Map.put(
                  result,
                  :_internal_baseline_confidence,
                  lite_data[:confidence_score] || 0.3
                )

              _ ->
                result
            end
          end)

        try do
          # 8 second timeout for CORE mode
          result = Task.await(task, 8000)
          {:ok, result}
        catch
          :exit, {:timeout, _} ->
            {:error, "CORE analysis timeout (8s limit)"}
        end

      {:error, validation_errors} ->
        {:error, "Invalid CORE input: #{inspect(validation_errors)}"}
    end
  rescue
    error ->
      Logger.error("CORE analysis failed: #{Exception.message(error)}")
      # Return minimal CORE-mode error response (no fallback to LITE)
      {:error, "CORE analysis failed - please retry"}
  end

  @doc """
  Pro mode: AI-powered analysis with Claude integration.
  """
  def analyze_pro(%Analysis{} = analysis) do
    # Try Claude first, fallback to Lite on failure
    case ClaudeIntegration.analyze(analysis) do
      {:ok, claude_result} ->
        # Enhance with epistemic framework
        features = extract_features(analysis.input_content)
        weak_signals = WeakSignalDetector.detect(analysis.input_content, features)
        epistemic_result = EpistemicFramework.evaluate_pro(features, weak_signals, claude_result)

        # Get platform-specific adaptations
        platform_recommendations =
          case analysis.input_metadata["platform"] do
            nil ->
              %{}

            platform ->
              PlatformAdapter.adapt(platform, epistemic_result, analysis.input_content)
          end

        {:ok,
         %{
           mode: "pro",
           ai_insights: claude_result,
           features: features,
           weak_signals: weak_signals,
           epistemic: epistemic_result,
           recommendations: platform_recommendations,
           confidence_score: epistemic_result.confidence,
           top_reasons: epistemic_result.top_evidence
         }}

      {:error, _reason} ->
        # Fallback to CORE mode (LITE is internal-only)
        Logger.warning("Claude integration failed, falling back to CORE mode")
        analyze_core(analysis)
    end
  end

  @doc """
  Auto mode: Selects optimal mode based on content characteristics.
  LITE is no longer available - uses CORE as minimum baseline.
  """
  def analyze_auto(%Analysis{} = analysis) do
    content_length = String.length(analysis.input_content || "")
    has_image = analysis.input_type in ["image", "combined"]

    # Decision logic for mode selection
    cond do
      # Use Pro for complex content or vision
      content_length > 500 or has_image ->
        analyze_pro(analysis)

      # Use CORE for simple text (LITE is internal-only)
      true ->
        analyze_core(analysis)
    end
  end

  # Private helper functions

  defp extract_features(nil), do: %{}

  defp extract_features(content) do
    %{
      length: String.length(content),
      word_count: length(String.split(content)),
      sentences: length(String.split(content, ~r/[.!?]/)),
      hashtags: extract_hashtags(content),
      mentions: extract_mentions(content),
      urls: extract_urls(content),
      emojis: extract_emojis(content),
      sentiment_indicators: extract_sentiment_indicators(content),
      engagement_triggers: detect_engagement_triggers(content)
    }
  end

  defp extract_hashtags(content) do
    ~r/#\w+/
    |> Regex.scan(content)
    |> List.flatten()
  end

  defp extract_mentions(content) do
    ~r/@\w+/
    |> Regex.scan(content)
    |> List.flatten()
  end

  defp extract_urls(content) do
    ~r/https?:\/\/[^\s]+/
    |> Regex.scan(content)
    |> List.flatten()
  end

  defp extract_emojis(content) do
    # Simple emoji detection using codepoint ranges
    content
    |> String.codepoints()
    |> Enum.filter(fn char ->
      case String.to_charlist(char) do
        # Emoticons
        [cp] when cp >= 0x1F600 and cp <= 0x1F64F -> true
        # Misc symbols
        [cp] when cp >= 0x1F300 and cp <= 0x1F5FF -> true
        # Transport
        [cp] when cp >= 0x1F680 and cp <= 0x1F6FF -> true
        # Misc symbols
        [cp] when cp >= 0x2600 and cp <= 0x26FF -> true
        _ -> false
      end
    end)
  end

  defp extract_sentiment_indicators(content) do
    positive_words = ~w(amazing great excellent love awesome fantastic wonderful best)
    negative_words = ~w(terrible awful bad hate worst horrible disappointing poor)

    content_lower = String.downcase(content)

    %{
      positive_count: Enum.count(positive_words, &String.contains?(content_lower, &1)),
      negative_count: Enum.count(negative_words, &String.contains?(content_lower, &1))
    }
  end

  defp detect_engagement_triggers(content) do
    triggers = %{
      # Wave 4 fix: Only trigger on literal '?' to prevent false positives
      question: String.contains?(content, "?"),
      call_to_action:
        Regex.match?(~r/\b(click|tap|swipe|comment|share|follow|subscribe|buy|get)\b/i, content),
      urgency: Regex.match?(~r/\b(now|today|limited|hurry|fast|quick|last chance)\b/i, content),
      social_proof: Regex.match?(~r/\b(everyone|trending|viral|million|thousand)\b/i, content)
    }

    Enum.filter(triggers, fn {_key, value} -> value end)
    |> Enum.map(fn {key, _} -> key end)
  end

  defp wrap_result(result) do
    {:ok, result}
  rescue
    error -> {:error, Exception.message(error)}
  end

  defp generate_deterministic_seed(%Analysis{} = analysis) do
    # Use EpistemicSafety module for consistent deterministic seeding
    alias Sparkline.Core.EpistemicSafety

    EpistemicSafety.generate_deterministic_seed(
      analysis.input_content || "",
      analysis.input_metadata || %{}
    )
  end

  # Merge vision analysis confidence with text analysis confidence
  defp update_confidence_with_vision(result, vision_data, scoring_strategy) do
    # Extract confidence from vision analysis
    vision_confidence = get_in(vision_data, [:confidence]) ||
                       get_in(vision_data, [:confidence, :final_confidence]) ||
                       0.5

    # Get existing confidence from text analysis
    text_confidence = result[:confidence_score] || 0.5

    # Use scoring strategy weights if available
    vision_weight = Map.get(scoring_strategy, :vision_weight, 0.3)
    text_weight = Map.get(scoring_strategy, :text_weight, 0.7)

    # For combined analysis, use weighted average based on content mode
    combined_confidence =
      if result[:input_type] == "combined" do
        text_confidence * text_weight + vision_confidence * vision_weight
      else
        # Pure vision analysis
        vision_confidence
      end

    # Add vision warnings if any
    vision_warnings = get_in(vision_data, [:warnings]) || []
    existing_warnings = result[:epistemic_warnings] || []

    result
    |> Map.put(:confidence_score, Float.round(combined_confidence, 3))
    |> Map.put(:vision_confidence, Float.round(vision_confidence, 3))
    |> Map.put(:epistemic_warnings, existing_warnings ++ vision_warnings)
  end

  # Apply special scoring when vision fails for image content
  defp apply_vision_failure_scoring(result, content_mode, scoring_strategy) do
    case content_mode do
      :image_first ->
        # CRITICAL: Don't penalize image-first content for vision failure
        current_confidence = Map.get(result, :confidence_score, 0.3)
        boost = Map.get(scoring_strategy, :base_confidence_boost, 0.15)
        floor = Map.get(scoring_strategy, :min_confidence_floor, 0.45)

        adjusted_confidence = Enum.max([current_confidence + boost, floor])

        result
        |> Map.put(:confidence_score, Float.round(adjusted_confidence, 3))
        |> Map.put(:scoring_adjustments, %{
          mode: :image_aware,
          boost_applied: boost,
          floor_enforced: floor,
          reason: scoring_strategy.reason
        })
        |> ContentModeClassifier.apply_image_heuristics(content_mode)

      _ ->
        # Text-first or hybrid: standard handling
        result
    end
  end

  # Categorize the type of vision failure for better handling
  defp categorize_vision_failure(reason) when is_binary(reason) do
    cond do
      String.contains?(reason, ["API key", "authentication", "unauthorized"]) ->
        :provider_config_error

      String.contains?(reason, ["timeout", "timed out"]) ->
        :timeout

      String.contains?(reason, ["rate limit", "too many requests"]) ->
        :rate_limit

      String.contains?(reason, ["unavailable", "not available", "service down"]) ->
        :service_unavailable

      String.contains?(reason, ["invalid image", "corrupt", "format"]) ->
        :invalid_image

      true ->
        :internal_error
    end
  end

  defp categorize_vision_failure(_), do: :unknown_error


  # Determines the best available vision provider based on API key availability.
  #
  # Priority:
  # 1. OpenAI (if OPENAI_API_KEY is set)
  # 2. Anthropic (if ANTHROPIC_API_KEY is set)
  # 3. Default to OpenAI (for graceful degradation)
  #
  # This ensures :auto provider resolution works correctly and prevents
  # the {:unsupported_vision_provider, :auto} error.
  defp determine_best_vision_provider do
    openai_key = System.get_env("OPENAI_API_KEY") || Application.get_env(:sparkline, :openai_api_key)
    anthropic_key = System.get_env("ANTHROPIC_API_KEY") || Application.get_env(:sparkline, :anthropic_api_key)

    cond do
      # Prefer OpenAI if available (most stable)
      openai_key && openai_key != "" ->
        Logger.debug("Vision provider auto-resolved to :openai (API key available)")
        :openai

      # Fall back to Anthropic if available
      anthropic_key && anthropic_key != "" ->
        Logger.debug("Vision provider auto-resolved to :anthropic (API key available)")
        :anthropic

      # Default to OpenAI for graceful degradation
      # The provider itself will handle the missing API key error
      true ->
        Logger.debug("Vision provider auto-resolved to :openai (default fallback)")
        :openai
    end
  end
end
