defmodule PrismaticInnovationPipeline.AccelerationCore.VelocityAmplifier do
  @moduledoc """
  Innovation Velocity Amplification

  Amplifies innovation development velocity through exponential
  breakthrough acceleration, parallel processing optimization,
  and feedback-driven amplification cycles.

  ## Capabilities

  - Acceleration factor amplification from algorithm improvements
  - Velocity multiplier computation with diminishing returns modeling
  - Parallel stream capacity optimization
  - Amplification history tracking for trend analysis
  - Feedback-driven amplification intensity calibration
  """

  @type state :: map()
  @type config :: map()

  @doc """
  Initialize the velocity amplifier with configuration.

  Sets up amplification models, parallel processing capacity,
  and velocity tracking infrastructure.
  """
  @spec initialize(config()) :: {:ok, state()}
  def initialize(config) do
    state = %{
      config: config,
      status: :active,
      current_multiplier: 1.0,
      amplification_history: [],
      parallel_capacity: Map.get(config, :parallel_streams, 8),
      amplification_model: initialize_amplification_model(),
      peak_multiplier: 1.0,
      cycle_count: 0,
      last_amplification: DateTime.utc_now()
    }

    {:ok, state}
  end

  @doc """
  Amplify innovation velocity based on the current acceleration factor
  and algorithm improvements from the RecursiveImprover.

  Computes the new velocity multiplier by combining the current
  acceleration factor with enhancement-driven amplification,
  applies diminishing returns modeling, and returns the updated
  amplifier state.
  """
  @spec amplify_innovation_velocity(state(), float(), map()) :: {:ok, map()}
  def amplify_innovation_velocity(state, acceleration_factor, algorithm_improvements) do
    enhancements = Map.get(algorithm_improvements, :enhancements, [])
    enhancement_count = length(enhancements)
    improvement_magnitude = Map.get(algorithm_improvements, :improvement_magnitude, 1.0)
    recursive_depth = Map.get(algorithm_improvements, :recursive_depth, 1)

    enhancement_contribution = calculate_enhancement_contribution(enhancements, state.amplification_model)
    acceleration_contribution = calculate_acceleration_contribution(acceleration_factor)
    depth_bonus = calculate_depth_bonus(recursive_depth, state.amplification_model)

    raw_multiplier = 1.0 + enhancement_contribution + acceleration_contribution + depth_bonus
    dampened_multiplier = apply_diminishing_returns(raw_multiplier, state.cycle_count, state.amplification_model)
    parallel_boost = calculate_parallel_boost(state.parallel_capacity, enhancement_count)
    final_multiplier = dampened_multiplier * (1.0 + parallel_boost)

    velocity_increase = final_multiplier - 1.0

    updated_state = %{state |
      current_multiplier: final_multiplier,
      amplification_history: [%{multiplier: final_multiplier, timestamp: DateTime.utc_now(), enhancement_count: enhancement_count} | Enum.take(state.amplification_history, 49)],
      peak_multiplier: max(state.peak_multiplier, final_multiplier),
      cycle_count: state.cycle_count + 1,
      last_amplification: DateTime.utc_now()
    }

    {:ok, %{
      multiplier: final_multiplier,
      updated_amplifier: updated_state,
      velocity_increase: velocity_increase,
      amplification_factor: final_multiplier,
      enhancement_contribution: enhancement_contribution,
      acceleration_contribution: acceleration_contribution,
      depth_bonus: depth_bonus,
      parallel_boost: parallel_boost,
      improvement_magnitude: improvement_magnitude,
      dampening_applied: raw_multiplier - dampened_multiplier
    }}
  end

  # Private Functions

  defp initialize_amplification_model do
    %{
      enhancement_weight: 0.02,
      acceleration_sensitivity: 0.01,
      depth_scaling: 0.005,
      dampening_factor: 0.95,
      dampening_onset_cycles: 5,
      max_multiplier: 10.0,
      parallel_efficiency: 0.8,
      feedback_strength: 0.1
    }
  end

  defp calculate_enhancement_contribution(enhancements, model) do
    if enhancements == [] do
      0.0
    else
      total_improvement = Enum.reduce(enhancements, 0.0, fn e, acc ->
        factor = Map.get(e, :improvement_factor, 1.0)
        acc + (factor - 1.0)
      end)

      total_improvement * (1.0 / model.enhancement_weight)  * model.enhancement_weight
    end
  end

  defp calculate_acceleration_contribution(acceleration_factor) do
    acceleration_factor * 0.01
  end

  defp calculate_depth_bonus(recursive_depth, model) do
    if recursive_depth > 1 do
      model.depth_scaling * :math.log(recursive_depth + 1)
    else
      0.0
    end
  end

  defp apply_diminishing_returns(raw_multiplier, cycle_count, model) do
    if cycle_count < model.dampening_onset_cycles do
      min(raw_multiplier, model.max_multiplier)
    else
      excess_cycles = cycle_count - model.dampening_onset_cycles
      dampening = :math.pow(model.dampening_factor, excess_cycles * 0.1)
      base = 1.0
      amplified = (raw_multiplier - base) * dampening + base
      min(max(amplified, 1.0), model.max_multiplier)
    end
  end

  defp calculate_parallel_boost(parallel_capacity, enhancement_count) do
    usable_streams = min(enhancement_count, parallel_capacity)
    if usable_streams <= 1 do
      0.0
    else
      :math.log(usable_streams) * 0.02
    end
  end
end
