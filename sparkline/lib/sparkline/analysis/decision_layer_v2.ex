defmodule Sparkline.Analysis.DecisionLayerV2 do
  @moduledoc """
  Decision Layer V2 - Enhanced interpretation layer for staging deployment.

  This module provides structured interpretation of analysis results without
  modifying any engine fields. It's designed to be:
  - Completely deterministic (no LLM calls)
  - Safe and reversible (additive only)
  - Feature-flagged for controlled rollout

  ## Output Structure
  Returns a map with:
  - version: "v2"
  - interpretation: Structured decision guidance

  ## Feature Flag Control
  Activated when ANY of these conditions are met:
  1. Request header: X-Decision-Layer: v2
  2. Environment variable: DECISION_LAYER_V2=1
  3. Default: OFF
  """

  require Logger

  @version "v2"

  @doc """
  Checks if Decision Layer V2 is enabled based on feature flags.

  Priority order (STAGING DEFAULT-ON):
  1. Explicit disable: X-Decision-Layer: off OR ?decision_layer=off (highest priority)
  2. Explicit enable: X-Decision-Layer: v2
  3. Staging environment: DEFAULT ON (unless explicitly disabled)
  4. Production environment: DEFAULT OFF (unless explicitly enabled)
  5. Environment variable fallback: DECISION_LAYER_V2=1
  """
  @spec enabled?(Plug.Conn.t()) :: boolean()
  def enabled?(conn) do
    # Detect staging environment
    staging? = Application.get_env(:sparkline, :is_staging, false)

    # Check explicit disable (highest priority) - both header and query param
    explicitly_disabled =
      Plug.Conn.get_req_header(conn, "x-decision-layer") == ["off"] ||
        conn.params["decision_layer"] == "off"

    # Check explicit enable
    explicitly_enabled =
      Plug.Conn.get_req_header(conn, "x-decision-layer") == ["v2"]

    # Environment variable fallback
    env_enabled = System.get_env("DECISION_LAYER_V2") == "1"

    # Determine final decision with logging
    enabled =
      cond do
        explicitly_disabled ->
          Logger.info(
            "DECISION_LAYER_V2_EXPLICITLY_DISABLED request_id=#{conn.assigns[:request_id]} reason=header_or_query staging=#{staging?}"
          )

          false

        explicitly_enabled ->
          Logger.info(
            "DECISION_LAYER_V2_EXPLICITLY_ENABLED request_id=#{conn.assigns[:request_id]} reason=header staging=#{staging?}"
          )

          true

        staging? ->
          Logger.info(
            "DECISION_LAYER_V2_DEFAULT_ON request_id=#{conn.assigns[:request_id]} staging=true"
          )

          # DEFAULT ON for staging
          true

        env_enabled ->
          Logger.debug(
            "DECISION_LAYER_V2_ENV_ENABLED request_id=#{conn.assigns[:request_id]} staging=false"
          )

          true

        true ->
          Logger.debug(
            "DECISION_LAYER_V2_DEFAULT_OFF request_id=#{conn.assigns[:request_id]} staging=false"
          )

          # DEFAULT OFF for production
          false
      end

    enabled
  end

  @doc """
  Interprets analysis results into actionable decision guidance.

  This is a pure function that transforms engine output into structured
  interpretation without any side effects or external calls.

  Returns the complete decision_layer structure for injection into response.
  """
  @spec interpret(map()) :: map()
  def interpret(analysis_result) when is_map(analysis_result) do
    # CANONICAL SUPREMACY: Extract canonical decision FIRST
    canonical_decision =
      get_in(analysis_result, ["analysis", "decision"]) ||
        get_in(analysis_result, [:analysis, :decision])

    # Extract core metrics
    viral_potential = extract_viral_potential(analysis_result)
    subscores = extract_subscores(analysis_result)
    platform_intel = extract_platform_intelligence(analysis_result)
    confidence = extract_confidence(analysis_result)
    traits = extract_traits(analysis_result)

    # Determine interpretation components
    score_meaning = interpret_score_meaning(viral_potential, confidence)
    limiting_factors = identify_limiting_factors(subscores, platform_intel, traits)
    improvements = identify_realistic_improvements(subscores, traits, analysis_result)
    _next_action = recommend_next_action(viral_potential, subscores, platform_intel)
    _confidence_limits = describe_confidence_and_limits(confidence, analysis_result)

    # ENGAGEMENT CONFIDENCE DECISION LOGIC - NOW WITH CANONICAL SUPREMACY
    engagement_decision_data =
      determine_engagement_confidence(
        viral_potential,
        confidence,
        subscores,
        platform_intel,
        canonical_decision
      )

    # Return structured interpretation in required format
    %{
      "version" => @version,
      "engagement_decision" => engagement_decision_data["decision"],
      "engagement_confidence" => engagement_decision_data,
      "interpretation" => %{
        "baseline_normalization" => score_meaning,
        "primary_limiting_factors" => limiting_factors,
        "why_this_is_not_low" =>
          build_positive_rationale(viral_potential, subscores, canonical_decision),
        "what_to_do_next" => improvements
      }
    }
  end

  # Extraction helpers - safely navigate the response structure

  defp extract_viral_potential(analysis) do
    # Try multiple paths where viral_potential might be (both string and atom keys)
    # Safe default
    get_in(analysis, ["analysis_traits", "virality_scores", "viral_potential"]) ||
      get_in(analysis, [:analysis_traits, :virality_scores, :viral_potential]) ||
      get_in(analysis, ["viral_potential"]) ||
      get_in(analysis, [:viral_potential]) ||
      get_in(analysis, ["analysis", "score"]) ||
      get_in(analysis, [:analysis, :score]) ||
      0.5
  end

  defp extract_subscores(analysis) do
    subscores =
      get_in(analysis, ["analysis_traits", "virality_scores", "subscores"]) ||
        get_in(analysis, [:analysis_traits, :virality_scores, :subscores]) ||
        get_in(analysis, ["subscores"]) ||
        get_in(analysis, [:subscores]) ||
        %{}

    # Ensure all expected subscores exist
    Map.merge(
      %{
        "emotional_contagion" => 0.5,
        "social_amplification" => 0.5,
        "content_shareability" => 0.5,
        "engagement_triggers" => 0.5
      },
      subscores
    )
  end

  defp extract_platform_intelligence(analysis) do
    get_in(analysis, ["platform_intelligence"]) ||
      get_in(analysis, [:platform_intelligence]) ||
      %{}
  end

  defp extract_confidence(analysis) do
    get_in(analysis, ["analysis", "confidence"]) ||
      get_in(analysis, [:analysis, :confidence]) ||
      get_in(analysis, ["confidence_score"]) ||
      get_in(analysis, [:confidence_score]) ||
      get_in(analysis, ["meta", "confidence"]) ||
      get_in(analysis, [:meta, :confidence]) ||
      0.5
  end

  defp extract_traits(analysis) do
    get_in(analysis, ["analysis_traits"]) ||
      get_in(analysis, [:analysis_traits]) ||
      %{}
  end

  # Interpretation logic - deterministic transformations

  defp interpret_score_meaning(viral_potential, confidence) do
    # ENGAGEMENT CONFIDENCE FRAMEWORK - Never call baseline content "low"
    {engagement_level, _confidence_indicator} =
      cond do
        viral_potential >= 0.65 ->
          {"strong engagement confidence", "high"}

        viral_potential >= 0.55 ->
          {"good engagement indicators", "moderate-high"}

        viral_potential >= 0.45 ->
          {"baseline engagement range", "moderate"}

        viral_potential >= 0.35 ->
          {"weak engagement signals", "moderate"}

        true ->
          {"minimal engagement indicators", "low"}
      end

    model_confidence_qualifier =
      cond do
        confidence >= 0.7 -> "Model confidence: high"
        confidence >= 0.5 -> "Model confidence: moderate"
        true -> "Model confidence: limited"
      end

    "Content shows #{engagement_level} (#{format_percentage(viral_potential)}). #{model_confidence_qualifier}. " <>
      "This reflects engagement pattern analysis, not posting guarantees."
  end

  defp identify_limiting_factors(subscores, platform_intel, _traits) do
    factors = []

    # Check weak subscores
    weak_subscores =
      subscores
      |> Enum.filter(fn {_k, v} -> is_number(v) && v < 0.4 end)
      |> Enum.map(fn {k, _v} -> k end)

    factors =
      if length(weak_subscores) > 0 do
        weak_formatted = Enum.map(weak_subscores, &humanize_subscore/1)
        ["Weak #{Enum.join(weak_formatted, " and ")}" | factors]
      else
        factors
      end

    # Check platform fit
    platform = platform_intel["platform"] || "x"
    optimal = platform_intel["optimal_platform"]

    factors =
      if optimal && optimal != platform do
        ["Content better suited for #{optimal} than #{platform}" | factors]
      else
        factors
      end

    # Add missing elements
    has_vision = get_in(platform_intel, ["meta", "has_vision"]) || false

    factors =
      if !has_vision && platform == "instagram" do
        ["No visual content for visual-first platform" | factors]
      else
        factors
      end

    # Return top 3 factors, or default message
    if Enum.empty?(factors) do
      ["Platform algorithm timing", "Audience availability", "Content saturation in topic"]
    else
      Enum.take(factors, 3)
    end
  end

  defp identify_realistic_improvements(subscores, _traits, analysis) do
    # Find lowest subscores that can be improved
    improvable =
      subscores
      |> Enum.filter(fn {_k, v} -> is_number(v) && v >= 0.2 && v <= 0.6 end)
      |> Enum.sort_by(fn {_k, v} -> v end)
      |> Enum.take(2)

    improvements =
      Enum.map(improvable, fn {subscore, _value} ->
        case subscore do
          "emotional_contagion" ->
            "Add personal story or emotional hook"

          "social_amplification" ->
            "Include shareable insight or surprising fact"

          "content_shareability" ->
            "Improve opening hook and call-to-action"

          "engagement_triggers" ->
            "Ask a question or add interactive element"

          _ ->
            "Enhance content depth and specificity"
        end
      end)

    # Check for counterfactual suggestions
    counterfactuals = get_in(analysis, ["counterfactuals"]) || []

    cf_improvements =
      counterfactuals
      |> Enum.filter(fn cf ->
        improvement = cf["predicted_improvement"] || cf["improvement_potential"] || 0
        improvement > 0.1
      end)
      |> Enum.take(1)
      |> Enum.map(fn cf -> cf["suggestion"] || cf["change_description"] end)
      |> Enum.filter(&(&1 != nil))

    all_improvements = improvements ++ cf_improvements

    if Enum.empty?(all_improvements) do
      [
        "Content is well-optimized for current platform",
        "Focus on timing and distribution strategy"
      ]
    else
      Enum.take(all_improvements, 3)
    end
  end

  defp recommend_next_action(viral_potential, subscores, platform_intel) do
    # Determine the single best action based on current state
    platform_fit = get_platform_fit_score(platform_intel)
    weakest_subscore = find_weakest_subscore(subscores)

    {action, reason} =
      cond do
        # High potential, ready to publish
        viral_potential >= 0.6 && platform_fit >= 0.6 ->
          {"publish_as_is", "Strong signals indicate content is ready for distribution"}

        # Wrong platform
        platform_fit < 0.4 && platform_intel["optimal_platform"] ->
          {"revise_specific_aspect",
           "Consider adapting for #{platform_intel["optimal_platform"]} or adjust platform targeting"}

        # Specific weakness to address
        weakest_subscore && elem(weakest_subscore, 1) < 0.3 ->
          {"revise_specific_aspect",
           "Address weak #{humanize_subscore(elem(weakest_subscore, 0))} before publishing"}

        # Moderate potential, test first
        viral_potential >= 0.45 ->
          {"run_controlled_test", "Moderate signals suggest testing with limited audience first"}

        # Low potential, needs revision
        true ->
          {"revise_specific_aspect", "Multiple improvements needed to reach viral threshold"}
      end

    %{
      "action" => action,
      "reason" => reason
    }
  end

  defp describe_confidence_and_limits(confidence, analysis) do
    warnings = get_in(analysis, ["meta", "warnings"]) || []
    uncertainty = get_in(analysis, ["analysis", "uncertainty"]) || 1.0 - confidence

    confidence_text = "Analysis confidence: #{format_percentage(confidence)}. "

    uncertainty_text =
      cond do
        uncertainty >= 0.7 ->
          "High uncertainty due to limited signals. "

        uncertainty >= 0.4 ->
          "Moderate uncertainty in predictions. "

        true ->
          ""
      end

    warnings_text =
      if length(warnings) > 0 do
        "Note: #{length(warnings)} analysis warnings present. "
      else
        ""
      end

    confidence_text <>
      uncertainty_text <>
      warnings_text <>
      "Predictions are probabilistic indicators, not guarantees. " <>
      "Actual performance depends on factors beyond content analysis."
  end

  # Helper functions

  defp get_platform_fit_score(platform_intel) do
    current_platform = platform_intel["platform"] || "x"
    platform_scores = platform_intel["platform_scores"] || %{}
    platform_scores[current_platform] || 0.5
  end

  defp find_weakest_subscore(subscores) do
    subscores
    |> Enum.filter(fn {_k, v} -> is_number(v) end)
    |> Enum.min_by(fn {_k, v} -> v end, fn -> nil end)
  end

  defp humanize_subscore(subscore) when is_binary(subscore) do
    subscore
    |> String.replace("_", " ")
    |> String.downcase()
  end

  defp humanize_subscore(_), do: "signals"

  defp format_percentage(value) when is_number(value) do
    "#{round(value * 100)}%"
  end

  defp format_percentage(_), do: "N/A"

  # ENGAGEMENT CONFIDENCE DECISION FUNCTIONS

  defp determine_engagement_confidence(
         viral_potential,
         model_confidence,
         subscores,
         platform_intel,
         canonical_decision
       ) do
    # CANONICAL SUPREMACY INVARIANT: Decision layer MUST respect canonical decision
    # If canonical says "do_not_post", decision_layer CANNOT say "safe_to_post"
    # If canonical says "revise_content", decision_layer SHOULD reflect caution

    # Analyze overall engagement signals
    strong_indicators = count_strong_indicators(viral_potential, subscores, platform_intel)
    weak_indicators = count_weak_indicators(subscores)

    # First determine raw engagement decision
    raw_decision =
      cond do
        # HIGH ENGAGEMENT POTENTIAL: 65%+ with good subscores
        viral_potential >= 0.65 && strong_indicators >= 2 ->
          "high_engagement_potential"

        # SAFE BUT WEAK SIGNAL: Low confidence OR weak subscores
        model_confidence < 0.4 || weak_indicators >= 2 || viral_potential < 0.35 ->
          "safe_but_weak_signal"

        # BASELINE CONTENT: Everything else (includes ALL baseline 45-55% content)
        true ->
          "safe_to_post"
      end

    # CANONICAL SUPREMACY GATE: Override decision if canonical is restrictive
    decision =
      case canonical_decision do
        "do_not_post" ->
          # NEVER say "safe" when canonical says "do not post"
          case raw_decision do
            "high_engagement_potential" -> "engagement_blocked_by_quality"
            "safe_to_post" -> "not_recommended"
            "safe_but_weak_signal" -> "not_recommended"
          end

        "revise_content" ->
          # Be cautious when canonical says revise
          case raw_decision do
            "high_engagement_potential" -> "high_potential_needs_revision"
            "safe_to_post" -> "revision_recommended"
            _ -> raw_decision
          end

        _ ->
          # "post" or nil - use raw decision
          raw_decision
      end

    # Build decision explanation with canonical context
    explanation =
      build_engagement_explanation(
        decision,
        viral_potential,
        model_confidence,
        strong_indicators,
        weak_indicators,
        canonical_decision
      )

    # Build posting recommendation that respects canonical
    posting_recommendation = build_posting_recommendation(decision, canonical_decision)

    %{
      "decision" => decision,
      "confidence_level" => map_confidence_level(viral_potential, model_confidence),
      "engagement_type" => predict_engagement_type(viral_potential, subscores),
      "explanation" => explanation,
      "posting_recommendation" => posting_recommendation,
      "canonical_decision" => canonical_decision || "unknown",
      "authority" => "interpretation_only",
      "invariants" => ["canonical_supremacy_enforced"]
    }
  end

  defp count_strong_indicators(viral_potential, subscores, platform_intel) do
    indicators = 0

    # Viral potential indicator
    indicators = if viral_potential >= 0.6, do: indicators + 1, else: indicators

    # Strong subscores (>0.55)
    strong_subscores =
      subscores
      |> Enum.filter(fn {_k, v} -> is_number(v) && v >= 0.55 end)
      |> length()

    indicators = indicators + min(strong_subscores, 2)

    # Platform fit
    platform_fit = get_platform_fit_score(platform_intel)
    indicators = if platform_fit >= 0.6, do: indicators + 1, else: indicators

    indicators
  end

  defp count_weak_indicators(subscores) do
    subscores
    |> Enum.filter(fn {_k, v} -> is_number(v) && v < 0.35 end)
    |> length()
  end

  defp map_confidence_level(viral_potential, model_confidence) do
    # Separate engagement confidence from model confidence
    engagement_confidence =
      cond do
        viral_potential >= 0.65 -> "high"
        viral_potential >= 0.45 -> "moderate"
        true -> "low"
      end

    model_conf =
      cond do
        model_confidence >= 0.7 -> "high"
        model_confidence >= 0.5 -> "moderate"
        true -> "limited"
      end

    "Engagement: #{engagement_confidence}, Model: #{model_conf}"
  end

  defp predict_engagement_type(viral_potential, subscores) do
    # Where is engagement most likely to happen?
    share_score = subscores["content_shareability"] || 0.5
    comment_score = subscores["emotional_contagion"] || 0.5
    amplify_score = subscores["social_amplification"] || 0.5

    cond do
      share_score >= 0.55 && amplify_score >= 0.55 ->
        "Likely: shares and amplification"

      comment_score >= 0.55 ->
        "Likely: comments and discussion"

      viral_potential >= 0.5 ->
        "Likely: reactions and basic engagement"

      true ->
        "Likely: limited engagement"
    end
  end

  defp build_engagement_explanation(
         decision,
         viral_potential,
         model_confidence,
         strong_indicators,
         weak_indicators,
         canonical_decision
       ) do
    case decision do
      "high_engagement_potential" ->
        "Strong engagement signals detected (#{strong_indicators} positive indicators, #{format_percentage(viral_potential)} engagement confidence). Content shows clear engagement potential."

      "engagement_blocked_by_quality" ->
        "Content has engagement potential (#{format_percentage(viral_potential)}) but quality assessment prevents recommendation. Address content quality issues first."

      "not_recommended" ->
        "Content not recommended for posting based on quality assessment. Engagement metrics: #{format_percentage(viral_potential)} viral potential."

      "high_potential_needs_revision" ->
        "High engagement potential detected (#{format_percentage(viral_potential)}) but content needs revision before posting."

      "revision_recommended" ->
        "Content shows baseline engagement (#{format_percentage(viral_potential)}) but revision is recommended before posting."

      "safe_but_weak_signal" ->
        cond do
          model_confidence < 0.4 ->
            if canonical_decision == "do_not_post" do
              "Model confidence is limited (#{format_percentage(model_confidence)}). Content not recommended based on quality assessment."
            else
              "Model confidence is limited (#{format_percentage(model_confidence)}). Engagement uncertain but no blocking factors."
            end

          weak_indicators >= 2 ->
            "#{weak_indicators} weak engagement signals detected. Consider improvements before posting."

          true ->
            "Weak engagement indicators (#{format_percentage(viral_potential)}). Limited positive signals detected."
        end

      "safe_to_post" ->
        "Content shows #{format_percentage(viral_potential)} engagement confidence. Baseline engagement potential detected."

      _ ->
        "Engagement assessment: #{format_percentage(viral_potential)} viral potential."
    end
  end

  defp build_posting_recommendation(decision, canonical_decision) do
    # CANONICAL SUPREMACY: Never say "Safe to post" when canonical says otherwise
    case {decision, canonical_decision} do
      # When canonical blocks posting
      {_, "do_not_post"} ->
        "Not recommended for posting - content does not meet quality standards"

      # When canonical suggests revision
      {"high_potential_needs_revision", "revise_content"} ->
        "Revise content to unlock high engagement potential"

      {"revision_recommended", "revise_content"} ->
        "Content revision recommended before posting"

      {_, "revise_content"} ->
        "Consider revising content before posting"

      # Standard recommendations when canonical allows
      {"high_engagement_potential", _} ->
        "Strong engagement indicators detected - content appears ready"

      {"safe_but_weak_signal", _} ->
        "Consider testing with smaller audience first"

      {"safe_to_post", _} ->
        "Baseline engagement expected - content meets standards"

      # Fallback for new decision types
      _ ->
        "Review content before posting"
    end
  end

  defp build_positive_rationale(viral_potential, subscores, canonical_decision) do
    # CANONICAL SUPREMACY: Message must align with canonical decision
    # Never use "posting confidence" language when canonical blocks/revises

    strong_areas = []

    # Check shareability
    share_score = subscores["content_shareability"] || 0.5

    strong_areas =
      if share_score >= 0.52 do
        ["Shows shareability indicators (#{format_percentage(share_score)})"] ++ strong_areas
      else
        strong_areas
      end

    # Check engagement triggers
    engagement_score = subscores["engagement_triggers"] || 0.5

    strong_areas =
      if engagement_score >= 0.52 do
        ["Has engagement trigger signals (#{format_percentage(engagement_score)})"] ++
          strong_areas
      else
        strong_areas
      end

    # Build message respecting canonical decision
    base_message =
      if Enum.empty?(strong_areas) do
        cond do
          viral_potential >= 0.45 ->
            "Content shows baseline engagement characteristics (#{format_percentage(viral_potential)}), indicating measurable signal above random noise"

          true ->
            "Content has minimal negative indicators and shows some measurable engagement patterns"
        end
      else
        Enum.join(strong_areas, ". ")
      end

    # Append context based on canonical decision
    case canonical_decision do
      "do_not_post" ->
        base_message <> ". However, content quality assessment prevents recommendation"

      "revise_content" ->
        base_message <> ". These signals could strengthen with content refinement"

      "post" ->
        base_message <> ". These factors indicate engagement readiness"

      _ ->
        # Unknown/nil canonical - neutral framing
        base_message <> ". These are measurable engagement indicators"
    end
  end
end
