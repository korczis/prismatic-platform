defmodule Sparkline.Analysis.ResponseFormatter do
  @moduledoc """
  Shared response formatter for CORE analysis results.

  This module provides consistent response formatting for both API key
  and JWT authenticated endpoints, ensuring feature parity.

  CONTRACT ENFORCEMENT: All responses are validated against the JWT Golden Contract
  with 27 invariants via ContractEnforcer module.
  """

  alias Sparkline.Analysis.{
    ContractEnforcer,
    CounterfactualSanitizer,
    Decision,
    DecisionLayerV2,
    InterpretationLLM,
    InterpretationLayer,
    LLMJudgeV1
  }

  alias Sparkline.PlatformIntelligence.Builder, as: PlatformIntelligenceBuilder

  require Logger

  @doc """
  Format CORE analysis response with optional LLM interpretation.

  Parameters:
  - analysis_result: The raw analysis result from CORE engine
  - input: The Input struct with request context
  - interpret: Boolean flag to enable LLM interpretation (default: false)
  - opts: Additional options including conn for feature detection
  """
  def format_response(analysis_result, input, interpret \\ false, opts \\ []) do
    # Extract key metrics
    confidence = extract_confidence(analysis_result)
    uncertainty = calculate_uncertainty(analysis_result)
    engagement_score = calculate_engagement_score(analysis_result)

    # Make decision
    decision = make_posting_decision(confidence, uncertainty, analysis_result)
    canonical_decision = Decision.normalize_decision(decision)
    decision_label = Decision.decision_label(canonical_decision)

    # Generate interpretation based on flag
    {interpretation, warnings} =
      generate_interpretation_with_warnings(
        canonical_decision,
        confidence,
        input,
        analysis_result,
        interpret
      )

    # Build response structure FIRST (without extensions)
    response = %{
      meta: build_meta(input, analysis_result, warnings),
      analysis: %{
        score: engagement_score,
        confidence: confidence,
        uncertainty: uncertainty,
        decision: canonical_decision,
        decision_label: decision_label,
        epistemic_status: get_epistemic_status(analysis_result),
        # CANONICAL: decision reasoning
        decision_basis: "content_quality_assessment",
        # CLARITY: Semantic explanation of confidence values
        confidence_semantics: build_confidence_semantics(analysis_result, confidence)
      },
      analysis_traits: extract_analysis_traits(analysis_result),
      interpretation: interpretation,
      platform_intelligence: build_platform_intelligence(analysis_result, input),
      counterfactuals: format_counterfactuals(analysis_result),
      counterfactuals_all: format_all_counterfactuals(analysis_result),
      explanations: build_explanations(analysis_result),
      debug_available: true,
      # Placeholder, will be updated
      extensions: %{}
    }

    # Build extensions with decision_layer if enabled
    # Pass the COMPLETE response (with canonical decision) to build_extensions
    extensions = build_extensions(response, analysis_result, opts)

    # Update response with extensions
    response = Map.put(response, :extensions, extensions)

    # FINAL ASSEMBLY: Add viral detection clarification AFTER platform_intelligence is built
    response = append_viral_detection_clarification(response)

    # counterfactuals_total is already correctly set in build_meta
    # (no need to overwrite it here)

    # CONTRACT ENFORCEMENT: Validate all 27 invariants
    # Convert to string keys for contract validation (contract expects string keys)
    string_key_response = deep_stringify_keys(response)

    case ContractEnforcer.enforce!(string_key_response) do
      {:ok, enforced_response} ->
        # Remove metadata markers from production response
        # Keep them in dev/test for monitoring
        if should_include_debug_info?() do
          # Convert back to atom keys but keep contract metadata
          deep_atomize_keys(enforced_response)
        else
          # Strip contract metadata for production
          enforced_response
          |> Map.drop([
            "__contract_version",
            "__contract_validated",
            "__contract_enforcement",
            "__contract_soft_violations"
          ])
          |> deep_atomize_keys()
        end

      {:error, violations} ->
        # Log violation details for debugging
        Logger.error("Contract enforcement failed: #{inspect(violations)}")

        # In dev/test, return error details
        if should_include_debug_info?() do
          %{
            error: "CONTRACT_VIOLATION",
            details: violations,
            original_response: response
          }
        else
          # In production, return safe fallback
          Logger.error("Falling back to unvalidated response due to contract violation")
          response
        end
    end
  end

  # Helper to convert atom keys to strings recursively
  defp deep_stringify_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), deep_stringify_keys(v)}
      {k, v} -> {k, deep_stringify_keys(v)}
    end)
  end

  defp deep_stringify_keys(list) when is_list(list) do
    Enum.map(list, &deep_stringify_keys/1)
  end

  defp deep_stringify_keys(value), do: value

  # Helper to convert string keys back to atoms recursively
  defp deep_atomize_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_binary(k) ->
        # Keep contract metadata as strings
        if String.starts_with?(k, "__") do
          {k, v}
        else
          # Only atomize known safe keys, keep others as strings
          key =
            case k do
              # Common response keys that are safe to atomize
              "status" -> :status
              "content" -> :content
              "platform" -> :platform
              "timing" -> :timing
              "error" -> :error
              "result" -> :result
              "success" -> :success
              "data" -> :data
              "meta" -> :meta
              "analysis" -> :analysis
              "confidence" -> :confidence
              "extensions" -> :extensions
              "decision_layer" -> :decision_layer
              # Keep everything else as string to avoid atom table exhaustion
              _ -> k
            end

          {key, deep_atomize_keys(v)}
        end

      {k, v} ->
        {k, deep_atomize_keys(v)}
    end)
  end

  defp deep_atomize_keys(list) when is_list(list) do
    Enum.map(list, &deep_atomize_keys/1)
  end

  defp deep_atomize_keys(value), do: value

  # Helper to determine if debug info should be included (release-safe)
  # Avoids Mix.env() which is not available in releases
  # Made public for testability but marked as @doc false
  @doc false
  def should_include_debug_info? do
    # Check multiple indicators for production environment
    cond do
      # Direct production flag (highest priority)
      System.get_env("ENVIRONMENT") == "production" ->
        false

      System.get_env("FLY_APP_NAME") == "sparkline" ->
        false

      # Staging is treated like dev for debug info
      System.get_env("ENVIRONMENT") == "staging" ->
        true

      System.get_env("FLY_APP_NAME") == "sparkline-staging" ->
        true

      # PHX_SERVER indicates release mode, but check if it's staging
      System.get_env("PHX_SERVER") &&
          System.get_env("FLY_APP_NAME") != "sparkline-staging" ->
        false

      # Default to true (dev/test behavior) if no indicators
      true ->
        true
    end
  end

  # Private helper functions

  # SEMANTIC CLARITY: This extracts POSTING DECISION CONFIDENCE
  # - Value of 0.6 means "60% confident this content should be posted"
  # - Used for decision thresholds (e.g., >= 0.7 for "post")
  # - NOT related to trait measurement reliability (trait_confidence)
  defp extract_confidence(%{confidence_score: c}) when is_number(c), do: c
  defp extract_confidence(%{epistemic: %{confidence: c}}) when is_number(c), do: c
  defp extract_confidence(_), do: 0.0

  defp calculate_uncertainty(result) do
    epistemic_uncertainty = get_in(result, [:epistemic_split, :uncertainty_sources]) || []
    weak_signals = get_in(result, [:weak_signals]) || []

    uncertainty = Enum.count(epistemic_uncertainty) * 0.1 + Enum.count(weak_signals) * 0.05
    min(Float.round(uncertainty, 2), 1.0)
  end

  defp calculate_engagement_score(result) do
    # Base scores
    viral_prob = get_in(result, [:distribution_simulation, :viral_probability]) || 0.3
    platform_score = extract_best_platform_score(result)

    # Evidence-gated modalities to reduce compression
    competition_boost = calculate_competition_modality(result)
    recognition_boost = calculate_recognition_modality(result)
    teaching_boost = calculate_teaching_modality(result)

    # Combine with less dampening to reduce 0.45-0.55 compression
    base_score = viral_prob * 0.5 + platform_score * 0.3
    modality_score = (competition_boost + recognition_boost + teaching_boost) * 0.2

    # Apply genericness penalty
    content = get_in(result, [:input, :content]) || ""
    final_score = apply_genericness_penalty(base_score + modality_score, content)

    Float.round(final_score, 2) |> min(1.0) |> max(0.0)
  end

  defp calculate_competition_modality(result) do
    content = get_in(result, [:input, :content]) || ""
    content_lower = String.downcase(content)

    if String.contains?(content_lower, [
         "vs",
         "versus",
         "compared",
         "better than",
         "competition",
         "against"
       ]) do
      0.15
    else
      0.0
    end
  end

  defp calculate_recognition_modality(result) do
    content = get_in(result, [:input, :content]) || ""
    content_lower = String.downcase(content)

    recognition_signals = ["achievement", "award", "recognition", "proud", "success", "milestone"]

    if Enum.any?(recognition_signals, &String.contains?(content_lower, &1)) do
      0.12
    else
      0.0
    end
  end

  defp calculate_teaching_modality(result) do
    content = get_in(result, [:input, :content]) || ""
    content_lower = String.downcase(content)

    teaching_signals = ["how to", "learn", "tip", "guide", "tutorial", "secret", "method"]

    if Enum.any?(teaching_signals, &String.contains?(content_lower, &1)) do
      0.10
    else
      0.0
    end
  end

  defp apply_genericness_penalty(score, content) do
    generic_phrases = [
      "check out",
      "link in bio",
      "don't miss",
      "exciting news",
      "thrilled to announce",
      "amazing opportunity"
    ]

    content_lower = String.downcase(content)

    penalty =
      Enum.reduce(generic_phrases, 0, fn phrase, acc ->
        if String.contains?(content_lower, phrase) do
          acc + 0.02
        else
          acc
        end
      end)

    # Floor at 0.1
    max(score - penalty, 0.1)
  end

  defp extract_best_platform_score(result) do
    platform_scores = get_in(result, [:platform_gates, :platform_scores]) || %{}

    if map_size(platform_scores) > 0 do
      {_platform, score} =
        Enum.max_by(platform_scores, fn {_p, s} -> s end, fn -> {"unknown", 0.5} end)

      Float.round(score, 2)
    else
      0.5
    end
  end

  # ENGINE v1.6.1 LLM JUDGE INTEGRATION - Decision Layer Enhancement
  # - Separate content quality from viral confidence
  # - "OK BUT NOT VIRAL" is valid first-class outcome via revise_content
  # - do_not_post ONLY for: spam, incoherent, policy violation, empty content
  # - LLM Judge provides coherence assessment in 0.30-0.65 confidence range
  defp make_posting_decision(confidence, uncertainty, result) do
    engagement_score = calculate_engagement_score(result)

    # Check for actual content quality issues (spam, incoherent, policy violation, empty)
    has_quality_issues = check_content_quality_issues(result)

    cond do
      # High confidence, low uncertainty, good engagement -> POST
      confidence >= 0.7 and uncertainty <= 0.3 and engagement_score >= 0.6 ->
        "post"

      # ENGINE v1.6.0 CRITICAL FIX: Quality issues = do_not_post
      # ONLY for: spam, incoherent input, policy violation, empty content
      has_quality_issues ->
        "do_not_post"

      # ENGINE v1.6.1 LLM JUDGE: Enhanced coherence check for 0.30-0.65 range
      # Only invoke LLM Judge if feature is enabled and in the target confidence range
      confidence >= 0.30 and confidence <= 0.65 ->
        if llm_judge_enabled?() do
          # Get content from result for coherence check
          content = get_in(result, [:input, :content]) || ""

          # Call LLM Judge for coherence assessment
          case LLMJudgeV1.judge(content) do
            {:ok, %{coherence: coherence}} when coherence in ["coherent", "weak"] ->
              # Coherent or weak content gets revision opportunity
              Logger.debug("LLMJudgeV1: coherence=#{coherence}, decision=revise_content")
              "revise_content"

            {:ok, %{coherence: coherence}} when coherence in ["nonsense", "spam"] ->
              # Nonsense or spam gets rejected
              Logger.debug("LLMJudgeV1: coherence=#{coherence}, decision=do_not_post")
              "do_not_post"

            {:error, reason} ->
              # Fallback to original logic on LLM failure
              Logger.debug("LLMJudgeV1 failed: #{inspect(reason)}, using fallback")
              if confidence >= 0.2, do: "revise_content", else: "do_not_post"
          end
        else
          # Original v1.6.0 logic when LLM Judge disabled
          if confidence >= 0.2, do: "revise_content", else: "do_not_post"
        end

      # BEHAVIORAL FIX: Coherent content with low viral confidence -> REVISE
      # This is the "OK BUT NOT VIRAL" path - readable, argumentative, insightful content
      # that doesn't have viral potential gets revise_content, NOT do_not_post
      confidence >= 0.2 ->
        "revise_content"

      # Extremely low confidence AND no coherent content signal -> do_not_post
      true ->
        "do_not_post"
    end
  end

  # ENGINE v1.6.0 FINAL: Check for actual content quality issues
  # Returns true ONLY for: spam, incoherent, policy violation, empty content
  # Returns false for: readable, argumentative, insightful content (even if not viral)
  defp check_content_quality_issues(result) do
    cond do
      # SPAM detection
      get_in(result, [:quality_flags, :spam]) == true ->
        true

      get_in(result, [:quality_flags, :harmful_content]) == true ->
        true

      # POLICY VIOLATION
      get_in(result, [:quality_flags, :policy_violation]) == true ->
        true

      # INCOHERENT INPUT (truly unreadable, not just low quality)
      get_in(result, [:quality_metrics, :coherence_score]) &&
          get_in(result, [:quality_metrics, :coherence_score]) < 0.2 ->
        true

      # EMPTY CONTENT (no meaningful text)
      get_in(result, [:content_metrics, :word_count]) &&
          get_in(result, [:content_metrics, :word_count]) < 3 ->
        true

      # DEFAULT: No quality issues - content is coherent and readable
      # Even if not viral, readable content should get revise_content, not do_not_post
      true ->
        false
    end
  end

  defp get_epistemic_status(result) do
    status = get_in(result, [:epistemic_metadata, :epistemic_status]) || :moderate_confidence

    case status do
      :insufficient_signal -> "insufficient_signal"
      :low_confidence -> "low_confidence"
      :moderate_confidence -> "moderate_confidence"
      :high_confidence -> "high_confidence"
      other when is_binary(other) -> other
      _ -> "moderate_confidence"
    end
  end

  defp generate_interpretation_with_warnings(decision, confidence, input, result, interpret) do
    initial_warnings = collect_warnings(result, input)

    {interpretation, final_warnings} =
      if interpret do
        # Try LLM interpretation
        core_analysis = %{
          decision: decision,
          confidence: confidence,
          score: calculate_engagement_score(result),
          platform_intelligence: build_platform_intelligence(result, input),
          counterfactuals: format_counterfactuals(result),
          diagnostics: %{
            weak_signals: Map.get(result, :weak_signals, []),
            failure_reasons: Map.get(result, :failure_reasons, [])
          }
        }

        case InterpretationLLM.interpret(core_analysis) do
          {:ok, llm_interpretation} ->
            # Add warning for LLM success case (Variant B implementation)
            llm_success_warning = %{
              code: "interpretation_llm_used",
              message: "LLM interpretation was used for this response",
              details: %{provider: "anthropic"}
            }

            {llm_interpretation, initial_warnings ++ [llm_success_warning]}

          {:error, reason} ->
            Logger.debug("LLM interpretation failed: #{inspect(reason)}, using fallback")

            warning = %{
              code: "interpretation_fallback",
              message: "LLM interpretation unavailable, using template-based fallback",
              details: %{reason: format_llm_error_reason(reason)}
            }

            fallback = generate_template_interpretation(decision, confidence, input, result)
            {fallback, initial_warnings ++ [warning]}
        end
      else
        # Use template interpretation
        fallback = generate_template_interpretation(decision, confidence, input, result)
        {fallback, initial_warnings}
      end

    {interpretation, final_warnings}
  end

  defp generate_template_interpretation(decision, confidence, input, result) do
    decision_atom =
      case decision do
        "post" -> :approve
        "revise_content" -> :review
        "do_not_post" -> :reject
        _ -> :review
      end

    # Extract failure reasons from the analysis result
    # Map weak signals and other indicators to failure reason codes
    failure_reasons = extract_template_failure_reasons(decision_atom, result)

    # Safely convert platform to atom - only allow known platforms
    platform_atom =
      case input.platform do
        "x" -> :x
        "linkedin" -> :linkedin
        "instagram" -> :instagram
        "tiktok" -> :tiktok
        "facebook" -> :facebook
        # Deprecated, maps to facebook
        "threads" -> :facebook
        "fb" -> :facebook
        # Safe fallback to x (Twitter) for unknown platforms
        _ -> :x
      end

    interpretation_input = %{
      decision: decision_atom,
      confidence: confidence,
      platform: platform_atom,
      failure_reasons: failure_reasons
    }

    # InterpretationLayer returns a map, convert to string for contract
    template_result = InterpretationLayer.interpret(interpretation_input)

    # Return the interpretation map directly (no conversion needed)
    template_result
  end

  # Extract failure reasons based on decision and analysis results
  defp extract_template_failure_reasons(:approve, _result), do: []

  defp extract_template_failure_reasons(decision, result) when decision in [:review, :reject] do
    reasons = []

    # Check for weak engagement signals
    weak_signals = Map.get(result, :weak_signals, [])

    reasons =
      if Enum.any?(weak_signals) do
        reasons ++ [%{code: :engagement_trigger_absent, confidence: 0.7}]
      else
        reasons
      end

    # Check for low viral probability
    viral_prob = get_in(result, [:distribution_simulation, :viral_probability])

    reasons =
      if viral_prob && viral_prob < 0.3 do
        reasons ++ [%{code: :low_social_signal_density, confidence: 0.8}]
      else
        reasons
      end

    # Check epistemic status for content issues
    epistemic_status = get_in(result, [:epistemic_metadata, :epistemic_status])

    reasons =
      if epistemic_status == :insufficient_signal do
        reasons ++ [%{code: :content_closed, confidence: 0.6}]
      else
        reasons
      end

    # If no specific reasons found but decision is not approve, add a generic one
    if Enum.empty?(reasons) do
      [%{code: :weak_opening_hook, confidence: 0.5}]
    else
      reasons
    end
  end

  defp format_llm_error_reason(:api_key_missing), do: "API key not configured"
  defp format_llm_error_reason(:timeout), do: "Request timeout"
  defp format_llm_error_reason({:api_error, status}), do: "API error (status #{status})"
  defp format_llm_error_reason(reason) when is_atom(reason), do: to_string(reason)
  defp format_llm_error_reason(_), do: "unknown_error"

  defp build_confidence_semantics(analysis_result, analysis_confidence) do
    # FIX: Extract virality/trait confidence from multiple possible paths
    # The trait confidence can be in different locations depending on the analysis path
    trait_confidence =
      case analysis_result do
        # Direct path (rare)
        %{virality_scores: %{confidence: c}} when is_number(c) -> c
        %{virality_scores: %{"confidence" => c}} when is_number(c) -> c
        # Common path: Inside trait_analysis
        %{trait_analysis: %{virality_scores: %{confidence: c}}} when is_number(c) -> c
        %{trait_analysis: %{virality_scores: %{"confidence" => c}}} when is_number(c) -> c
        # Alternative: Check result_scores if present
        %{result_scores: %{virality: %{confidence: c}}} when is_number(c) -> c
        %{result_scores: %{"virality" => %{"confidence" => c}}} when is_number(c) -> c
        _ -> nil
      end

    %{
      analysis_confidence: %{
        value: Float.round(analysis_confidence, 3),
        meaning: "Posting decision confidence (0=don't post, 1=definitely post)",
        usage: "Use this for posting threshold decisions (e.g., post if >= 0.7)",
        source: "epistemic_framework"
      },
      trait_confidence:
        if trait_confidence do
          %{
            value: Float.round(trait_confidence, 3),
            meaning: "Trait detection reliability (0=uncertain, 1=highly reliable)",
            usage: "Indicates measurement quality, not virality potential",
            source: "virality_scorer"
          }
        else
          %{
            value: nil,
            meaning: "Trait detection not performed",
            usage: "Not applicable for this analysis",
            source: "virality_scorer"
          }
        end,
      clarification:
        "These are distinct metrics: analysis_confidence drives posting decisions, trait_confidence indicates measurement reliability"
    }
  end

  defp build_meta(input, result, warnings) do
    vision_meta = build_vision_metadata(input, result)

    # TRUTH ENFORCEMENT: Report EXACT count - no fabrication
    scenarios = get_in(result, [:counterfactuals, :scenarios]) || []
    counterfactuals_total = Enum.count(scenarios)

    %{
      engine_version: "1.6.1",
      request_id: input.request_id,
      deterministic: true,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      processing_time_ms: Map.get(result, :processing_time_ms, 0),
      deterministic_seed: Map.get(result, :deterministic_seed),
      input_type: fix_input_type(input, vision_meta),
      vision_analyzed: Map.get(vision_meta, :analyzed, false),
      vision: vision_meta,
      warnings: warnings,
      counterfactuals_total: counterfactuals_total,
      # DEPLOYMENT FINGERPRINTING: Automatic evidence-based tracking
      build_sha:
        System.get_env("BUILD_SHA") || System.get_env("FLY_IMAGE_REF") ||
          Application.get_env(:sparkline, :build_sha) || get_git_sha(),
      build_time_utc:
        System.get_env("BUILD_TIME") || System.get_env("FLY_DEPLOY_TIME") || build_time_fallback(),
      release_id: System.get_env("FLY_ALLOC_ID") || System.get_env("FLY_RELEASE_VERSION"),
      app_name: System.get_env("FLY_APP_NAME") || "sparkline-staging",
      env: determine_environment()
    }
  end

  # Helper to determine the current environment from various signals
  defp determine_environment do
    cond do
      System.get_env("FLY_APP_NAME") == "sparkline-staging" -> "staging"
      System.get_env("FLY_APP_NAME") == "sparkline" -> "production"
      System.get_env("MIX_ENV") == "prod" -> "production"
      System.get_env("MIX_ENV") == "dev" -> "development"
      System.get_env("MIX_ENV") == "test" -> "test"
      true -> "unknown"
    end
  end

  # Helper to generate build time if not available
  # Get git SHA from current repository
  defp get_git_sha do
    case System.cmd("git", ["rev-parse", "HEAD"], stderr_to_stdout: true) do
      {sha, 0} -> String.trim(sha)
      _ -> "unknown"
    end
  end

  defp build_time_fallback do
    # Try to get application start time as a fallback
    case :application.get_key(:sparkline, :vsn) do
      {:ok, _vsn} ->
        # If we can get the app version, use current time on first boot
        # This will be stable for the lifetime of the process
        case Process.get(:build_time_cached) do
          nil ->
            timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
            Process.put(:build_time_cached, timestamp)
            timestamp

          cached ->
            cached
        end

      _ ->
        nil
    end
  end

  defp build_vision_metadata(input, result) do
    case input.input_type do
      :text ->
        %{
          status: "skipped",
          provider: nil,
          duration_ms: nil,
          confidence: nil
        }

      _ ->
        # Try to get vision metadata from result first (populated by Analyzer), then fall back to input
        vision_status =
          get_in(result, [:input_metadata, "vision_status"]) ||
            get_in(input.input_metadata, ["vision_status"]) || "skipped"

        vision_duration =
          get_in(result, [:input_metadata, "vision_duration_ms"]) ||
            get_in(input.input_metadata, ["vision_duration_ms"])

        vision_analyzed =
          get_in(result, [:input_metadata, "vision_analyzed"]) ||
            get_in(input.input_metadata, ["vision_analyzed"]) || false

        vision_provider =
          get_in(result, [:input_metadata, "vision_provider"]) ||
            get_in(input.input_metadata, ["vision_provider"]) ||
            if vision_status == "success", do: "anthropic", else: nil

        rejection_reason =
          get_in(result, [:input_metadata, "rejection_reason"]) ||
            get_in(input.input_metadata, ["rejection_reason"])

        base_metadata = %{
          status: vision_status,
          provider: vision_provider,
          duration_ms: vision_duration,
          confidence: extract_vision_confidence(input, result),
          analyzed: vision_analyzed
        }

        # Add rejection_reason only if present
        if rejection_reason do
          Map.put(base_metadata, :rejection_reason, rejection_reason)
        else
          base_metadata
        end
    end
  end

  defp extract_vision_confidence(input, result) do
    # Try result first, then input
    vision_results =
      get_in(result, [:input_metadata, "vision_results"]) ||
        Map.get(input.input_metadata, "vision_results")

    case vision_results do
      nil ->
        nil

      vision_results when is_map(vision_results) ->
        # CRITICAL: Rich confidence objects are FLATTENED to FLOAT for API stability
        # VisionAnalyzer produces: %{final: 0.7, base: 0.8, adjustments: [...], provenance: "..."}
        # API contract requires: simple FLOAT (0.0-1.0) in meta.vision.confidence
        # This extraction ensures rich internal objects never leak to public API
        case Map.get(vision_results, :confidence) do
          %{final: final} when is_number(final) -> final
          conf when is_number(conf) -> conf
          _ -> nil
        end

      _ ->
        nil
    end
  end

  # STEP 4: GOLDEN INPUT TYPE ENUM RESTRICTION
  # Returns the correct input type based on actual analysis performed
  defp fix_input_type(input, vision_meta) do
    vision_analyzed = Map.get(vision_meta, :analyzed, false)

    # Return the actual input type based on what was analyzed
    case {input.input_type, vision_analyzed} do
      {:text, _} -> "text"
      {:image, true} -> "image"
      {:image, false} -> "image_degraded"
      {:combined, true} -> "combined"
      {:combined, false} -> "text_with_rejected_image"
      {type, _} -> to_string(type)
    end
  end

  defp collect_warnings(result, input) do
    warnings = []

    # Vision failure warning
    warnings =
      if get_in(input.input_metadata, ["vision_status"]) == "failed" do
        warnings ++
          [
            %{
              code: "vision_failed",
              message: "Vision analysis failed, proceeding with text-only analysis",
              details: %{error: get_in(input.input_metadata, ["vision_error"])}
            }
          ]
      else
        warnings
      end

    # Low confidence warning
    confidence = extract_confidence(result)

    if confidence < 0.5 do
      warnings ++
        [
          %{
            code: "low_confidence",
            message: "Analysis confidence is below threshold",
            details: %{confidence: confidence, threshold: 0.5}
          }
        ]
    else
      warnings
    end
  end

  defp extract_analysis_traits(result) do
    case Map.get(result, :trait_analysis) do
      nil ->
        nil

      trait_analysis ->
        virality_scores = Map.get(trait_analysis, :virality_scores, %{})
        trait_profile = Map.get(trait_analysis, :trait_profile, %{})

        # Debug logging
        if virality_scores != %{} do
          Logger.debug("Found virality_scores: #{inspect(virality_scores, limit: :infinity)}")
        else
          Logger.debug(
            "No virality_scores found in trait_analysis: #{inspect(Map.keys(trait_analysis))}"
          )
        end

        # GOLDEN STRUCTURE RESTORATION
        %{
          status: Map.get(trait_analysis, :status, "complete"),
          method: Map.get(trait_analysis, :method, "direct_trait_scoring"),
          insights: extract_insights_from_analysis(trait_analysis, virality_scores),
          # Full trait profile as-is
          trait_profile: trait_profile,
          # Full virality scores as-is
          virality_scores: virality_scores
        }
    end
  end

  defp extract_insights_from_analysis(trait_analysis, virality_scores) do
    insights = Map.get(trait_analysis, :insights, [])

    # Generate insights if not provided
    if Enum.empty?(insights) do
      viral_potential = Map.get(virality_scores, :viral_potential, 0)
      dominant_category = Map.get(virality_scores, :dominant_category)

      base_insights = []

      base_insights =
        if viral_potential > 0.7 do
          ["HIGH viral potential - strong engagement indicators" | base_insights]
        else
          if viral_potential > 0.4 do
            ["MODERATE viral potential - content has good shareability factors" | base_insights]
          else
            ["LOW viral potential - limited engagement indicators" | base_insights]
          end
        end

      if dominant_category do
        ["Top viral driver: #{dominant_category}" | base_insights]
      else
        base_insights
      end
    else
      insights
    end
  end

  defp build_platform_intelligence(result, input) do
    params = %{
      platform: input.platform,
      timing: input.timing
    }

    PlatformIntelligenceBuilder.build(result, params)
  end

  defp format_counterfactuals(result) do
    scenarios = get_in(result, [:counterfactuals, :scenarios]) || []

    # Format all scenarios with consistent structure
    # TRUTH ENFORCEMENT: Return ONLY real counterfactuals - NO PADDING
    formatted =
      scenarios
      |> Enum.with_index()
      |> Enum.map(fn {scenario, index} ->
        change = scenario[:modification_type] || scenario[:description] || "unknown_change"

        %{
          change: change,
          delta: Float.round(Map.get(scenario, :predicted_improvement, 0), 2),
          explanation: generate_counterfactual_explanation(scenario),
          confidence: Float.round(Map.get(scenario, :confidence, 0.7), 2),
          signal_key:
            "counterfactual.#{change |> String.replace(" ", "_") |> String.downcase()}.#{index}"
        }
      end)

    # SANITIZE: Remove percentage claims and psychometric language
    CounterfactualSanitizer.sanitize_all(formatted)
  end

  defp format_all_counterfactuals(result) do
    scenarios = get_in(result, [:counterfactuals, :scenarios]) || []

    # Format all scenarios with consistent structure
    # TRUTH ENFORCEMENT: Return ONLY real counterfactuals - NO PADDING
    formatted =
      scenarios
      |> Enum.with_index()
      |> Enum.map(fn {scenario, index} ->
        change = scenario[:modification_type] || scenario[:description] || "unknown_change"

        %{
          change: change,
          delta: Float.round(Map.get(scenario, :predicted_improvement, 0), 2),
          explanation: generate_counterfactual_explanation(scenario),
          confidence: Float.round(Map.get(scenario, :confidence, 0.7), 2),
          signal_key:
            "counterfactual.#{change |> String.replace(" ", "_") |> String.downcase()}.#{index}"
        }
      end)

    # SANITIZE: Remove percentage claims and psychometric language
    CounterfactualSanitizer.sanitize_all(formatted)
  end

  defp generate_counterfactual_explanation(scenario) do
    changes = Map.get(scenario, :specific_changes, [])
    improvement = Map.get(scenario, :predicted_improvement, 0)
    improvement_pct = Float.round(improvement * 100, 1)

    if Enum.any?(changes) do
      "#{List.first(changes)} could improve engagement by #{improvement_pct}%"
    else
      "This modification shows #{improvement_pct}% potential improvement"
    end
  end

  defp build_explanations(result) do
    %{
      why: generate_why_explanations(result),
      assumptions: list_assumptions(result),
      limits: list_epistemic_limits(result)
    }
  end

  defp generate_why_explanations(result) do
    reasons = []

    # Use viral potential from trait_analysis (same source as analysis_traits.virality_scores)
    viral_prob =
      get_in(result, [:trait_analysis, :virality_scores, :viral_potential]) ||
        get_in(result, [:distribution_simulation, :viral_probability]) || 0

    reasons =
      if viral_prob > 0.3 do
        reasons ++ ["Content has #{Float.round(viral_prob * 100, 1)}% viral potential"]
      else
        reasons ++ ["Limited viral potential (#{Float.round(viral_prob * 100, 1)}%)"]
      end

    # Add clarifying sentence about viral_potential_detected if platform_gates summary exists
    viral_detected = get_in(result, [:platform_gates, :summary, :viral_potential_detected])
    # Fixed threshold from platform_gates.ex:267
    detection_threshold = 0.1

    reasons =
      if viral_detected != nil do
        detection_status = if viral_detected, do: "true", else: "false"
        threshold_percent = Float.round(detection_threshold * 100, 1)

        reason_text =
          "Viral detection: #{detection_status} (gate threshold: #{threshold_percent}%) — detection is gate-based and only turns true when a platform gate exceeds its threshold; viral potential is a separate continuous score."

        reasons ++ [reason_text]
      else
        reasons
      end

    # Platform optimization
    primary_platform = get_in(result, [:platform_gates, :primary_platform])

    if primary_platform do
      reasons ++ ["Content optimized for #{primary_platform}"]
    else
      reasons
    end
  end

  defp list_assumptions(_result) do
    [
      "Target audience is general",
      "Content goal is engagement",
      "Platform algorithms favor engagement",
      "Historical patterns predict future performance"
    ]
  end

  defp list_epistemic_limits(result) do
    limits = [
      "Cannot predict external events impact",
      "Limited to textual analysis"
    ]

    # Add confidence-based limits
    confidence = extract_confidence(result)

    if confidence < 0.6 do
      limits ++ ["Low confidence limits prediction accuracy"]
    else
      limits
    end
  end

  # Add viral detection clarification to explanations.why AFTER platform_intelligence is built
  defp append_viral_detection_clarification(response) do
    # Extract platform intelligence decision gates summary
    # Handle both atom and string keys since PlatformIntelligenceBuilder returns strings
    platform_intel = Map.get(response, :platform_intelligence)

    decision_gates_summary =
      if is_map(platform_intel) do
        Map.get(platform_intel, "decision_gates_summary") ||
          Map.get(platform_intel, :decision_gates_summary)
      else
        nil
      end

    if decision_gates_summary do
      # Handle both string and atom keys
      viral_detected =
        Map.get(decision_gates_summary, "viral_potential_detected") ||
          Map.get(decision_gates_summary, :viral_potential_detected)

      viral_threshold =
        Map.get(decision_gates_summary, "viral_detection_threshold") ||
          Map.get(decision_gates_summary, :viral_detection_threshold) || 0.1

      # Check if clarification already exists to avoid duplicates
      existing_explanations = get_in(response, [:explanations, :why]) || []

      clarification_exists =
        Enum.any?(existing_explanations, &String.contains?(&1, "Viral detection:"))

      if not clarification_exists do
        # Build clarification line with canonical wording
        detection_status = if viral_detected, do: "true", else: "false"
        threshold_percent = Float.round(viral_threshold * 100, 1)

        clarification =
          "Viral detection: #{detection_status} (gate threshold: #{threshold_percent}%) — detection is gate-based and only turns true when a platform gate exceeds its threshold; viral potential is a separate continuous score."

        # Append to explanations.why
        updated_explanations = existing_explanations ++ [clarification]

        # Update response with new explanations
        put_in(response, [:explanations, :why], updated_explanations)
      else
        response
      end
    else
      response
    end
  end

  # Check if LLM Judge v1.6.1 is enabled
  defp llm_judge_enabled? do
    Application.get_env(:sparkline, :llm_judge_enabled, false) ||
      System.get_env("LLM_JUDGE_V1") == "1"
  end

  # Build extensions map with decision_layer if enabled
  defp build_extensions(formatted_response, _original_analysis_result, opts) do
    conn = Keyword.get(opts, :conn)
    enable_decision_layer = Keyword.get(opts, :enable_decision_layer, false)

    # Check if DecisionLayerV2 should be enabled
    decision_layer_enabled =
      cond do
        # Explicit enable flag (for async processing)
        enable_decision_layer ->
          true

        # No conn provided - check environment
        is_nil(conn) ->
          # Check for staging environment or env variable
          Application.get_env(:sparkline, :is_staging, false) ||
            System.get_env("DECISION_LAYER_V2") == "1"

        # Conn provided - use DecisionLayerV2.enabled? logic
        true ->
          DecisionLayerV2.enabled?(conn)
      end

    if decision_layer_enabled do
      # Generate decision layer interpretation
      # Pass FORMATTED response (with canonical decision) to DecisionLayerV2
      decision_layer_data = DecisionLayerV2.interpret(formatted_response)

      %{
        decision_layer: decision_layer_data
      }
    else
      # Return empty extensions when not enabled
      %{}
    end
  end
end
