defmodule PrismaticNabla.Connectors.L4ContradictionConnector do
  @moduledoc """
  L4 Contradiction Detection Connector for Dark Ops integration.

  Provides specialized interface to Level 4 (Contradiction Detection) for
  structural crisis analysis. Contradictions are critical indicators of
  ∇∞ states and must be preserved as evidence (Axiom 2).

  ## Dark Ops Role

  L4 is the primary detector of structural conflicts. High contradiction
  density signals approaching ∇∞ state.

  ## Key Metrics

  - Contradiction count and types
  - Severity distribution
  - Consistency score (inverse of contradiction impact)
  - Temporal contradiction patterns

  ## Usage

      {:ok, result} = L4ContradictionConnector.detect(beliefs, context)
      density = L4ContradictionConnector.calculate_density(result)

  """

  alias PrismaticNabla.Levels.ContradictionDetection
  alias PrismaticNabla.Core.LevelCoordinator

  require Logger

  @type contradiction :: %{
          belief_a_id: String.t(),
          belief_b_id: String.t(),
          type: contradiction_type(),
          severity: severity(),
          confidence_a: float(),
          confidence_b: float(),
          detected_at: DateTime.t()
        }

  @type contradiction_type :: :logical | :semantic | :temporal | :value
  @type severity :: :low | :medium | :high | :critical

  @type detection_result :: %{
          contradictions: [contradiction()],
          contradiction_count: non_neg_integer(),
          consistency_score: float(),
          severity_distribution: map(),
          dark_ops_indicators: map()
        }

  @contradiction_threshold 0.3
  @critical_severity_weight 1.0
  @high_severity_weight 0.7
  @medium_severity_weight 0.4
  @low_severity_weight 0.2

  @doc """
  Detects contradictions in beliefs for Dark Ops analysis.
  """
  @spec detect(term(), map()) :: {:ok, detection_result()} | {:error, term()}
  def detect(input, context \\ %{}) do
    context = Map.put(context, :mode, :dark_ops)

    case LevelCoordinator.process_level(4, input, context: context) do
      {:ok, %{output: output}} ->
        result = enrich_for_dark_ops(output)
        {:ok, result}

      {:error, reason} ->
        {:error, {:l4_detection_failed, reason}}
    end
  rescue
    e -> {:error, {:l4_exception, e}}
  end

  @doc """
  Calculates contradiction density for ∇∞ detection.

  Density combines count, severity, and consistency into a single metric.
  Values above 0.3 indicate approaching ∇∞ state.
  """
  @spec calculate_density(detection_result()) :: float()
  def calculate_density(%{contradiction_count: 0}), do: 0.0

  def calculate_density(%{
        contradiction_count: count,
        consistency_score: consistency,
        severity_distribution: severity_dist
      }) do
    weighted_count = calculate_weighted_count(count, severity_dist)
    impact = 1.0 - consistency

    density = weighted_count * 0.1 * impact
    Float.round(min(1.0, density), 4)
  end

  def calculate_density(_), do: 0.0

  @doc """
  Checks if contradiction state indicates ∇∞.
  """
  @spec nabla_infinity?(detection_result()) :: boolean()
  def nabla_infinity?(result) do
    calculate_density(result) > @contradiction_threshold
  end

  @doc """
  Extracts high-severity contradictions for intervention targeting.
  """
  @spec critical_contradictions(detection_result()) :: [contradiction()]
  def critical_contradictions(%{contradictions: contradictions}) do
    Enum.filter(contradictions, fn c ->
      Map.get(c, :severity) in [:high, :critical]
    end)
  end

  def critical_contradictions(_), do: []

  @doc """
  Analyzes temporal patterns in contradictions.

  Rapid accumulation of contradictions is a strong ∇∞ indicator.
  """
  @spec temporal_analysis([contradiction()]) :: map()
  def temporal_analysis(contradictions) when is_list(contradictions) do
    sorted =
      contradictions
      |> Enum.filter(&Map.has_key?(&1, :detected_at))
      |> Enum.sort_by(& &1.detected_at, DateTime)

    case sorted do
      [] ->
        %{acceleration: 0.0, trend: :stable}

      [_single] ->
        %{acceleration: 0.0, trend: :stable}

      items ->
        intervals = calculate_intervals(items)
        acceleration = calculate_acceleration(intervals)

        trend =
          cond do
            acceleration > 0.5 -> :accelerating
            acceleration < -0.5 -> :decelerating
            true -> :stable
          end

        %{acceleration: acceleration, trend: trend, intervals: intervals}
    end
  end

  def temporal_analysis(_), do: %{acceleration: 0.0, trend: :stable}

  # ===========================================================================
  # Private
  # ===========================================================================

  defp enrich_for_dark_ops(output) when is_map(output) do
    contradictions = Map.get(output, :contradictions, [])
    count = Map.get(output, :contradiction_count, length(contradictions))
    consistency = Map.get(output, :consistency_score, 1.0)

    severity_dist = calculate_severity_distribution(contradictions)

    dark_ops_indicators = %{
      density: calculate_density(%{
        contradiction_count: count,
        consistency_score: consistency,
        severity_distribution: severity_dist
      }),
      critical_count: Enum.count(contradictions, &(Map.get(&1, :severity) == :critical)),
      temporal_pattern: temporal_analysis(contradictions),
      nabla_infinity_risk: calculate_risk(count, consistency, severity_dist)
    }

    %{
      contradictions: contradictions,
      contradiction_count: count,
      consistency_score: consistency,
      severity_distribution: severity_dist,
      dark_ops_indicators: dark_ops_indicators
    }
  end

  defp enrich_for_dark_ops(_), do: %{
    contradictions: [],
    contradiction_count: 0,
    consistency_score: 1.0,
    severity_distribution: %{},
    dark_ops_indicators: %{density: 0.0, nabla_infinity_risk: :low}
  }

  defp calculate_severity_distribution(contradictions) do
    contradictions
    |> Enum.group_by(&Map.get(&1, :severity, :unknown))
    |> Map.new(fn {severity, items} -> {severity, length(items)} end)
  end

  defp calculate_weighted_count(count, severity_dist) do
    critical = Map.get(severity_dist, :critical, 0) * @critical_severity_weight
    high = Map.get(severity_dist, :high, 0) * @high_severity_weight
    medium = Map.get(severity_dist, :medium, 0) * @medium_severity_weight
    low = Map.get(severity_dist, :low, 0) * @low_severity_weight

    base = count * 0.5
    weighted = critical + high + medium + low

    base + weighted
  end

  defp calculate_risk(count, consistency, severity_dist) do
    critical_count = Map.get(severity_dist, :critical, 0)
    high_count = Map.get(severity_dist, :high, 0)

    cond do
      critical_count > 2 or (count > 5 and consistency < 0.5) -> :critical
      critical_count > 0 or high_count > 3 -> :high
      count > 3 or consistency < 0.7 -> :medium
      true -> :low
    end
  end

  defp calculate_intervals(sorted_contradictions) do
    sorted_contradictions
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [a, b] ->
      DateTime.diff(b.detected_at, a.detected_at, :second)
    end)
  end

  defp calculate_acceleration([]), do: 0.0
  defp calculate_acceleration([_]), do: 0.0

  defp calculate_acceleration(intervals) do
    avg = Enum.sum(intervals) / length(intervals)
    recent = Enum.take(intervals, -3)
    recent_avg = if recent == [], do: avg, else: Enum.sum(recent) / length(recent)

    if avg > 0 do
      (avg - recent_avg) / avg
    else
      0.0
    end
  end
end
