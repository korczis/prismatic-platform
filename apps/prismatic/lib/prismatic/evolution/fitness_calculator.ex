defmodule Prismatic.Evolution.FitnessCalculator do
  @moduledoc """
  Fitness score calculation for platform evolution system

  Calculates composite fitness scores across quality domains with
  component breakdown and weighted aggregation for evolution tracking.
  """

  @doc """
  Calculate current platform fitness score
  """
  def calculate_current_fitness do
    case get_component_breakdown() do
      {:ok, components} ->
        fitness_score = calculate_weighted_fitness(components)
        {:ok, fitness_score}

      error ->
        error
    end
  end

  @doc """
  Get detailed component breakdown with scores and weights
  """
  def get_component_breakdown do
    # This would integrate with actual quality systems
    # For now, return representative component scores
    components = %{
      quality_gates: %{
        score: 98.5,
        weight: 0.25,
        trend: "stable",
        sub_components: %{
          mutation_scores: 94.2,
          test_coverage: 89.1,
          code_quality: 96.8
        }
      },
      test_coverage: %{
        score: 94.2,
        weight: 0.20,
        trend: "improving",
        sub_components: %{
          line_coverage: 92.1,
          branch_coverage: 89.3,
          function_coverage: 96.8
        }
      },
      documentation: %{
        score: 96.8,
        weight: 0.15,
        trend: "stable",
        sub_components: %{
          api_docs: 98.2,
          user_guides: 94.1,
          technical_specs: 97.9
        }
      },
      security_compliance: %{
        score: 99.1,
        weight: 0.15,
        trend: "stable",
        sub_components: %{
          vulnerability_scans: 100.0,
          dependency_audits: 97.8,
          access_controls: 99.5
        }
      },
      architectural_integrity: %{
        score: 97.3,
        weight: 0.10,
        trend: "improving",
        sub_components: %{
          design_patterns: 96.5,
          code_organization: 98.1,
          modularity: 97.3
        }
      },
      agent_compliance: %{
        score: 95.7,
        weight: 0.10,
        trend: "stable",
        sub_components: %{
          agent_standards: 94.2,
          command_compliance: 97.1,
          documentation: 95.8
        }
      },
      performance_metrics: %{
        score: 93.4,
        weight: 0.05,
        trend: "improving",
        sub_components: %{
          response_times: 91.2,
          throughput: 94.7,
          resource_usage: 94.3
        }
      }
    }

    {:ok, components}
  end

  @doc """
  Get detailed fitness breakdown for analysis
  """
  def get_detailed_breakdown do
    case get_component_breakdown() do
      {:ok, components} ->
        breakdown =
          Map.new(components, fn {component, data} ->
            enhanced_data =
              Map.merge(data, %{
                contribution: calculate_component_contribution(data),
                optimization_potential: calculate_optimization_potential(data),
                # Simulated recent change
                last_change: 0.0001,
                health_status: assess_component_health(data)
              })

            {component, enhanced_data}
          end)

        {:ok, breakdown}

      error ->
        error
    end
  end

  # Private helper functions

  defp calculate_weighted_fitness(components) do
    total_weighted_score =
      Enum.sum(
        Enum.map(components, fn {_name, data} ->
          score = Map.get(data, :score, 0.0)
          weight = Map.get(data, :weight, 0.0)
          score * weight
        end)
      )

    # Convert to 0-1 scale
    fitness_score = total_weighted_score / 100.0
    Float.round(fitness_score, 4)
  end

  defp calculate_component_contribution(component_data) do
    score = Map.get(component_data, :score, 0.0)
    weight = Map.get(component_data, :weight, 0.0)
    score * weight
  end

  defp calculate_optimization_potential(component_data) do
    score = Map.get(component_data, :score, 0.0)
    max_possible_improvement = (100.0 - score) / 100.0
    weight = Map.get(component_data, :weight, 0.0)

    # Potential impact if this component reaches 100%
    Float.round(max_possible_improvement * weight, 4)
  end

  defp assess_component_health(component_data) do
    score = Map.get(component_data, :score, 0.0)
    trend = Map.get(component_data, :trend, "stable")

    cond do
      score >= 98 and trend != "declining" -> "excellent"
      score >= 95 and trend == "improving" -> "very_good"
      score >= 95 -> "good"
      score >= 90 -> "fair"
      true -> "needs_attention"
    end
  end
end
