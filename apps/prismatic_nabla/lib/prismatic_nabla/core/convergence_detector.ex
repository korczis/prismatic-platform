defmodule PrismaticNabla.Core.ConvergenceDetector do
  @moduledoc """
  Detects when recursive introspection has reached convergence.

  The ConvergenceDetector monitors introspection results for stability,
  consistency, and convergence patterns that indicate the process has
  reached a stable fixed point (epistemic attractor).

  ## Attractor Classes

  - **Stable**: Agent consistently returns to a meaningful identity-action-belief triad
  - **Chaotic**: Agent loops unpredictably - indicates internal fragmentation
  - **Critical**: Agent reaches a meaningful cognitive singularity
  """

  alias PrismaticNabla.Types.EpistemicState

  @type attractor_class :: :stable | :chaotic | :critical | :unknown

  @type convergence_result :: %{
          converged: boolean(),
          confidence: float(),
          attractor_class: attractor_class(),
          stability_score: float(),
          consistency_score: float(),
          iterations_to_converge: non_neg_integer() | nil,
          metrics: convergence_metrics()
        }

  @type convergence_metrics :: %{
          belief_stability: float(),
          identity_coherence: float(),
          value_consistency: float(),
          emotional_equilibrium: float(),
          recursive_depth_efficiency: float()
        }

  defstruct [
    :convergence_threshold,
    :stability_window,
    :history,
    :config
  ]

  @type t :: %__MODULE__{
          convergence_threshold: float(),
          stability_window: non_neg_integer(),
          history: [snapshot()],
          config: map()
        }

  @type snapshot :: %{
          timestamp: DateTime.t(),
          epistemic_state_hash: String.t(),
          stability_score: float(),
          level: non_neg_integer() | :infinity
        }

  @default_threshold 0.95
  @default_window 3

  @doc """
  Creates a new ConvergenceDetector.
  """
  @spec new(map()) :: t()
  def new(config \\ %{}) do
    %__MODULE__{
      convergence_threshold: Map.get(config, :threshold, @default_threshold),
      stability_window: Map.get(config, :window, @default_window),
      history: [],
      config: %{
        min_iterations: Map.get(config, :min_iterations, 3),
        max_iterations: Map.get(config, :max_iterations, 100),
        stability_decay: Map.get(config, :stability_decay, 0.1)
      }
    }
  end

  @doc """
  Analyzes the current state for convergence.
  """
  @spec analyze(t(), EpistemicState.t(), [map()]) :: {:ok, convergence_result(), t()}
  def analyze(detector, epistemic_state, level_results) do
    # Add current state to history
    snapshot = create_snapshot(epistemic_state, level_results)
    updated_history = [snapshot | Enum.take(detector.history, 99)]
    updated_detector = %{detector | history: updated_history}

    # Calculate convergence metrics
    metrics = calculate_metrics(epistemic_state, level_results, updated_history)

    # Determine convergence status
    stability_score = calculate_stability_score(updated_history, detector.stability_window)
    consistency_score = calculate_consistency_score(epistemic_state, level_results)

    overall_score = stability_score * 0.6 + consistency_score * 0.4
    converged = overall_score >= detector.convergence_threshold

    # Determine attractor class
    attractor_class = determine_attractor_class(metrics, updated_history)

    result = %{
      converged: converged,
      confidence: overall_score,
      attractor_class: attractor_class,
      stability_score: stability_score,
      consistency_score: consistency_score,
      iterations_to_converge: if(converged, do: length(updated_history), else: nil),
      metrics: metrics
    }

    {:ok, result, updated_detector}
  end

  @doc """
  Checks if the system has reached a stable attractor.
  """
  @spec stable_attractor?(t()) :: boolean()
  def stable_attractor?(detector) do
    length(detector.history) >= detector.stability_window and
      recent_stability(detector) >= detector.convergence_threshold
  end

  @doc """
  Returns the current attractor trajectory.
  """
  @spec attractor_trajectory(t()) :: [float()]
  def attractor_trajectory(detector) do
    detector.history
    |> Enum.take(10)
    |> Enum.map(& &1.stability_score)
    |> Enum.reverse()
  end

  @doc """
  Detects if the system is in a chaotic basin.
  """
  @spec chaotic_basin?(t()) :: boolean()
  def chaotic_basin?(detector) do
    if length(detector.history) < 5 do
      false
    else
      trajectory = attractor_trajectory(detector)
      variance = calculate_variance(trajectory)
      variance > 0.1
    end
  end

  @doc """
  Resets the detector for a new convergence analysis.
  """
  @spec reset(t()) :: t()
  def reset(detector) do
    %{detector | history: []}
  end

  # Private functions

  defp create_snapshot(epistemic_state, level_results) do
    %{
      timestamp: DateTime.utc_now(),
      epistemic_state_hash: hash_epistemic_state(epistemic_state),
      stability_score: epistemic_state.stability_score,
      level: get_max_level(level_results)
    }
  end

  defp hash_epistemic_state(epistemic_state) do
    data =
      :erlang.term_to_binary(%{
        belief_count: map_size(epistemic_state.beliefs),
        contradiction_count: length(epistemic_state.contradictions),
        consciousness_score: EpistemicState.consciousness_score(epistemic_state),
        recursion_depth: epistemic_state.recursion_depth
      })

    :crypto.hash(:md5, data) |> Base.encode16(case: :lower)
  end

  defp get_max_level(level_results) when is_map(level_results) do
    level_results
    |> Map.keys()
    |> Enum.map(&normalize_level/1)
    |> Enum.max(fn -> 0 end)
  end

  defp get_max_level(level_results) when is_list(level_results) do
    level_results
    |> Enum.map(&Map.get(&1, :level, 0))
    |> Enum.map(&normalize_level/1)
    |> Enum.max(fn -> 0 end)
  end

  defp normalize_level(:infinity), do: 13
  defp normalize_level(level) when is_integer(level), do: level
  defp normalize_level(_), do: 0

  defp calculate_metrics(epistemic_state, level_results, history) do
    %{
      belief_stability: calculate_belief_stability(epistemic_state, history),
      identity_coherence: calculate_identity_coherence(epistemic_state),
      value_consistency: calculate_value_consistency(epistemic_state),
      emotional_equilibrium: calculate_emotional_equilibrium(level_results),
      recursive_depth_efficiency: calculate_depth_efficiency(level_results, history)
    }
  end

  defp calculate_stability_score(history, window) do
    recent = Enum.take(history, window)

    if length(recent) < 2 do
      0.0
    else
      scores = Enum.map(recent, & &1.stability_score)
      variance = calculate_variance(scores)

      # Lower variance = higher stability
      stability = 1.0 - min(1.0, variance * 10)
      Float.round(stability, 3)
    end
  end

  defp calculate_consistency_score(epistemic_state, _level_results) do
    contradiction_ratio =
      if map_size(epistemic_state.beliefs) > 0 do
        length(epistemic_state.contradictions) / map_size(epistemic_state.beliefs)
      else
        0.0
      end

    # Fewer contradictions = higher consistency
    consistency = 1.0 - min(1.0, contradiction_ratio)
    Float.round(consistency, 3)
  end

  defp calculate_belief_stability(epistemic_state, history) do
    if length(history) < 2 do
      0.5
    else
      current_belief_count = map_size(epistemic_state.beliefs)
      prev_hash = List.first(history).epistemic_state_hash

      # If hash is same, beliefs are stable
      current_hash = hash_epistemic_state(epistemic_state)

      if current_hash == prev_hash do
        1.0
      else
        0.5 + min(0.5, current_belief_count / 100.0)
      end
    end
  end

  defp calculate_identity_coherence(epistemic_state) do
    case Map.get(epistemic_state.level_states, 9) do
      %{output: output} ->
        Map.get(output, :identity_coherence, 0.5)

      _ ->
        0.5
    end
  end

  defp calculate_value_consistency(epistemic_state) do
    case Map.get(epistemic_state.level_states, 8) do
      %{output: output} ->
        Map.get(output, :value_consistency, 0.5)

      _ ->
        0.5
    end
  end

  defp calculate_emotional_equilibrium(level_results) when is_map(level_results) do
    case Map.get(level_results, 3) do
      %{output: output} ->
        intensity = Map.get(output, :emotional_intensity, 0.5)
        # Moderate intensity = equilibrium
        1.0 - abs(intensity - 0.5) * 2

      _ ->
        0.5
    end
  end

  defp calculate_emotional_equilibrium(_), do: 0.5

  defp calculate_depth_efficiency(level_results, history) when is_map(level_results) do
    max_level = get_max_level(level_results)
    iterations = length(history)

    if iterations > 0 do
      # Higher level reached with fewer iterations = more efficient
      efficiency = max_level / (iterations + max_level)
      Float.round(efficiency, 3)
    else
      0.0
    end
  end

  defp calculate_depth_efficiency(_, _), do: 0.5

  defp determine_attractor_class(metrics, history) do
    stability = metrics.belief_stability
    coherence = metrics.identity_coherence
    variance = if length(history) >= 3, do: calculate_trajectory_variance(history), else: 0.0

    cond do
      stability >= 0.8 and coherence >= 0.8 and variance < 0.1 ->
        :stable

      variance > 0.3 or stability < 0.3 ->
        :chaotic

      stability >= 0.6 and coherence >= 0.6 ->
        # Critical state - on the edge of stability
        :critical

      true ->
        :unknown
    end
  end

  defp recent_stability(detector) do
    recent = Enum.take(detector.history, detector.stability_window)

    if Enum.empty?(recent) do
      0.0
    else
      recent
      |> Enum.map(& &1.stability_score)
      |> Enum.sum()
      |> Kernel./(length(recent))
    end
  end

  defp calculate_variance(values) when length(values) < 2, do: 0.0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)

    variance =
      values
      |> Enum.map(fn x -> (x - mean) * (x - mean) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    Float.round(variance, 4)
  end

  defp calculate_trajectory_variance(history) do
    history
    |> Enum.take(5)
    |> Enum.map(& &1.stability_score)
    |> calculate_variance()
  end
end
