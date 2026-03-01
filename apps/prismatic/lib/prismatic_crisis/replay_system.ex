defmodule PrismaticCrisis do
  @moduledoc """
  Crisis Simulation Domain - Supporting modules for crisis management training.

  Provides interactive crisis scenario simulations for training purposes, including:
  - Scenario engine with stateful progression (ScenarioEngine)
  - Badge and achievement system (BadgeSystem)
  - User progress tracking (ProgressTracker)
  - Post-simulation replay and analysis (ReplaySystem)
  """
end

defmodule PrismaticCrisis.ReplaySystem do
  @moduledoc """
  Simulation replay and analysis system.

  Generates post-simulation replay data including timeline reconstruction,
  decision quality analysis, average response time calculation, and
  context-aware improvement suggestions based on actual decision patterns.
  """

  @doc """
  Generates a complete replay data structure for a finished simulation.

  Combines the raw decision log with computed analytics including timeline,
  response time metrics, decision quality scoring, and personalized
  improvement suggestions.

  ## Parameters
    - `simulation_id` - UUID string of the completed simulation
    - `decisions` - List of decision maps, each containing at minimum
      `:timestamp`, `:option_id`, and `:consequence`

  ## Returns
    - Map with `:simulation_id`, `:decisions`, `:timeline`, and `:analysis`
  """
  @spec generate_replay(String.t(), [map()]) :: map()
  def generate_replay(simulation_id, decisions) do
    %{
      simulation_id: simulation_id,
      decisions: decisions,
      timeline: build_timeline(decisions),
      analysis: build_analysis(decisions)
    }
  end

  @spec build_timeline([map()]) :: [map()]
  defp build_timeline(decisions) do
    decisions
    |> Enum.with_index()
    |> Enum.map(fn {decision, idx} ->
      %{
        step: idx + 1,
        timestamp: decision.timestamp,
        decision: decision.option_id,
        outcome: decision.consequence
      }
    end)
  end

  @spec build_analysis([map()]) :: map()
  defp build_analysis(decisions) do
    %{
      total_decisions: length(decisions),
      average_response_time: calculate_average_response_time(decisions),
      decision_quality: analyze_decision_quality(decisions),
      improvement_areas: suggest_improvements(decisions)
    }
  end

  @spec calculate_average_response_time([map()]) :: non_neg_integer()
  defp calculate_average_response_time(decisions) do
    if length(decisions) > 1 do
      time_diffs =
        decisions
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [prev, curr] ->
          DateTime.diff(curr.timestamp, prev.timestamp)
        end)

      case length(time_diffs) do
        0 -> 0
        count -> round(Enum.sum(time_diffs) / count)
      end
    else
      0
    end
  end

  @spec analyze_decision_quality([map()]) :: non_neg_integer()
  defp analyze_decision_quality(decisions) do
    total = length(decisions)

    if total > 0 do
      positive_outcomes =
        Enum.count(decisions, fn d ->
          consequence = Map.get(d, :consequence, %{})
          impact = Map.get(consequence, :impact)
          impact in [:positive, :neutral]
        end)

      round(positive_outcomes / total * 100)
    else
      0
    end
  end

  @spec suggest_improvements([map()]) :: [String.t()]
  defp suggest_improvements(decisions) do
    base_suggestions = []

    # Analyze risk patterns
    high_risk_count =
      Enum.count(decisions, fn d ->
        Map.get(d, :risk_level) == :high
      end)

    base_suggestions =
      if high_risk_count > length(decisions) / 2 do
        [
          "You chose high-risk options frequently. Consider measured approaches to reduce collateral impact."
          | base_suggestions
        ]
      else
        base_suggestions
      end

    # Analyze negative outcomes
    negative_count =
      Enum.count(decisions, fn d ->
        consequence = Map.get(d, :consequence, %{})
        Map.get(consequence, :impact) in [:negative, :critical]
      end)

    base_suggestions =
      if negative_count > 0 do
        [
          "#{negative_count} decision(s) had negative outcomes. Review those moments for alternative approaches."
          | base_suggestions
        ]
      else
        base_suggestions
      end

    # Always include general advice
    base_suggestions =
      base_suggestions ++
        [
          "Consider gathering more information before acting",
          "Focus on de-escalation techniques early in the process",
          "Maintain regular communication with all stakeholders"
        ]

    Enum.take(base_suggestions, 5)
  end
end
