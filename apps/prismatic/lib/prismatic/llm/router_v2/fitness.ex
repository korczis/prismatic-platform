defmodule Prismatic.LLM.RouterV2.Fitness do
  @moduledoc """
  Multi-objective fitness evaluation for RouterV2 genetic optimization.

  ## Fitness Function

  The fitness function optimizes for **cost efficiency** while maintaining
  **quality of service**. It combines four weighted components:

      Fitness = w1*CostEfficiency + w2*SuccessRate + w3*LatencyEfficiency + w4*Stability

  ## Weight Configuration

  Default weights (optimized for 15-25% cost savings target):
  - Cost Efficiency: 0.40 (primary optimization target)
  - Success Rate: 0.30 (quality of service)
  - Latency Efficiency: 0.20 (performance)
  - Stability: 0.10 (system stability)

  ## Component Calculations

  ### Cost Efficiency (0.0 - 1.0)
  - 1.0 = Free (local models)
  - 0.0 = $0.10 per request (worst case)
  - Formula: `1.0 - (avg_cost / $0.10)`

  ### Success Rate (0.0 - 1.0)
  - Direct ratio of successful requests
  - Formula: `successful_count / total_count`

  ### Latency Efficiency (0.0 - 1.0)
  - 1.0 = Instant response
  - 0.0 = 5000ms latency (worst case)
  - Formula: `1.0 - (avg_latency_ms / 5000)`

  ### Stability (0.0 - 1.0)
  - Penalizes frequent provider handoffs
  - Penalizes oscillation patterns (A->B->A->B)
  - Formula: `base_stability - oscillation_penalty`

  ## Usage

      # Calculate fitness from performance window
      fitness = Fitness.calculate(
        performance_window,
        handoff_history,
        %{cost_efficiency: 0.40, success_rate: 0.30, latency_efficiency: 0.20, stability: 0.10}
      )

      # Quick fitness check
      {:ok, 0.85} = Fitness.quick_evaluate(genome, sample_data)

      # Get component breakdown
      breakdown = Fitness.component_breakdown(performance_window, handoff_history)
  """

  require Logger

  @type performance_record :: %{
          performance: %{
            success: boolean(),
            latency_ms: non_neg_integer(),
            actual_cost: float(),
            provider: atom(),
            complexity: :simple | :moderate | :complex | nil
          },
          timestamp: DateTime.t()
        }

  @type handoff_record :: %{
          from_provider: atom() | nil,
          to_provider: atom(),
          timestamp: DateTime.t()
        }

  @type weights :: %{
          cost_efficiency: float(),
          success_rate: float(),
          latency_efficiency: float(),
          stability: float()
        }

  @type component_breakdown :: %{
          cost_efficiency: float(),
          success_rate: float(),
          latency_efficiency: float(),
          stability: float(),
          oscillation_penalty: float(),
          weighted_fitness: float()
        }

  # Default fitness weights (optimized for cost savings)
  @default_weights %{
    cost_efficiency: 0.40,
    success_rate: 0.30,
    latency_efficiency: 0.20,
    stability: 0.10
  }

  # Normalization factors
  @cost_normalization_factor 0.10
  @latency_normalization_factor 5000
  @stability_window_size 100

  @doc """
  Calculate fitness from performance window and handoff history.

  ## Parameters
  - `performance_window` - List of performance records from RouterV2 state
  - `handoff_history` - Recent handoff events for stability calculation
  - `weights` - Optional custom weights (default: cost-optimized)

  ## Returns
  - Fitness score in range [0.0, 1.0]

  ## Examples

      fitness = Fitness.calculate(window, history)
      # => 0.847

      fitness = Fitness.calculate(window, history, %{
        cost_efficiency: 0.50,
        success_rate: 0.25,
        latency_efficiency: 0.15,
        stability: 0.10
      })
  """
  @spec calculate([performance_record()], [handoff_record()], weights()) :: float()
  def calculate(performance_window, handoff_history, weights \\ @default_weights)

  def calculate([], _handoff_history, _weights), do: 0.0

  def calculate(performance_window, handoff_history, weights) do
    cost_eff = calculate_cost_efficiency(performance_window)
    success_rate = calculate_success_rate(performance_window)
    latency_eff = calculate_latency_efficiency(performance_window)
    stability = calculate_stability(handoff_history)

    fitness =
      weights.cost_efficiency * cost_eff +
        weights.success_rate * success_rate +
        weights.latency_efficiency * latency_eff +
        weights.stability * stability

    # Clamp to [0.0, 1.0]
    max(0.0, min(1.0, fitness))
  end

  @doc """
  Returns detailed breakdown of fitness components.

  Useful for debugging and analysis.
  """
  @spec component_breakdown([performance_record()], [handoff_record()]) :: component_breakdown()
  def component_breakdown(performance_window, handoff_history) do
    cost_eff = calculate_cost_efficiency(performance_window)
    success_rate = calculate_success_rate(performance_window)
    latency_eff = calculate_latency_efficiency(performance_window)

    {stability, oscillation_penalty} = calculate_stability_with_penalty(handoff_history)

    weighted =
      @default_weights.cost_efficiency * cost_eff +
        @default_weights.success_rate * success_rate +
        @default_weights.latency_efficiency * latency_eff +
        @default_weights.stability * stability

    %{
      cost_efficiency: Float.round(cost_eff, 4),
      success_rate: Float.round(success_rate, 4),
      latency_efficiency: Float.round(latency_eff, 4),
      stability: Float.round(stability, 4),
      oscillation_penalty: Float.round(oscillation_penalty, 4),
      weighted_fitness: Float.round(weighted, 4)
    }
  end

  @doc """
  Calculate cost savings percentage compared to baseline.

  ## Parameters
  - `performance_window` - Recent performance records
  - `baseline_cost` - Baseline average cost per request (default: $0.015)

  ## Returns
  - Cost savings information map
  """
  @spec calculate_cost_savings([performance_record()], float()) :: map()
  def calculate_cost_savings(performance_window, baseline_cost \\ 0.015)

  def calculate_cost_savings([], _baseline_cost) do
    %{
      savings_pct: 0.0,
      absolute_savings: 0.0,
      actual_avg_cost: 0.0,
      baseline_cost: 0.015,
      sample_size: 0
    }
  end

  def calculate_cost_savings(performance_window, baseline_cost) do
    actual_avg =
      performance_window
      |> Enum.map(&(get_in(&1, [:performance, :actual_cost]) || 0.0))
      |> average()

    savings_pct =
      if baseline_cost > 0 do
        (baseline_cost - actual_avg) / baseline_cost * 100
      else
        0.0
      end

    absolute_savings = (baseline_cost - actual_avg) * length(performance_window)

    %{
      savings_pct: Float.round(savings_pct, 2),
      absolute_savings: Float.round(absolute_savings, 6),
      actual_avg_cost: Float.round(actual_avg, 6),
      baseline_cost: baseline_cost,
      sample_size: length(performance_window)
    }
  end

  @doc """
  Evaluate fitness improvement between two configurations.

  ## Returns
  - `{:improved, improvement_pct}` - Variant is better
  - `{:degraded, degradation_pct}` - Variant is worse
  - `:unchanged` - No significant difference
  """
  @spec compare_fitness(float(), float(), float()) ::
          {:improved, float()} | {:degraded, float()} | :unchanged
  def compare_fitness(control_fitness, variant_fitness, threshold \\ 0.01) do
    diff = variant_fitness - control_fitness

    cond do
      diff > threshold ->
        {:improved, diff / control_fitness * 100}

      diff < -threshold ->
        {:degraded, abs(diff / control_fitness) * 100}

      true ->
        :unchanged
    end
  end

  @doc """
  Returns default fitness weights.
  """
  @spec default_weights() :: weights()
  def default_weights, do: @default_weights

  @doc """
  Validates that weights sum to 1.0.
  """
  @spec validate_weights(weights()) :: :ok | {:error, :invalid_weights}
  def validate_weights(weights) do
    sum =
      weights.cost_efficiency +
        weights.success_rate +
        weights.latency_efficiency +
        weights.stability

    if abs(sum - 1.0) < 0.01 do
      :ok
    else
      {:error, :invalid_weights}
    end
  end

  # Private calculation functions

  @spec calculate_cost_efficiency([performance_record()]) :: float()
  defp calculate_cost_efficiency([]), do: 0.0

  defp calculate_cost_efficiency(window) do
    avg_cost =
      window
      |> Enum.map(&(get_in(&1, [:performance, :actual_cost]) || 0.0))
      |> average()

    # 1.0 = free, 0.0 = $0.10/request
    efficiency = 1.0 - avg_cost / @cost_normalization_factor
    max(0.0, min(1.0, efficiency))
  end

  @spec calculate_success_rate([performance_record()]) :: float()
  defp calculate_success_rate([]), do: 0.0

  defp calculate_success_rate(window) do
    successful =
      Enum.count(window, fn record ->
        get_in(record, [:performance, :success]) == true
      end)

    successful / Enum.count(window)
  end

  @spec calculate_latency_efficiency([performance_record()]) :: float()
  defp calculate_latency_efficiency([]), do: 0.0

  defp calculate_latency_efficiency(window) do
    avg_latency =
      window
      |> Enum.map(&(get_in(&1, [:performance, :latency_ms]) || 0))
      |> average()

    # 1.0 = instant, 0.0 = 5000ms
    efficiency = 1.0 - avg_latency / @latency_normalization_factor
    max(0.0, min(1.0, efficiency))
  end

  @spec calculate_stability([handoff_record()]) :: float()
  defp calculate_stability(handoff_history) do
    {stability, _penalty} = calculate_stability_with_penalty(handoff_history)
    stability
  end

  @spec calculate_stability_with_penalty([handoff_record()]) :: {float(), float()}
  defp calculate_stability_with_penalty([]), do: {1.0, 0.0}

  defp calculate_stability_with_penalty(handoff_history) do
    # Count handoffs in stability window
    recent_handoffs = Enum.take(handoff_history, @stability_window_size)

    if Enum.empty?(recent_handoffs) do
      {1.0, 0.0}
    else
      # Base stability from handoff frequency
      handoff_rate = Enum.count(recent_handoffs) / @stability_window_size
      base_stability = 1.0 - handoff_rate

      # Penalize rapid oscillation (A->B->A->B patterns)
      oscillation_penalty = calculate_oscillation_penalty(recent_handoffs)

      stability = max(0.0, base_stability - oscillation_penalty)
      {stability, oscillation_penalty}
    end
  end

  @spec calculate_oscillation_penalty([handoff_record()]) :: float()
  defp calculate_oscillation_penalty(handoffs) do
    if Enum.count(handoffs) < 4 do
      0.0
    else
      # Detect A->B->A->B patterns (ping-pong)
      patterns =
        handoffs
        |> Enum.chunk_every(4, 1, :discard)
        |> Enum.count(fn
          [h1, h2, h3, h4] ->
            h1.to_provider == h3.to_provider and
              h2.to_provider == h4.to_provider and
              h1.to_provider != h2.to_provider

          _ ->
            false
        end)

      # 5% penalty per oscillation pattern detected
      patterns * 0.05
    end
  end

  @spec average([number()]) :: float()
  defp average([]), do: 0.0
  defp average(list), do: Enum.sum(list) / Enum.count(list)
end
