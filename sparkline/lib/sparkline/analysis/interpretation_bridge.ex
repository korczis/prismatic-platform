defmodule Sparkline.Analysis.InterpretationBridge do
  @moduledoc """
  Bridge module connecting enhanced interpretation framework to existing Sparkline infrastructure.

  Provides seamless integration between:
  - DecisionInterpretationV2 (enhanced framework)
  - InterpretationTemplates (pattern-based guidance)
  - Existing DecisionLayer/DecisionBrief modules

  ## Integration Points
  - Backward compatible with existing API
  - Progressive enhancement based on feature flags
  - Unified logging and metrics
  """

  alias Sparkline.Analysis.{
    DecisionInterpretationV2,
    InterpretationTemplates,
    DecisionLayer,
    DecisionBrief
  }

  require Logger

  # Feature flags for progressive rollout
  @use_enhanced_interpretation Application.compile_env(
                                 :sparkline,
                                 :use_enhanced_interpretation,
                                 true
                               )

  @use_template_system Application.compile_env(
                         :sparkline,
                         :use_template_system,
                         true
                       )

  @doc """
  Main entry point for interpretation - routes to appropriate implementation.

  Uses enhanced interpretation by default, falls back to legacy if needed.
  """
  @spec interpret_analysis(map(), keyword()) :: map()
  def interpret_analysis(analysis_result, opts \\ []) do
    use_enhanced = Keyword.get(opts, :use_enhanced, @use_enhanced_interpretation)
    use_templates = Keyword.get(opts, :use_templates, @use_template_system)

    interpretation =
      if use_enhanced do
        interpret_enhanced(analysis_result, use_templates)
      else
        interpret_legacy(analysis_result)
      end

    # Add metadata
    interpretation
    |> Map.put(:interpretation_method, interpretation_method(use_enhanced, use_templates))
    |> Map.put(:timestamp, DateTime.utc_now())
    |> log_interpretation_metrics()
  end

  @doc """
  Generates formatted brief using appropriate system.
  """
  @spec format_brief(map(), keyword()) :: String.t()
  def format_brief(analysis_or_interpretation, opts \\ []) do
    # Determine if input is raw analysis or already interpreted
    input_type = detect_input_type(analysis_or_interpretation)

    case input_type do
      :raw_analysis ->
        # Need to interpret first
        interpretation = interpret_analysis(analysis_or_interpretation, opts)
        format_interpretation_brief(interpretation, opts)

      :interpretation ->
        # Already interpreted, just format
        format_interpretation_brief(analysis_or_interpretation, opts)

      :legacy_decision ->
        # Legacy format, use old brief generator
        DecisionBrief.generate(analysis_or_interpretation)
    end
  end

  @doc """
  Generates API response with both raw and interpreted data.
  """
  @spec build_api_response(map(), keyword()) :: map()
  def build_api_response(analysis_result, opts \\ []) do
    interpretation = interpret_analysis(analysis_result, opts)
    brief = format_brief(interpretation, opts)

    %{
      # Raw engine output
      engine_output: %{
        viral_potential: get_viral_potential(analysis_result),
        subscores: get_subscores(analysis_result),
        platform: get_platform(analysis_result),
        confidence: get_confidence(analysis_result)
      },

      # Interpreted guidance
      interpretation: interpretation,

      # Formatted brief
      decision_brief: brief,

      # Metadata
      metadata: %{
        interpretation_method: interpretation.interpretation_method,
        engine_version: get_engine_version(analysis_result),
        timestamp: interpretation.timestamp
      }
    }
  end

  @doc """
  Validates interpretation follows epistemic principles.
  """
  @spec validate_interpretation(map()) :: {:ok, map()} | {:error, list()}
  def validate_interpretation(interpretation) do
    DecisionInterpretationV2.validate_interpretation(interpretation)
  end

  # Private: Enhanced interpretation path

  defp interpret_enhanced(analysis_result, use_templates) do
    # Generate base interpretation
    base_interpretation = DecisionInterpretationV2.interpret(analysis_result)

    if use_templates do
      # Enhance with template system
      apply_templates(base_interpretation, analysis_result)
    else
      base_interpretation
    end
  end

  defp apply_templates(base_interpretation, _analysis_result) do
    # Extract measurements and analysis from base interpretation
    measurements = base_interpretation._raw_measurements
    signal_analysis = base_interpretation._signal_analysis

    # Get appropriate template
    template = InterpretationTemplates.get_template(signal_analysis, measurements)

    # Merge template content with base interpretation
    Map.merge(base_interpretation, template)
  end

  # Private: Legacy interpretation path

  defp interpret_legacy(analysis_result) do
    # Use original DecisionLayer
    decision = DecisionLayer.interpret(analysis_result)

    # Convert to new format
    %{
      what_this_means: decision.what_this_means || decision.decision_summary,
      limiting_factors: decision.limiting_factors,
      improvement_levers: decision.within_control,
      recommended_action: decision.recommended_action,
      confidence_and_limits: decision.confidence_and_limits,
      interpretation_method: :legacy,
      _metadata: decision._metadata || %{}
    }
  end

  # Private: Brief formatting

  defp format_interpretation_brief(interpretation, opts) do
    format = Keyword.get(opts, :format, :structured)

    case format do
      :structured ->
        DecisionInterpretationV2.format_interpretation(interpretation)

      :concise ->
        DecisionInterpretationV2.generate_action_summary(interpretation)

      :legacy ->
        # Convert to legacy format and use DecisionBrief
        convert_to_legacy_format(interpretation)
        |> DecisionBrief.generate()

      _ ->
        DecisionInterpretationV2.format_interpretation(interpretation)
    end
  end

  defp convert_to_legacy_format(interpretation) do
    %{
      confidence_score: extract_confidence_from_limits(interpretation.confidence_and_limits),
      recommendations: %{
        should_post: should_post_from_action(interpretation.recommended_action),
        immediate_actions: [interpretation.recommended_action]
      },
      weak_signals: parse_weak_signals(interpretation.limiting_factors),
      platform_gates: %{},
      features: %{}
    }
  end

  # Private: Input detection

  defp detect_input_type(data) do
    cond do
      # Enhanced interpretation format
      Map.has_key?(data, :what_this_means) and Map.has_key?(data, :improvement_levers) ->
        :interpretation

      # Legacy decision format
      Map.has_key?(data, :decision_summary) and Map.has_key?(data, :within_control) ->
        :legacy_decision

      # Raw analysis
      Map.has_key?(data, :viral_potential) or Map.has_key?(data, :analysis_traits) ->
        :raw_analysis

      # Default to raw
      true ->
        :raw_analysis
    end
  end

  # Private: Data extraction helpers

  defp get_viral_potential(analysis) do
    get_in(analysis, [:viral_potential]) ||
      get_in(analysis, [:analysis_traits, :virality_score]) ||
      0.5
  end

  defp get_subscores(analysis) do
    get_in(analysis, [:subscores]) ||
      get_in(analysis, [:analysis_traits, :virality_scores, :subscores]) ||
      %{}
  end

  defp get_platform(analysis) do
    get_in(analysis, [:platform_intelligence, :primary_platform]) ||
      get_in(analysis, [:platform]) ||
      "x"
  end

  defp get_confidence(analysis) do
    get_in(analysis, [:confidence]) ||
      get_in(analysis, [:confidence_score]) ||
      0.5
  end

  defp get_engine_version(analysis) do
    get_in(analysis, [:metadata, :version]) ||
      get_in(analysis, [:version]) ||
      "2.0.0"
  end

  # Private: Parsing helpers

  defp extract_confidence_from_limits(limits_text) do
    case Regex.run(~r/\(([\d.]+)\)/, limits_text) do
      [_, confidence_str] -> String.to_float(confidence_str)
      _ -> 0.5
    end
  end

  defp should_post_from_action(action_text) do
    String.contains?(String.downcase(action_text), ["publish", "post"])
  end

  defp parse_weak_signals(limiting_factors_text) do
    limiting_factors_text
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "signal"))
    |> Enum.map(&String.trim(&1, "• "))
  end

  defp interpretation_method(use_enhanced, use_templates) do
    cond do
      use_enhanced and use_templates -> :enhanced_with_templates
      use_enhanced -> :enhanced
      true -> :legacy
    end
  end

  # Private: Metrics and logging

  defp log_interpretation_metrics(interpretation) do
    Logger.info("Interpretation generated",
      method: interpretation.interpretation_method,
      confidence: extract_confidence_from_limits(interpretation.confidence_and_limits),
      has_limiting_factors: String.length(interpretation.limiting_factors) > 0,
      has_improvements: String.length(interpretation.improvement_levers) > 0
    )

    interpretation
  end

  @doc """
  Compares enhanced vs legacy interpretation for A/B testing.
  """
  @spec compare_interpretations(map()) :: map()
  def compare_interpretations(analysis_result) do
    enhanced = interpret_analysis(analysis_result, use_enhanced: true, use_templates: true)
    legacy = interpret_analysis(analysis_result, use_enhanced: false)

    %{
      enhanced: enhanced,
      legacy: legacy,
      differences: %{
        interpretation_method: {enhanced.interpretation_method, legacy.interpretation_method},
        action_differs: enhanced.recommended_action != legacy.recommended_action,
        confidence_differs:
          extract_confidence_from_limits(enhanced.confidence_and_limits) !=
            extract_confidence_from_limits(legacy.confidence_and_limits)
      }
    }
  end
end
