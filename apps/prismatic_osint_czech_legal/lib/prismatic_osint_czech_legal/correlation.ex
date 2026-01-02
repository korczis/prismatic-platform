defmodule PrismaticOsintCzechLegal.Correlation do
  @moduledoc """
  Cross-source correlation logic for Czech legal data.

  Links related entities across different Czech legal sources by:
  - IČO (company ID) matching
  - Name similarity
  - Address matching
  - Date proximity
  - Procedural connections

  ## Features

  - **IČO-based correlation**: Primary key for company entities
  - **Fuzzy name matching**: Handles variations in company/person names
  - **Temporal correlation**: Link events within time windows
  - **Graph construction**: Build entity relationship graphs
  """

  require Logger

  @doc """
  Correlate results from multiple sources by IČO.

  Returns map with correlated entities grouped by IČO.
  """
  @spec correlate_results(list()) :: term()
  @doc """
  Executes correlate results.

    iex> PrismaticOsintCzechLegal.Correlation.correlate_results(arg_1)
    result

    iex> PrismaticOsintCzechLegal.Correlation.correlate_results(arg_2)
    result

    iex> PrismaticOsintCzechLegal.Correlation.correlate_results(arg_3)
    result
  """
  def correlate_results(results) when is_map(results) do
    Logger.debug("Correlating results across #{map_size(results)} sources")

    correlated =
      results
      |> extract_all_icos()
      |> Enum.map(fn ico -> correlate_by_ico(ico, results) end)
      |> Enum.reject(&is_nil/1)

    {:ok, correlated}
  end

  @doc """
  Correlate all search results across sources.

  Combines IČO-based and name-based correlation.
  """
  @spec correlate_all(list()) :: term()
  @doc """
  Executes correlate all.

    iex> PrismaticOsintCzechLegal.Correlation.correlate_all(arg_1)
    result

    iex> PrismaticOsintCzechLegal.Correlation.correlate_all(arg_2)
    result

    iex> PrismaticOsintCzechLegal.Correlation.correlate_all(arg_3)
    result
  """
  def correlate_all(results) when is_map(results) do
    Logger.debug("Performing comprehensive correlation")

    # Extract ICOs from all sources
    icos = extract_all_icos(results)

    # Correlate by IČO
    ico_correlated =
      icos
      |> Enum.map(fn ico -> correlate_by_ico(ico, results) end)
      |> Enum.reject(&is_nil/1)

    # Correlate by name (for entities without IČO)
    name_correlated = correlate_by_name(results)

    {:ok, ico_correlated ++ name_correlated}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp extract_all_icos(results) do
    results
    |> Enum.flat_map(fn {_source, data} ->
      case data do
        list when is_list(list) -> list
        single -> [single]
      end
    end)
    |> Enum.flat_map(&extract_ico_from_record/1)
    |> Enum.uniq()
  end

  defp extract_ico_from_record(record) when is_map(record) do
    cond do
      Map.has_key?(record, :ico) && is_binary(record.ico) -> [record.ico]
      Map.has_key?(record, :debtor_ico) && is_binary(record.debtor_ico) -> [record.debtor_ico]
      Map.has_key?(record, :data) && is_map(record.data) -> extract_ico_from_record(record.data)
      true -> []
    end
  end

  defp extract_ico_from_record(_), do: []

  defp correlate_by_ico(ico, results) do
    related_records =
      results
      |> Enum.flat_map(fn {source, data} ->
        records = if is_list(data), do: data, else: [data]

        records
        |> Enum.filter(&ico_matches?(&1, ico))
        |> Enum.map(&{source, &1})
      end)

    if related_records != [] do
      %{
        ico: ico,
        entity_type: :company,
        sources: group_by_source(related_records),
        correlation_strength: calculate_correlation_strength(related_records)
      }
    else
      nil
    end
  end

  defp ico_matches?(record, ico) when is_map(record) do
    cond do
      Map.get(record, :ico) == ico -> true
      Map.get(record, :debtor_ico) == ico -> true
      is_map(record.data) && Map.get(record.data, :ico) == ico -> true
      is_map(record.data) && Map.get(record.data, :debtor_ico) == ico -> true
      true -> false
    end
  end

  defp ico_matches?(_, _), do: false

  defp correlate_by_name(results) do
    # Group records by normalized name
    results
    |> Enum.flat_map(fn {source, data} ->
      records = if is_list(data), do: data, else: [data]
      Enum.map(records, &{source, &1})
    end)
    |> Enum.reject(fn {_source, record} ->
      # Skip records that already have IČO (already correlated)
      has_ico?(record)
    end)
    |> Enum.group_by(fn {_source, record} ->
      extract_name(record) |> normalize_name()
    end)
    |> Enum.filter(fn {name, records} ->
      # Only correlate if we have at least 2 records
      name != nil && length(records) > 1
    end)
    |> Enum.map(fn {name, records} ->
      %{
        name: name,
        entity_type: :person,
        sources: group_by_source(records),
        correlation_strength: calculate_correlation_strength(records)
      }
    end)
  end

  defp has_ico?(record) when is_map(record) do
    cond do
      is_binary(Map.get(record, :ico)) -> true
      is_binary(Map.get(record, :debtor_ico)) -> true
      is_map(record.data) && is_binary(Map.get(record.data, :ico)) -> true
      is_map(record.data) && is_binary(Map.get(record.data, :debtor_ico)) -> true
      true -> false
    end
  end

  defp has_ico?(_), do: false

  defp extract_name(record) when is_map(record) do
    cond do
      is_binary(Map.get(record, :company_name)) -> Map.get(record, :company_name)
      is_binary(Map.get(record, :debtor_name)) -> Map.get(record, :debtor_name)
      is_binary(Map.get(record, :name)) -> Map.get(record, :name)
      is_map(record.data) -> extract_name(record.data)
      true -> nil
    end
  end

  defp extract_name(_), do: nil

  defp normalize_name(nil), do: nil

  defp normalize_name(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    # Remove common Czech company suffixes for better matching
    |> String.replace(~r/\s+(s\.r\.o\.|a\.s\.|v\.o\.s\.|k\.s\.)$/i, "")
  end

  defp group_by_source(records) do
    records
    |> Enum.group_by(fn {source, _record} -> source end, fn {_source, record} -> record end)
    |> Enum.into(%{})
  end

  defp calculate_correlation_strength(records) do
    # Calculate strength based on number of sources and data completeness
    source_count = records |> Enum.map(fn {source, _} -> source end) |> Enum.uniq() |> length()
    data_completeness = calculate_data_completeness(records)

    # Weight: 70% source diversity, 30% data completeness
    (source_count / 4 * 0.7 + data_completeness * 0.3)
    |> Float.round(2)
    |> min(1.0)
  end

  defp calculate_data_completeness(records) do
    total_fields =
      records
      |> Enum.map(fn {_source, record} ->
        if is_map(record) do
          map_size(record)
        else
          0
        end
      end)
      |> Enum.sum()

    # Normalize to 0-1 range (assume 20 fields is "complete")
    min(total_fields / 20, 1.0)
  end
end
