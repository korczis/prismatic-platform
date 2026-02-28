defmodule AppAiTransparency.DataProvenance do
  @moduledoc """
  Data provenance tracking with ETS-backed storage.

  Tracks data lineage including sources, transformations, and metadata
  for full traceability of data through AI systems. Supports provenance
  chains, lineage queries, and validation.
  """

  @table :ai_transparency_provenance

  @doc """
  Initializes the ETS table for provenance storage.

  Creates the table if it does not already exist. Safe to call multiple times.
  """
  @spec init() :: :ok
  def init do
    ensure_table()
    :ok
  end

  @doc """
  Tracks a data transformation by recording provenance information.

  The spec must include:
  - `:entity_id` - unique identifier for the data entity
  - `:source` - origin of the data
  - `:transformations` - list of transformation maps applied to the data

  Returns `{:ok, record}` with the persisted provenance record,
  or `{:error, reason}` on validation failure.
  """
  @spec track(map()) :: {:ok, map()} | {:error, term()}
  def track(spec) do
    with :ok <- validate(spec) do
      record = %{
        entity_id: spec.entity_id,
        source: spec.source,
        transformations: Map.get(spec, :transformations, []),
        metadata: Map.get(spec, :metadata, %{}),
        tracked_at: DateTime.utc_now(),
        id: "prov_#{System.unique_integer([:positive])}"
      }

      ensure_table()
      ets_insert(spec.entity_id, record)
      {:ok, record}
    end
  end

  @doc """
  Retrieves the provenance record for an entity by its ID.

  Returns `{:ok, record}` if found, or `{:error, :not_found}` otherwise.
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(entity_id) do
    ensure_table()

    case ets_lookup(entity_id) do
      [{^entity_id, record}] -> {:ok, record}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all tracked provenance records, optionally filtered.

  Supports filtering by `:source` and `:entity_id` prefix.
  Returns `{:ok, records}` with a list of matching records.
  """
  @spec list(keyword()) :: {:ok, [map()]}
  def list(opts \\ []) do
    ensure_table()
    source_filter = Keyword.get(opts, :source)
    prefix_filter = Keyword.get(opts, :entity_id_prefix)

    records =
      ets_tab2list()
      |> Enum.map(fn {_key, record} -> record end)
      |> maybe_filter_by_source(source_filter)
      |> maybe_filter_by_prefix(prefix_filter)
      |> Enum.sort_by(fn r -> r.tracked_at end, {:desc, DateTime})

    {:ok, records}
  end

  @doc """
  Returns the full lineage chain for an entity.

  Follows the provenance chain from the entity back to its original source,
  collecting all transformation steps along the way.
  """
  @spec lineage(String.t()) :: {:ok, [map()]} | {:error, :not_found}
  def lineage(entity_id) do
    case get(entity_id) do
      {:ok, record} ->
        chain = build_lineage_chain(record, [record])
        {:ok, chain}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Validates a provenance specification.

  Checks that all required fields are present and correctly typed.
  Returns `:ok` on success or `{:error, reason}` on failure.
  """
  @spec validate(map()) :: :ok | {:error, term()}
  def validate(spec) do
    cond do
      not Map.has_key?(spec, :entity_id) ->
        {:error, :missing_entity_id}

      not Map.has_key?(spec, :source) ->
        {:error, :missing_source}

      not is_binary(Map.get(spec, :entity_id)) ->
        {:error, :invalid_entity_id}

      Map.has_key?(spec, :transformations) and not is_list(Map.get(spec, :transformations)) ->
        {:error, :invalid_transformations}

      true ->
        :ok
    end
  end

  # Private helpers - ETS operations with automatic table recovery

  @spec ensure_table() :: :ok
  defp ensure_table do
    try do
      :ets.new(@table, [:named_table, :set, :public])
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  @spec ets_insert(String.t(), map()) :: true
  defp ets_insert(key, record) do
    :ets.insert(@table, {key, record})
  rescue
    ArgumentError ->
      ensure_table()
      :ets.insert(@table, {key, record})
  end

  @spec ets_lookup(String.t()) :: [{String.t(), map()}]
  defp ets_lookup(key) do
    :ets.lookup(@table, key)
  rescue
    ArgumentError ->
      ensure_table()
      :ets.lookup(@table, key)
  end

  @spec ets_tab2list() :: [{String.t(), map()}]
  defp ets_tab2list do
    :ets.tab2list(@table)
  rescue
    ArgumentError ->
      ensure_table()
      :ets.tab2list(@table)
  end

  @spec maybe_filter_by_source([map()], term()) :: [map()]
  defp maybe_filter_by_source(records, nil), do: records

  defp maybe_filter_by_source(records, source) do
    Enum.filter(records, fn r -> r.source == source end)
  end

  @spec maybe_filter_by_prefix([map()], String.t() | nil) :: [map()]
  defp maybe_filter_by_prefix(records, nil), do: records

  defp maybe_filter_by_prefix(records, prefix) do
    Enum.filter(records, fn r -> String.starts_with?(r.entity_id, prefix) end)
  end

  @spec build_lineage_chain(map(), [map()]) :: [map()]
  defp build_lineage_chain(record, acc) do
    parent_id = Map.get(record, :parent_entity_id)

    if parent_id do
      case get(parent_id) do
        {:ok, parent} -> build_lineage_chain(parent, acc ++ [parent])
        {:error, :not_found} -> acc
      end
    else
      acc
    end
  end
end
