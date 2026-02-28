defmodule AppAiValueAlign.Reconciliation do
  @moduledoc """
  Value conflict resolution between competing value systems.

  When two value systems have conflicting dimension definitions or
  weights, this module provides reconciliation strategies.
  """

  alias AppAiValueAlign.ValueSystem

  @spec reconcile(ValueSystem.t(), ValueSystem.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def reconcile(system_a, system_b, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :weighted_average)

    case strategy do
      :weighted_average -> weighted_average_reconcile(system_a, system_b)
      :priority -> priority_reconcile(system_a, system_b)
      _ -> {:error, :unknown_strategy}
    end
  end

  @spec weighted_average_reconcile(ValueSystem.t(), ValueSystem.t()) :: {:ok, map()}
  defp weighted_average_reconcile(system_a, system_b) do
    dims_a = Map.new(system_a.dimensions, fn d -> {d.name, d} end)
    dims_b = Map.new(system_b.dimensions, fn d -> {d.name, d} end)

    all_names = MapSet.union(MapSet.new(Map.keys(dims_a)), MapSet.new(Map.keys(dims_b)))

    merged_dims =
      Enum.map(all_names, fn name ->
        dim_a = Map.get(dims_a, name)
        dim_b = Map.get(dims_b, name)
        merge_dimension(dim_a, dim_b)
      end)

    # Normalize weights
    total_weight = Enum.reduce(merged_dims, 0.0, fn d, acc -> acc + d.weight end)

    normalized =
      if total_weight > 0 do
        Enum.map(merged_dims, fn d -> %{d | weight: Float.round(d.weight / total_weight, 4)} end)
      else
        merged_dims
      end

    {:ok,
     %{
       strategy: :weighted_average,
       dimensions: normalized,
       sources: [system_a.id, system_b.id],
       conflicts: find_conflicts(dims_a, dims_b)
     }}
  end

  @spec priority_reconcile(ValueSystem.t(), ValueSystem.t()) :: {:ok, map()}
  defp priority_reconcile(system_a, _system_b) do
    {:ok,
     %{
       strategy: :priority,
       dimensions: system_a.dimensions,
       sources: [system_a.id],
       conflicts: []
     }}
  end

  @spec merge_dimension(map() | nil, map() | nil) :: map()
  defp merge_dimension(nil, dim_b), do: dim_b
  defp merge_dimension(dim_a, nil), do: dim_a

  defp merge_dimension(dim_a, dim_b) do
    %{
      name: dim_a.name,
      weight: (dim_a.weight + dim_b.weight) / 2.0,
      ideal: (dim_a.ideal + dim_b.ideal) / 2.0,
      tolerance: max(dim_a.tolerance, dim_b.tolerance)
    }
  end

  @spec find_conflicts(map(), map()) :: [map()]
  defp find_conflicts(dims_a, dims_b) do
    shared_keys = MapSet.intersection(MapSet.new(Map.keys(dims_a)), MapSet.new(Map.keys(dims_b)))

    Enum.flat_map(shared_keys, fn name ->
      a = dims_a[name]
      b = dims_b[name]

      if abs(a.ideal - b.ideal) > 0.1 or abs(a.weight - b.weight) > 0.1 do
        [
          %{
            dimension: name,
            ideal_diff: abs(a.ideal - b.ideal),
            weight_diff: abs(a.weight - b.weight)
          }
        ]
      else
        []
      end
    end)
  end
end
