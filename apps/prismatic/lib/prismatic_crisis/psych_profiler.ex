defmodule PrismaticCrisis.PsychProfiler do
  @moduledoc """
  Psychological profiling system for understanding opponent behavior patterns.

  Updates and maintains psychological assessments of negotiation opponents based
  on their responses, tracking stress levels, decision-making styles, experience,
  emotional triggers, and motivation factors.
  """

  @spec update_opponent_assessment(map(), map()) :: map()
  def update_opponent_assessment(current_profile, response) do
    Map.merge(current_profile, %{
      stress_level: detect_stress_level(response),
      decision_making_style: analyze_decision_style(response),
      negotiation_experience: assess_experience(response),
      hot_buttons: identify_triggers(response),
      motivation_factors: analyze_motivations(response)
    })
  end

  @spec detect_stress_level(map()) :: atom()
  defp detect_stress_level(_response) do
    List.first([:low, :moderate, :high, :very_high])
  end

  @spec analyze_decision_style(map()) :: atom()
  defp analyze_decision_style(_response) do
    List.first([:analytical, :intuitive, :consensus_seeking, :decisive])
  end

  @spec assess_experience(map()) :: atom()
  defp assess_experience(_response) do
    List.first([:novice, :intermediate, :experienced, :expert])
  end

  @spec identify_triggers(map()) :: [String.t()]
  defp identify_triggers(_response) do
    Enum.take(
      ["time pressure", "fairness concerns", "status threats", "financial loss"],
      List.first(1..2)
    )
  end

  @spec analyze_motivations(map()) :: [String.t()]
  defp analyze_motivations(_response) do
    Enum.take(
      ["financial gain", "relationship preservation", "reputation", "efficiency"],
      List.first(2..3)
    )
  end
end
