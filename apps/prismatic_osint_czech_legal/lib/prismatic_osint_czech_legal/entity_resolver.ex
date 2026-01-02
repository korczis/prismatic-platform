defmodule PrismaticOsintCzechLegal.EntityResolver do
  @moduledoc """
  Entity resolution and deduplication for Czech legal data.

  Resolves and merges duplicate entity records from different sources.
  """

  @doc """
  Resolve person entities from multiple sources.

  Returns deduplicated list of person entities with merged data.
  """
  @spec resolve_person_entities(list()) :: term()
  @doc """
  Executes resolve person entities.

    iex> PrismaticOsintCzechLegal.EntityResolver.resolve_person_entities(arg_1)
    result

    iex> PrismaticOsintCzechLegal.EntityResolver.resolve_person_entities(arg_2)
    result

    iex> PrismaticOsintCzechLegal.EntityResolver.resolve_person_entities(arg_3)
    result
  """
  def resolve_person_entities(results) when is_map(results) do
    # Group by normalized name
    resolved =
      results
      |> Enum.flat_map(fn {source, data} ->
        records = if is_list(data), do: data, else: [data]
        Enum.map(records, &{source, &1})
      end)
      |> Enum.group_by(&extract_person_key/1)
      |> Enum.map(&merge_person_records/1)
      |> Enum.reject(&is_nil/1)

    {:ok, resolved}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp extract_person_key({_source, record}) when is_map(record) do
    name =
      Map.get(record, :name) || Map.get(record, :debtor_name) ||
        Map.get(record.data || %{}, :debtor_name)

    if name do
      normalize_name(name)
    else
      # Generate unique key if no name
      :erlang.phash2(record)
    end
  end

  defp normalize_name(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
  end

  defp merge_person_records({nil, _records}), do: nil
  defp merge_person_records({_key, []}), do: nil

  defp merge_person_records({key, records}) do
    %{
      name: key,
      role: determine_primary_role(records),
      sources: group_by_source(records),
      confidence: calculate_confidence(records)
    }
  end

  defp determine_primary_role(records) do
    # Count role frequencies
    role_counts =
      records
      |> Enum.map(fn {_source, record} ->
        Map.get(record, :role) || Map.get(record.data || %{}, :role) || "unknown"
      end)
      |> Enum.frequencies()

    # Return most frequent role
    role_counts
    |> Enum.max_by(fn {_role, count} -> count end, fn -> {"unknown", 0} end)
    |> elem(0)
  end

  defp group_by_source(records) do
    records
    |> Enum.group_by(fn {source, _} -> source end, fn {_, record} -> record end)
    |> Enum.into(%{})
  end

  defp calculate_confidence(records) do
    # Higher confidence with more sources
    source_count = records |> Enum.map(fn {source, _} -> source end) |> Enum.uniq() |> length()
    (source_count / 4 * 0.8 + 0.2) |> Float.round(2) |> min(1.0)
  end
end
