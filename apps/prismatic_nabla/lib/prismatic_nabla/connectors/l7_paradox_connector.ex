defmodule PrismaticNabla.Connectors.L7ParadoxConnector do
  @moduledoc """
  L7 Paradox Mapping Connector for Dark Ops integration.

  Provides specialized interface to Level 7 (Paradox Mapping) for
  handling unresolvable contradictions. Unlike contradictions which
  may be resolved, paradoxes are structural tensions that must be
  held without forcing resolution.

  ## Dark Ops Role

  L7 identifies paradoxes that cannot and should not be "solved".
  High paradox count indicates fundamental structural issues that
  make optimization counterproductive (∇∞ state).

  ## Paradox Types

  - **Logical**: Self-referential impossibilities
  - **Practical**: Mutually exclusive requirements
  - **Value**: Conflicting ethical imperatives
  - **Temporal**: Time-inconsistent obligations

  ## Usage

      {:ok, result} = L7ParadoxConnector.map(contradictions, context)
      if L7ParadoxConnector.structural_crisis?(result), do: activate_dark_ops()

  """

  alias PrismaticNabla.Core.LevelCoordinator

  require Logger

  @type paradox :: %{
          id: String.t(),
          type: paradox_type(),
          poles: [pole()],
          tension_score: float(),
          resolvability: resolvability(),
          description: String.t(),
          detected_at: DateTime.t()
        }

  @type paradox_type :: :logical | :practical | :value | :temporal | :structural
  @type resolvability :: :resolvable | :manageable | :fundamental | :irreducible
  @type pole :: %{statement: String.t(), confidence: float()}

  @type mapping_result :: %{
          paradoxes: [paradox()],
          paradox_count: non_neg_integer(),
          tension_map: map(),
          structural_integrity: float(),
          dark_ops_indicators: map()
        }

  @paradox_threshold 5
  @critical_tension_threshold 0.8

  @doc """
  Maps paradoxes from contradiction data for Dark Ops analysis.
  """
  @spec map(term(), map()) :: {:ok, mapping_result()} | {:error, term()}
  def map(input, context \\ %{}) do
    context = Map.put(context, :mode, :dark_ops)

    case LevelCoordinator.process_level(7, input, context: context) do
      {:ok, %{output: output}} ->
        result = enrich_for_dark_ops(output)
        {:ok, result}

      {:error, reason} ->
        {:error, {:l7_mapping_failed, reason}}
    end
  rescue
    e -> {:error, {:l7_exception, e}}
  end

  @doc """
  Determines if paradox state indicates structural crisis.

  Structural crisis occurs when:
  - Paradox count exceeds threshold (5)
  - Multiple irreducible paradoxes exist
  - Overall tension score is critically high
  """
  @spec structural_crisis?(mapping_result()) :: boolean()
  def structural_crisis?(%{paradox_count: count}) when count > @paradox_threshold, do: true

  def structural_crisis?(%{paradoxes: paradoxes}) do
    irreducible_count =
      Enum.count(paradoxes, fn p ->
        Map.get(p, :resolvability) == :irreducible
      end)

    irreducible_count >= 2
  end

  def structural_crisis?(_), do: false

  @doc """
  Calculates aggregate tension score across all paradoxes.

  High tension (> 0.8) indicates ∇∞ state where small changes
  cause disproportionate system responses.
  """
  @spec aggregate_tension(mapping_result()) :: float()
  def aggregate_tension(%{paradoxes: []}) do
    0.0
  end

  def aggregate_tension(%{paradoxes: paradoxes}) do
    tensions = Enum.map(paradoxes, &Map.get(&1, :tension_score, 0.5))
    avg = Enum.sum(tensions) / length(tensions)

    # Weight by paradox count - more paradoxes amplify tension
    amplification = min(1.5, 1.0 + length(paradoxes) * 0.05)

    Float.round(min(1.0, avg * amplification), 4)
  end

  def aggregate_tension(_), do: 0.0

  @doc """
  Checks if aggregate tension indicates ∇∞.
  """
  @spec nabla_infinity?(mapping_result()) :: boolean()
  def nabla_infinity?(result) do
    aggregate_tension(result) > @critical_tension_threshold or
      structural_crisis?(result)
  end

  @doc """
  Extracts irreducible paradoxes - the core structural tensions.

  These cannot be resolved and must be accepted as system constraints.
  """
  @spec irreducible_paradoxes(mapping_result()) :: [paradox()]
  def irreducible_paradoxes(%{paradoxes: paradoxes}) do
    Enum.filter(paradoxes, fn p ->
      Map.get(p, :resolvability) in [:fundamental, :irreducible]
    end)
  end

  def irreducible_paradoxes(_), do: []

  @doc """
  Generates tension map showing relationships between paradoxes.

  Useful for understanding how paradoxes interact and amplify.
  """
  @spec build_tension_map([paradox()]) :: map()
  def build_tension_map(paradoxes) when is_list(paradoxes) do
    paradoxes
    |> Enum.with_index()
    |> Enum.map(fn {p, i} ->
      {"paradox_#{i}",
       %{
         type: Map.get(p, :type),
         tension: Map.get(p, :tension_score, 0.5),
         resolvability: Map.get(p, :resolvability),
         connections: find_connected_paradoxes(p, paradoxes)
       }}
    end)
    |> Map.new()
  end

  def build_tension_map(_), do: %{}

  # ===========================================================================
  # Private
  # ===========================================================================

  defp enrich_for_dark_ops(output) when is_map(output) do
    paradoxes = Map.get(output, :paradoxes, [])
    count = Map.get(output, :paradox_count, length(paradoxes))

    tension_map = build_tension_map(paradoxes)
    structural_integrity = calculate_structural_integrity(paradoxes)

    dark_ops_indicators = %{
      aggregate_tension: aggregate_tension(%{paradoxes: paradoxes}),
      structural_crisis: structural_crisis?(%{paradoxes: paradoxes, paradox_count: count}),
      irreducible_count: length(irreducible_paradoxes(%{paradoxes: paradoxes})),
      nabla_infinity_risk: calculate_risk(paradoxes, count)
    }

    %{
      paradoxes: paradoxes,
      paradox_count: count,
      tension_map: tension_map,
      structural_integrity: structural_integrity,
      dark_ops_indicators: dark_ops_indicators
    }
  end

  defp enrich_for_dark_ops(_),
    do: %{
      paradoxes: [],
      paradox_count: 0,
      tension_map: %{},
      structural_integrity: 1.0,
      dark_ops_indicators: %{aggregate_tension: 0.0, nabla_infinity_risk: :low}
    }

  defp calculate_structural_integrity(paradoxes) do
    if Enum.empty?(paradoxes) do
      1.0
    else
      base = 1.0 - length(paradoxes) * 0.05

      irreducible_penalty =
        paradoxes
        |> Enum.count(&(Map.get(&1, :resolvability) == :irreducible))
        |> Kernel.*(0.15)

      tension_penalty = aggregate_tension(%{paradoxes: paradoxes}) * 0.2

      Float.round(max(0.0, base - irreducible_penalty - tension_penalty), 4)
    end
  end

  defp calculate_risk(paradoxes, count) do
    irreducible_count = length(irreducible_paradoxes(%{paradoxes: paradoxes}))
    tension = aggregate_tension(%{paradoxes: paradoxes})

    cond do
      irreducible_count >= 3 or tension > 0.9 -> :critical
      irreducible_count >= 2 or tension > 0.7 or count > 7 -> :high
      irreducible_count >= 1 or tension > 0.5 or count > 4 -> :medium
      true -> :low
    end
  end

  defp find_connected_paradoxes(paradox, all_paradoxes) do
    paradox_poles = Map.get(paradox, :poles, [])
    paradox_statements = Enum.map(paradox_poles, &Map.get(&1, :statement, ""))

    all_paradoxes
    |> Enum.filter(fn p ->
      p != paradox and shares_concept?(p, paradox_statements)
    end)
    |> Enum.map(&Map.get(&1, :id))
  end

  defp shares_concept?(paradox, statements) do
    paradox_poles = Map.get(paradox, :poles, [])

    Enum.any?(paradox_poles, fn pole ->
      pole_statement = Map.get(pole, :statement, "")
      Enum.any?(statements, &conceptually_related?(&1, pole_statement))
    end)
  end

  defp conceptually_related?(s1, s2) when is_binary(s1) and is_binary(s2) do
    words1 = String.split(String.downcase(s1))
    words2 = String.split(String.downcase(s2))

    common = MapSet.intersection(MapSet.new(words1), MapSet.new(words2))
    MapSet.size(common) >= 2
  end

  defp conceptually_related?(_, _), do: false
end
