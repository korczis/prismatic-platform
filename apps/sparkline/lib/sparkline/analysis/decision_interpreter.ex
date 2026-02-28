defmodule Sparkline.Analysis.DecisionInterpreter do
  @moduledoc """
  Integration module that bridges the Prismatic analysis engine with the Decision Layer.

  This module handles the transformation of raw analysis outputs into user-facing
  decision guidance while maintaining complete separation between measurement and
  interpretation.

  ## Usage

      # From raw analysis result
      analysis = Sparkline.Analysis.Core.analyze(content, platform)
      decision = DecisionInterpreter.interpret_analysis(analysis)

      # Get formatted brief
      brief = DecisionInterpreter.format_decision_brief(decision)

      # Get JSON response
      response = DecisionInterpreter.build_api_response(analysis, decision)
  """

  alias Sparkline.Analysis.DecisionLayer

  @doc """
  Interprets a complete analysis result into decision guidance.

  Takes the full analysis output and returns structured decision guidance
  without modifying the original measurements.
  """
  @spec interpret_analysis(map()) :: map()
  def interpret_analysis(analysis_result) when is_map(analysis_result) do
    DecisionLayer.interpret(analysis_result)
  end

  @doc """
  Formats a decision into human-readable text brief.

  Returns a markdown-formatted string suitable for UI display.
  """
  @spec format_decision_brief(map()) :: String.t()
  def format_decision_brief(decision) when is_map(decision) do
    DecisionLayer.format_brief(decision)
  end

  @doc """
  Builds a complete API response combining raw analysis and decision interpretation.

  Maintains separation between engine outputs and decision layer while providing
  both in the response for transparency.
  """
  @spec build_api_response(map(), map()) :: map()
  def build_api_response(analysis_result, decision \\ nil) do
    # Generate decision if not provided
    decision = decision || interpret_analysis(analysis_result)

    %{
      # Raw engine output (unchanged)
      engine_output: %{
        viral_potential: get_viral_potential(analysis_result),
        subscores: get_subscores(analysis_result),
        platform_intelligence: get_platform_intelligence(analysis_result),
        confidence: get_confidence(analysis_result),
        uncertainty: get_uncertainty(analysis_result)
      },
      # Decision layer interpretation
      decision_guidance: decision,
      # Formatted brief for UI
      decision_brief: format_decision_brief(decision),
      # Metadata
      metadata: %{
        engine_version: get_engine_version(analysis_result),
        decision_layer_version: "1.0.0",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        epistemic_integrity: true
      }
    }
  end

  @doc """
  Extracts just the actionable recommendation from a decision.

  Useful for quick UI displays or notifications.
  """
  @spec get_recommendation(map()) :: String.t()
  def get_recommendation(decision) when is_map(decision) do
    decision[:recommended_action] || "Review analysis for posting decision"
  end

  @doc """
  Determines if content should be posted based on decision interpretation.

  Returns a tuple with boolean decision and reasoning.
  """
  @spec should_post?(map()) :: {boolean(), String.t()}
  def should_post?(decision) when is_map(decision) do
    summary = decision[:decision_summary] || ""

    cond do
      String.contains?(summary, "Ready to post") ->
        {true, "Content shows positive signals"}

      String.contains?(summary, "Consider posting as experiment") ->
        {true, "Experimental posting recommended"}

      String.contains?(summary, "Standard engagement expected") ->
        {true, "Baseline performance expected"}

      String.contains?(summary, "Improvements available") ->
        {false, "Improvements recommended first"}

      true ->
        {false, "Review factors before posting"}
    end
  end

  @doc """
  Generates platform-specific guidance based on decision and platform.

  Tailors the decision guidance to platform-specific considerations.
  """
  @spec platform_specific_guidance(map(), String.t()) :: map()
  def platform_specific_guidance(decision, platform) when is_map(decision) do
    base_guidance = decision

    platform_adjustments =
      case String.downcase(platform) do
        "instagram" ->
          %{
            visual_consideration: "Visual quality is primary signal for this platform",
            format_tip: "Consider carousel format for complex topics"
          }

        "linkedin" ->
          %{
            professional_tone: "Professional context expected by audience",
            format_tip: "Longer-form content performs well here"
          }

        platform when platform in ["x", "twitter"] ->
          %{
            brevity_matters: "Concise expression crucial for platform",
            format_tip: "Thread format for complex ideas"
          }

        _ ->
          %{}
      end

    Map.put(base_guidance, :platform_specific, platform_adjustments)
  end

  # Private helper functions

  defp get_viral_potential(analysis) do
    get_in(analysis, [:viral_potential]) ||
      get_in(analysis, [:analysis_traits, :virality_score]) ||
      get_in(analysis, [:trait_analysis, :virality_scores, :viral_potential]) ||
      0.5
  end

  defp get_subscores(analysis) do
    get_in(analysis, [:subscores]) ||
      get_in(analysis, [:analysis_traits, :virality_scores, :subscores]) ||
      get_in(analysis, [:trait_analysis, :virality_scores, :subscores]) ||
      %{}
  end

  defp get_platform_intelligence(analysis) do
    get_in(analysis, [:platform_intelligence]) || %{}
  end

  defp get_confidence(analysis) do
    get_in(analysis, [:confidence]) ||
      get_in(analysis, [:confidence_score]) ||
      get_in(analysis, [:confidence_metrics, :overall_confidence]) ||
      0.5
  end

  defp get_uncertainty(analysis) do
    %{
      epistemic_warnings: get_in(analysis, [:epistemic_warnings]) || [],
      weak_signals: get_in(analysis, [:weak_signals]) || [],
      missing_data: get_in(analysis, [:missing_data]) || []
    }
  end

  defp get_engine_version(analysis) do
    get_in(analysis, [:metadata, :version]) ||
      get_in(analysis, [:version]) ||
      "virality_v1"
  end
end
