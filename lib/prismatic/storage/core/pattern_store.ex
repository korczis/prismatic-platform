defmodule Prismatic.Storage.Core.PatternStore do
  @moduledoc """
  Pattern storage service for managing code patterns, templates, and reusable components.

  This module provides centralized storage and retrieval of patterns used across
  the platform including code generation templates, architectural patterns,
  and configuration patterns.
  """

  use GenServer

  require Logger

  @type pattern_id :: String.t()
  @type pattern_type :: atom()
  @type pattern_data :: map()
  @type search_options :: keyword()

  # Client API

  @doc """
  Starts the PatternStore GenServer.
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a pattern in the pattern store.
  """
  @spec store_pattern(pattern_id(), pattern_type(), pattern_data()) :: :ok | {:error, term()}
  def store_pattern(pattern_id, pattern_type, pattern_data) do
    GenServer.call(__MODULE__, {:store_pattern, pattern_id, pattern_type, pattern_data}, 5_000)
  end

  @doc """
  Retrieves a pattern by ID.
  """
  @spec get_pattern(pattern_id()) :: {:ok, pattern_data()} | {:error, :not_found}
  def get_pattern(pattern_id) do
    GenServer.call(__MODULE__, {:get_pattern, pattern_id}, 5_000)
  end

  @doc """
  Lists patterns by type.
  """
  @spec list_patterns(pattern_type(), search_options()) :: {:ok, [pattern_data()]} | {:error, term()}
  def list_patterns(pattern_type, opts \\ []) do
    GenServer.call(__MODULE__, {:list_patterns, pattern_type, opts}, 5_000)
  end

  @doc """
  Searches patterns by criteria.
  """
  @spec search_patterns(map(), search_options()) :: {:ok, [pattern_data()]} | {:error, term()}
  def search_patterns(criteria, opts \\ []) do
    GenServer.call(__MODULE__, {:search_patterns, criteria, opts}, 5_000)
  end

  @doc """
  Deletes a pattern from the store.
  """
  @spec delete_pattern(pattern_id()) :: :ok | {:error, :not_found}
  def delete_pattern(pattern_id) do
    GenServer.call(__MODULE__, {:delete_pattern, pattern_id}, 5_000)
  end

  @doc """
  Gets store statistics and status.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("Starting PatternStore with options: #{inspect(opts)}")

    # Initialize ETS table for pattern storage
    table_name = :pattern_store_table
    ets_table = :ets.new(table_name, [
      :set,
      :protected,
      {:read_concurrency, true}
    ])

    state = %{
      ets_table: ets_table,
      pattern_count: 0,
      patterns_by_type: %{},
      last_access: nil,
      store_started: DateTime.utc_now() |> DateTime.truncate(:second),
      options: opts
    }

    # Load initial patterns if configured
    case Keyword.get(opts, :initial_patterns) do
      patterns when is_list(patterns) ->
        load_initial_patterns(state, patterns)
      _ ->
        {:ok, state}
    end
  end

  @impl true
  def handle_call({:store_pattern, pattern_id, pattern_type, pattern_data}, _from, state) do
    pattern_entry = %{
      id: pattern_id,
      type: pattern_type,
      data: pattern_data,
      stored_at: DateTime.utc_now() |> DateTime.truncate(:second),
      access_count: 0,
      last_accessed: nil
    }

    :ets.insert(state.ets_table, {pattern_id, pattern_entry})

    # Update type index
    type_patterns = Map.get(state.patterns_by_type, pattern_type, MapSet.new())
    updated_type_patterns = MapSet.put(type_patterns, pattern_id)
    updated_patterns_by_type = Map.put(state.patterns_by_type, pattern_type, updated_type_patterns)

    new_state = %{state |
      pattern_count: state.pattern_count + 1,
      patterns_by_type: updated_patterns_by_type,
      last_access: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.debug("Stored pattern: #{pattern_id} of type: #{pattern_type}")
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:get_pattern, pattern_id}, _from, state) do
    case :ets.lookup(state.ets_table, pattern_id) do
      [{^pattern_id, pattern_entry}] ->
        # Update access tracking
        updated_entry = %{pattern_entry |
          access_count: pattern_entry.access_count + 1,
          last_accessed: DateTime.utc_now() |> DateTime.truncate(:second)
        }
        :ets.insert(state.ets_table, {pattern_id, updated_entry})

        new_state = %{state | last_access: DateTime.utc_now() |> DateTime.truncate(:second)}
        {:reply, {:ok, updated_entry.data}, new_state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_patterns, pattern_type, opts}, _from, state) do
    case Map.get(state.patterns_by_type, pattern_type) do
      nil ->
        {:reply, {:ok, []}, state}
      pattern_ids ->
        patterns = pattern_ids
          |> MapSet.to_list()
          |> Enum.map(&get_pattern_entry(&1, state.ets_table))
          |> Enum.reject(&is_nil/1)
          |> maybe_limit_results(opts)

        {:reply, {:ok, patterns}, state}
    end
  end

  @impl true
  def handle_call({:search_patterns, criteria, opts}, _from, state) do
    patterns = :ets.foldl(fn {_id, pattern_entry}, acc ->
      if matches_criteria?(pattern_entry, criteria) do
        [pattern_entry.data | acc]
      else
        acc
      end
    end, [], state.ets_table)

    limited_patterns = maybe_limit_results(patterns, opts)
    {:reply, {:ok, limited_patterns}, state}
  end

  @impl true
  def handle_call({:delete_pattern, pattern_id}, _from, state) do
    case :ets.lookup(state.ets_table, pattern_id) do
      [{^pattern_id, pattern_entry}] ->
        :ets.delete(state.ets_table, pattern_id)

        # Update type index
        pattern_type = pattern_entry.type
        type_patterns = Map.get(state.patterns_by_type, pattern_type, MapSet.new())
        updated_type_patterns = MapSet.delete(type_patterns, pattern_id)
        updated_patterns_by_type = Map.put(state.patterns_by_type, pattern_type, updated_type_patterns)

        new_state = %{state |
          pattern_count: state.pattern_count - 1,
          patterns_by_type: updated_patterns_by_type
        }

        Logger.debug("Deleted pattern: #{pattern_id}")
        {:reply, :ok, new_state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      pattern_count: state.pattern_count,
      types_count: map_size(state.patterns_by_type),
      types: Map.keys(state.patterns_by_type),
      last_access: state.last_access,
      uptime: DateTime.diff(DateTime.utc_now(), state.store_started),
      memory_usage: get_ets_memory_usage(state.ets_table)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(unknown, _from, state) do
    Logger.warning("Unknown call: #{inspect(unknown)}")
    {:reply, {:error, :unknown_call}, state}
  end

  # Private Functions

  @spec load_initial_patterns(map(), list()) :: {:ok, map()}
  defp load_initial_patterns(state, patterns) do
    Logger.info("Loading #{length(patterns)} initial patterns")

    Enum.each(patterns, fn %{id: id, type: type, data: data} ->
      :ets.insert(state.ets_table, {id, %{
        id: id,
        type: type,
        data: data,
        stored_at: DateTime.utc_now() |> DateTime.truncate(:second),
        access_count: 0,
        last_accessed: nil
      }})
    end)

    updated_state = %{state | pattern_count: length(patterns)}
    {:ok, updated_state}
  end

  @spec get_pattern_entry(pattern_id(), :ets.tid()) :: pattern_data() | nil
  defp get_pattern_entry(pattern_id, ets_table) do
    case :ets.lookup(ets_table, pattern_id) do
      [{^pattern_id, pattern_entry}] -> pattern_entry.data
      [] -> nil
    end
  end

  @spec matches_criteria?(map(), map()) :: boolean()
  defp matches_criteria?(pattern_entry, criteria) do
    Enum.all?(criteria, fn {key, value} ->
      case key do
        :type -> pattern_entry.type == value
        :stored_after -> DateTime.compare(pattern_entry.stored_at, value) != :lt
        :access_count_min -> pattern_entry.access_count >= value
        _ -> Map.get(pattern_entry.data, key) == value
      end
    end)
  end

  @spec maybe_limit_results([pattern_data()], search_options()) :: [pattern_data()]
  defp maybe_limit_results(results, opts) do
    case Keyword.get(opts, :limit) do
      nil -> results
      limit when is_integer(limit) and limit > 0 -> Enum.take(results, limit)
      _ -> results
    end
  end

  @spec get_ets_memory_usage(:ets.tid()) :: map()
  defp get_ets_memory_usage(ets_table) do
    info = :ets.info(ets_table)

    %{
      size: Keyword.get(info, :size, 0),
      memory: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize),
      type: Keyword.get(info, :type, :unknown)
    }
  end
end
