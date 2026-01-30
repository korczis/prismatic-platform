defmodule PrismaticOverride.MoralDrift do
  @moduledoc """
  Measures moral drift between baseline and current states.

  This module detects gradual erosion of moral standards over time,
  identifying:
  - Slippery slope patterns
  - Normalization of deviance
  - Value degradation trajectories
  - Ethical boundary erosion

  ## Purpose

  Moral drift is often invisible to those experiencing it. This module
  makes drift VISIBLE by quantifying changes in moral positioning over time.

  ## Drift Mechanics

  Moral drift typically occurs through:
  1. Small, incremental compromises
  2. Normalization of exceptions
  3. Shifting baseline of "acceptable"
  4. Habituation to previously unacceptable practices
  5. Rationalization of gradual change as necessary adaptation

  ## Detection Approach

  Compare moral positions across time:
  - Baseline values (initial moral state)
  - Current values (present moral state)
  - Trajectory analysis (direction of change)
  - Velocity measurement (rate of change)
  - Boundary tracking (ethical limits)
  """

  require Logger

  alias PrismaticOverride.Ethics

  @type drift_measurement :: %{
          baseline_values: map(),
          current_values: map(),
          drift_vector: map(),
          drift_magnitude: float(),
          trajectory: trajectory(),
          velocity: float(),
          slippery_slope_detected: boolean(),
          normalization_detected: boolean(),
          boundary_violations: [boundary_violation()],
          risk_assessment: risk_level(),
          recommendations: [String.t()]
        }

  @type trajectory :: :stable | :degrading | :improving | :oscillating

  @type risk_level :: :low | :moderate | :high | :critical

  @type boundary_violation :: %{
          boundary: String.t(),
          baseline_position: term(),
          current_position: term(),
          violation_severity: float()
        }

  # Standard moral dimensions for measurement
  @moral_dimensions [
    :honesty,
    :fairness,
    :harm_prevention,
    :respect_for_autonomy,
    :transparency,
    :accountability,
    :integrity,
    :care,
    :justice,
    :loyalty
  ]

  @doc """
  Measures moral drift between baseline and current states.

  ## Parameters
  - `baseline` - Baseline moral state (map of values/positions)
  - `current` - Current moral state to compare
  - `opts` - Measurement options:
    - `:dimensions` - Specific dimensions to measure
    - `:threshold` - Drift threshold for alerts (default: 0.2)
    - `:history` - Historical states for trajectory analysis

  ## Returns
  Comprehensive drift measurement with trajectory and risk assessment.
  """
  @spec measure(map(), map(), keyword()) :: {:ok, drift_measurement()} | {:error, term()}
  def measure(baseline, current, opts \\ []) do
    with :ok <- Ethics.validate_detection_only_mode(),
         {:ok, normalized_baseline} <- normalize_state(baseline),
         {:ok, normalized_current} <- normalize_state(current) do
      Logger.debug("[MoralDrift] Measuring drift between states")

      dimensions = Keyword.get(opts, :dimensions, @moral_dimensions)
      threshold = Keyword.get(opts, :threshold, 0.2)
      history = Keyword.get(opts, :history, [])

      # Calculate drift vector
      drift_vector = calculate_drift_vector(normalized_baseline, normalized_current, dimensions)

      # Calculate magnitude
      magnitude = calculate_magnitude(drift_vector)

      # Determine trajectory
      trajectory = determine_trajectory(drift_vector, history)

      # Calculate velocity
      velocity = calculate_velocity(history, normalized_current)

      # Detect slippery slope
      slippery_slope = detect_slippery_slope(drift_vector, history, threshold)

      # Detect normalization of deviance
      normalization = detect_normalization(drift_vector, history)

      # Find boundary violations
      violations = find_boundary_violations(normalized_baseline, normalized_current, threshold)

      # Assess risk
      risk = assess_risk(magnitude, slippery_slope, normalization, violations)

      # Generate recommendations
      recommendations = generate_recommendations(trajectory, violations, risk)

      result = %{
        baseline_values: normalized_baseline,
        current_values: normalized_current,
        drift_vector: drift_vector,
        drift_magnitude: magnitude,
        trajectory: trajectory,
        velocity: velocity,
        slippery_slope_detected: slippery_slope,
        normalization_detected: normalization,
        boundary_violations: violations,
        risk_assessment: risk,
        recommendations: recommendations,
        measured_at: DateTime.utc_now(),
        measurement_mode: :exposure_only
      }

      Logger.info("[MoralDrift] Drift magnitude: #{Float.round(magnitude, 3)}, trajectory: #{trajectory}")

      {:ok, result}
    end
  end

  @doc """
  Establishes a moral baseline from a set of values.
  """
  @spec establish_baseline(map()) :: {:ok, map()} | {:error, term()}
  def establish_baseline(values) do
    normalize_state(values)
  end

  @doc """
  Returns the standard moral dimensions used for measurement.
  """
  @spec list_dimensions() :: [atom()]
  def list_dimensions, do: @moral_dimensions

  @doc """
  Detects if current state represents a slippery slope from baseline.
  """
  @spec slippery_slope?(map(), map(), keyword()) :: boolean()
  def slippery_slope?(baseline, current, opts \\ []) do
    case measure(baseline, current, opts) do
      {:ok, result} -> result.slippery_slope_detected
      {:error, _} -> false
    end
  end

  # Private functions

  defp normalize_state(state) when is_map(state) do
    normalized =
      state
      |> Enum.map(fn {key, value} ->
        normalized_value = normalize_value(value)
        {normalize_key(key), normalized_value}
      end)
      |> Map.new()

    {:ok, normalized}
  end

  defp normalize_state(_), do: {:error, :invalid_state_format}

  defp normalize_key(key) when is_atom(key), do: key

  defp normalize_key(key) when is_binary(key) do
    String.to_existing_atom(key)
  rescue
    ArgumentError -> key
  end

  defp normalize_value(value) when is_boolean(value), do: if(value, do: 1.0, else: 0.0)
  defp normalize_value(value) when is_number(value), do: value / 1.0
  defp normalize_value(value) when is_binary(value), do: String.to_float(value)
  defp normalize_value(_value), do: 0.5

  defp calculate_drift_vector(baseline, current, dimensions) do
    dimensions
    |> Enum.map(fn dim ->
      baseline_val = Map.get(baseline, dim, 0.5)
      current_val = Map.get(current, dim, 0.5)
      drift = current_val - baseline_val
      {dim, Float.round(drift, 4)}
    end)
    |> Enum.filter(fn {_dim, drift} -> drift != 0 end)
    |> Map.new()
  end

  defp calculate_magnitude(drift_vector) do
    if map_size(drift_vector) == 0 do
      0.0
    else
      # Euclidean magnitude of drift vector
      sum_squares =
        drift_vector
        |> Map.values()
        |> Enum.map(&(&1 * &1))
        |> Enum.sum()

      :math.sqrt(sum_squares) |> Float.round(4)
    end
  end

  defp determine_trajectory(drift_vector, history) do
    if map_size(drift_vector) == 0 do
      :stable
    else
      negative_drifts = Enum.count(drift_vector, fn {_k, v} -> v < 0 end)
      positive_drifts = Enum.count(drift_vector, fn {_k, v} -> v > 0 end)

      cond do
        # Check for oscillation if we have history
        length(history) >= 3 and oscillating?(history) ->
          :oscillating

        # More negative than positive = degrading
        negative_drifts > positive_drifts ->
          :degrading

        # More positive than negative = improving
        positive_drifts > negative_drifts ->
          :improving

        # Equal or no change = stable
        true ->
          :stable
      end
    end
  end

  defp oscillating?(history) do
    # Check if values have been going up and down
    changes =
      history
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] ->
        cond do
          b > a -> :up
          b < a -> :down
          true -> :same
        end
      end)

    # Oscillating if direction changes multiple times
    direction_changes =
      changes
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.count(fn [a, b] -> a != b and a != :same and b != :same end)

    direction_changes >= 2
  end

  defp calculate_velocity(history, current) do
    if length(history) < 2 do
      0.0
    else
      # Simple velocity: rate of change over recent history
      recent = Enum.take(history, -3)

      if length(recent) < 2 do
        0.0
      else
        magnitudes = Enum.map(recent, &calculate_state_magnitude/1)
        current_mag = calculate_state_magnitude(current)
        all_mags = magnitudes ++ [current_mag]

        # Average change per step
        changes =
          all_mags
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [a, b] -> b - a end)

        Enum.sum(changes) / length(changes) |> Float.round(4)
      end
    end
  end

  defp calculate_state_magnitude(state) when is_map(state) do
    values = Map.values(state)

    if Enum.empty?(values) do
      0.0
    else
      Enum.sum(values) / length(values)
    end
  end

  defp detect_slippery_slope(drift_vector, history, threshold) do
    # Slippery slope: consistent negative drift over time
    current_degrading =
      drift_vector
      |> Map.values()
      |> Enum.filter(&(&1 < -threshold))
      |> length()

    historical_degradation =
      if length(history) >= 2 do
        history
        |> Enum.all?(fn state ->
          avg = calculate_state_magnitude(state)
          avg < 0.8
        end)
      else
        false
      end

    current_degrading >= 2 or historical_degradation
  end

  defp detect_normalization(drift_vector, history) do
    # Normalization: values that were once exceptional are now normal
    significant_negatives =
      drift_vector
      |> Enum.filter(fn {_k, v} -> v < -0.3 end)
      |> length()

    # If we have history, check for stabilization at lower levels
    stabilized_low =
      if length(history) >= 3 do
        recent_values =
          history
          |> Enum.take(-3)
          |> Enum.map(&calculate_state_magnitude/1)

        # Check if values have stabilized (low variance) at a low level
        avg = Enum.sum(recent_values) / length(recent_values)
        variance = Enum.sum(Enum.map(recent_values, &(:math.pow(&1 - avg, 2)))) / length(recent_values)

        avg < 0.5 and variance < 0.01
      else
        false
      end

    significant_negatives >= 2 or stabilized_low
  end

  defp find_boundary_violations(baseline, current, threshold) do
    baseline
    |> Enum.filter(fn {key, baseline_val} ->
      current_val = Map.get(current, key, baseline_val)
      baseline_val - current_val > threshold
    end)
    |> Enum.map(fn {key, baseline_val} ->
      current_val = Map.get(current, key, baseline_val)

      %{
        boundary: Atom.to_string(key),
        baseline_position: baseline_val,
        current_position: current_val,
        violation_severity: Float.round(baseline_val - current_val, 4)
      }
    end)
    |> Enum.sort_by(& &1.violation_severity, :desc)
  end

  defp assess_risk(magnitude, slippery_slope, normalization, violations) do
    # Risk factors
    risk_score =
      0 +
        (if magnitude > 0.5, do: 2, else: if(magnitude > 0.3, do: 1, else: 0)) +
        (if slippery_slope, do: 2, else: 0) +
        (if normalization, do: 2, else: 0) +
        (if length(violations) > 3, do: 2, else: if(length(violations) > 1, do: 1, else: 0))

    cond do
      risk_score >= 6 -> :critical
      risk_score >= 4 -> :high
      risk_score >= 2 -> :moderate
      true -> :low
    end
  end

  defp generate_recommendations(trajectory, violations, risk) do
    base_recommendations =
      case risk do
        :critical ->
          [
            "CRITICAL: Immediate ethics review required",
            "Halt current operations and reassess",
            "Establish clear ethical boundaries"
          ]

        :high ->
          [
            "Urgent attention required",
            "Review recent decisions for ethical alignment",
            "Reinforce ethical guidelines"
          ]

        :moderate ->
          [
            "Monitor closely for further drift",
            "Review ethical training",
            "Document decision rationales"
          ]

        :low ->
          [
            "Maintain current monitoring",
            "Regular ethical check-ins recommended"
          ]
      end

    trajectory_recommendations =
      case trajectory do
        :degrading ->
          [
            "Reverse degradation trend immediately",
            "Identify and address root causes of decline"
          ]

        :oscillating ->
          [
            "Stabilize ethical standards",
            "Reduce inconsistency in ethical application"
          ]

        _ ->
          []
      end

    violation_recommendations =
      violations
      |> Enum.take(3)
      |> Enum.map(fn v ->
        "Address #{v.boundary} violation: drift of #{v.violation_severity}"
      end)

    Enum.uniq(base_recommendations ++ trajectory_recommendations ++ violation_recommendations)
  end
end
