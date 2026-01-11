defmodule PrismaticNabla.Connectors.L11PatternConnector do
  @moduledoc """
  L11 Pattern Recognition Connector for Dark Ops integration.

  Provides specialized interface to Level 11 (Pattern Recognition) for
  detecting crisis signatures and structural instability patterns.
  This level identifies recurring patterns that indicate systemic issues.

  ## Dark Ops Role

  L11 recognizes patterns that signal approaching or active ∇∞ states:
  - Escalation spirals
  - Fragmentation cascades
  - Authority loops
  - Communication breakdowns
  - Optimization paradoxes

  ## Pattern Categories

  | Category | Description | ∇∞ Indicator |
  |----------|-------------|--------------|
  | Crisis | Active instability | Strong |
  | Instability | Approaching crisis | Medium |
  | Dysfunction | Systemic issues | Medium |
  | Conflict | Unresolved tensions | Weak |
  | Anomaly | Unusual patterns | Variable |

  ## Usage

      {:ok, result} = L11PatternConnector.recognize(input, context)
      crisis_patterns = L11PatternConnector.crisis_patterns(result)

  """

  alias PrismaticNabla.Core.LevelCoordinator

  require Logger

  @type pattern :: %{
          id: String.t(),
          type: pattern_type(),
          category: category(),
          severity: severity(),
          description: String.t(),
          entities: [String.t()],
          confidence: float(),
          recurrence: non_neg_integer(),
          detected_at: DateTime.t()
        }

  @type pattern_type ::
          :escalation_spiral
          | :fragmentation_cascade
          | :authority_loop
          | :communication_breakdown
          | :optimization_paradox
          | :resource_depletion
          | :trust_erosion
          | :decision_paralysis
          | :custom

  @type category :: :crisis | :instability | :dysfunction | :conflict | :anomaly
  @type severity :: :low | :medium | :high | :critical

  @type recognition_result :: %{
          patterns: [pattern()],
          pattern_count: non_neg_integer(),
          crisis_signatures: [pattern()],
          pattern_density: float(),
          dark_ops_indicators: map()
        }

  @crisis_categories [:crisis, :instability]
  @critical_pattern_types [:escalation_spiral, :fragmentation_cascade, :authority_loop]

  @doc """
  Recognizes patterns in input for Dark Ops analysis.
  """
  @spec recognize(term(), map()) :: {:ok, recognition_result()} | {:error, term()}
  def recognize(input, context \\ %{}) do
    context = Map.put(context, :mode, :dark_ops)

    case LevelCoordinator.process_level(11, input, context: context) do
      {:ok, %{output: output}} ->
        result = enrich_for_dark_ops(output)
        {:ok, result}

      {:error, reason} ->
        {:error, {:l11_recognition_failed, reason}}
    end
  rescue
    e -> {:error, {:l11_exception, e}}
  end

  @doc """
  Extracts crisis-indicating patterns.

  Returns patterns in crisis or instability categories, or
  patterns of critical types regardless of category.
  """
  @spec crisis_patterns(recognition_result()) :: [pattern()]
  def crisis_patterns(%{patterns: patterns}) do
    Enum.filter(patterns, fn p ->
      Map.get(p, :category) in @crisis_categories or
        Map.get(p, :type) in @critical_pattern_types or
        Map.get(p, :severity) == :critical
    end)
  end

  def crisis_patterns(_), do: []

  @doc """
  Calculates pattern density - concentration of problematic patterns.

  High density (> 0.5) indicates systemic issues approaching ∇∞.
  """
  @spec pattern_density(recognition_result()) :: float()
  def pattern_density(%{patterns: patterns}) when is_list(patterns) do
    if Enum.empty?(patterns) do
      0.0
    else
      crisis = length(crisis_patterns(%{patterns: patterns}))
      total = length(patterns)

      base_density = crisis / total

      # Amplify if critical patterns present
      critical_count = Enum.count(patterns, &(Map.get(&1, :severity) == :critical))
      amplification = 1.0 + critical_count * 0.1

      Float.round(min(1.0, base_density * amplification), 4)
    end
  end

  def pattern_density(_), do: 0.0

  @doc """
  Checks if pattern state indicates ∇∞.
  """
  @spec nabla_infinity?(recognition_result()) :: boolean()
  def nabla_infinity?(result) do
    crisis = crisis_patterns(result)

    length(crisis) >= 3 or
      pattern_density(result) > 0.5 or
      Enum.any?(crisis, &(Map.get(&1, :type) == :escalation_spiral))
  end

  @doc """
  Analyzes pattern recurrence to identify systemic issues.

  Recurring patterns indicate structural problems rather than
  isolated incidents.
  """
  @spec recurrence_analysis(recognition_result()) :: map()
  def recurrence_analysis(%{patterns: patterns}) do
    recurring =
      Enum.filter(patterns, fn p ->
        Map.get(p, :recurrence, 0) > 1
      end)

    type_recurrence =
      recurring
      |> Enum.group_by(&Map.get(&1, :type))
      |> Map.new(fn {type, items} ->
        total_recurrence = Enum.sum(Enum.map(items, &Map.get(&1, :recurrence, 1)))
        {type, total_recurrence}
      end)

    %{
      recurring_count: length(recurring),
      systemic: length(recurring) >= 2,
      most_recurring: find_most_recurring(recurring),
      type_distribution: type_recurrence
    }
  end

  def recurrence_analysis(_), do: %{recurring_count: 0, systemic: false}

  @doc """
  Detects escalation spirals - patterns that amplify themselves.

  Escalation spirals are strong ∇∞ indicators as they represent
  feedback loops that resist intervention.
  """
  @spec detect_escalation_spirals([pattern()]) :: [pattern()]
  def detect_escalation_spirals(patterns) when is_list(patterns) do
    Enum.filter(patterns, fn p ->
      Map.get(p, :type) == :escalation_spiral or
        (Map.get(p, :recurrence, 0) > 2 and
           Map.get(p, :severity) in [:high, :critical])
    end)
  end

  def detect_escalation_spirals(_), do: []

  @doc """
  Groups patterns by affected entities to identify hotspots.
  """
  @spec entity_hotspots([pattern()]) :: map()
  def entity_hotspots(patterns) when is_list(patterns) do
    patterns
    |> Enum.flat_map(fn p ->
      entities = Map.get(p, :entities, [])
      Enum.map(entities, fn e -> {e, p} end)
    end)
    |> Enum.group_by(fn {entity, _} -> entity end, fn {_, pattern} -> pattern end)
    |> Enum.filter(fn {_, patterns} -> length(patterns) >= 2 end)
    |> Enum.sort_by(fn {_, patterns} -> -length(patterns) end)
    |> Enum.take(5)
    |> Map.new(fn {entity, patterns} ->
      {entity,
       %{
         pattern_count: length(patterns),
         severity_max: max_severity(patterns),
         types: Enum.uniq(Enum.map(patterns, &Map.get(&1, :type)))
       }}
    end)
  end

  def entity_hotspots(_), do: %{}

  # ===========================================================================
  # Private
  # ===========================================================================

  defp enrich_for_dark_ops(output) when is_map(output) do
    patterns = Map.get(output, :patterns, [])
    count = Map.get(output, :pattern_count, length(patterns))

    crisis = crisis_patterns(%{patterns: patterns})
    density = pattern_density(%{patterns: patterns})
    spirals = detect_escalation_spirals(patterns)

    dark_ops_indicators = %{
      pattern_density: density,
      crisis_pattern_count: length(crisis),
      escalation_spirals: length(spirals),
      recurrence_analysis: recurrence_analysis(%{patterns: patterns}),
      entity_hotspots: entity_hotspots(patterns),
      nabla_infinity_risk: calculate_risk(crisis, density, spirals)
    }

    %{
      patterns: patterns,
      pattern_count: count,
      crisis_signatures: crisis,
      pattern_density: density,
      dark_ops_indicators: dark_ops_indicators
    }
  end

  defp enrich_for_dark_ops(_),
    do: %{
      patterns: [],
      pattern_count: 0,
      crisis_signatures: [],
      pattern_density: 0.0,
      dark_ops_indicators: %{pattern_density: 0.0, nabla_infinity_risk: :low}
    }

  defp calculate_risk(crisis_patterns, density, spirals) do
    crisis_count = length(crisis_patterns)
    spiral_count = length(spirals)

    cond do
      spiral_count >= 2 or (crisis_count >= 5 and density > 0.6) -> :critical
      spiral_count >= 1 or crisis_count >= 3 or density > 0.5 -> :high
      crisis_count >= 2 or density > 0.3 -> :medium
      true -> :low
    end
  end

  defp find_most_recurring(recurring_patterns) do
    if Enum.empty?(recurring_patterns) do
      nil
    else
      recurring_patterns
      |> Enum.max_by(&Map.get(&1, :recurrence, 0))
      |> Map.take([:type, :recurrence, :severity])
    end
  end

  defp max_severity(patterns) do
    severities = Enum.map(patterns, &Map.get(&1, :severity, :low))

    cond do
      :critical in severities -> :critical
      :high in severities -> :high
      :medium in severities -> :medium
      true -> :low
    end
  end
end
