defmodule Darwinization.Storage.ETSStorage do
  @moduledoc """
  ETS-based in-memory storage for Darwin Engine.

  Provides high-performance storage using Erlang Term Storage (ETS) tables
  with read and write concurrency optimizations.

  ## Features

  - **High Performance**: Sub-millisecond reads and writes
  - **Read Concurrency**: Multiple readers without blocking
  - **Write Concurrency**: Concurrent writes to different keys
  - **Pattern Matching**: Fast filtering using ETS match specifications
  - **Memory Efficiency**: Efficient storage of Elixir terms

  ## Limitations

  - **Non-persistent**: Data is lost on application restart
  - **Memory-bound**: Limited by available system memory
  - **Single-node**: No distribution across nodes

  ## Table Structure

  Uses a single named ETS table with compound keys:

      {:lineage, lineage_id} => lineage_struct
      {:fitness_stats, lineage_id} => stats_struct
      {:sample, lineage_id, timestamp} => sample_struct

  ## Configuration

      config :darwinization, Darwinization.Storage.ETSStorage,
        table_name: :darwin_storage,
        read_concurrency: true,
        write_concurrency: true,
        sample_retention_hours: 168  # 7 days

  ## Examples

      # Initialize storage
      {:ok, state} = ETSStorage.init(table_name: :darwin_cache)

      # Store lineage
      {:ok, state} = ETSStorage.put_lineage(lineage, state)

      # Retrieve lineage
      {:ok, lineage, state} = ETSStorage.get_lineage("lin_123", state)
  """

  @behaviour Darwinization.StorageBehaviour

  require Logger

  alias Darwinization.{Lineage, FitnessStats, FitnessSample}

  # Default configuration
  @default_table_name :darwin_ets_storage
  @default_sample_retention_hours 168

  @type state :: %{
          table: :ets.tid() | atom(),
          table_name: atom(),
          sample_retention_ms: non_neg_integer(),
          created_at: DateTime.t()
        }

  # ============================================================================
  # Lifecycle Callbacks
  # ============================================================================

  @doc """
  Initializes ETS storage with a new table.

  ## Options

  - `:table_name` - Name for the ETS table (default: #{@default_table_name})
  - `:read_concurrency` - Enable read concurrency (default: true)
  - `:write_concurrency` - Enable write concurrency (default: true)
  - `:sample_retention_hours` - Hours to retain samples (default: 168)

  ## Examples

      {:ok, state} = ETSStorage.init(table_name: :my_darwin_cache)
  """
  @impl Darwinization.StorageBehaviour
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes.

    iex> Darwinization.Storage.ETSStorage.init(arg_1)
    result

    iex> Darwinization.Storage.ETSStorage.init(arg_2)
    result

    iex> Darwinization.Storage.ETSStorage.init(arg_3)
    result
  """
  def init(opts \\ []) do
    table_name = Keyword.get(opts, :table_name, @default_table_name)
    read_concurrency = Keyword.get(opts, :read_concurrency, true)
    write_concurrency = Keyword.get(opts, :write_concurrency, true)
    sample_retention_hours = Keyword.get(opts, :sample_retention_hours, @default_sample_retention_hours)

    try do
      table =
        :ets.new(table_name, [
          :set,
          :public,
          :named_table,
          read_concurrency: read_concurrency,
          write_concurrency: write_concurrency
        ])

      state = %{
        table: table,
        table_name: table_name,
        sample_retention_ms: sample_retention_hours * 3_600_000,
        created_at: DateTime.utc_now()
      }

      Logger.info("Darwin ETS storage initialized: #{table_name}")
      {:ok, state}
    rescue
      ArgumentError ->
        # Table already exists
        {:error, {:table_exists, table_name}}
    end
  end

  @doc """
  Performs health check on ETS storage.

  Verifies table exists and is accessible.
  """
  @impl Darwinization.StorageBehaviour
  @spec health_check(state()) :: {:ok, map()} | {:error, term()}
  def health_check(%{table: table, table_name: table_name} = _state) do
    try do
      info = :ets.info(table)

      if info do
        status = %{
          status: :healthy,
          backend: :ets,
          details: %{
            table_name: table_name,
            size: Keyword.get(info, :size, 0),
            memory_bytes: Keyword.get(info, :memory, 0) * :erlang.system_info(:wordsize),
            type: Keyword.get(info, :type),
            read_concurrency: Keyword.get(info, :read_concurrency),
            write_concurrency: Keyword.get(info, :write_concurrency)
          }
        }

        {:ok, status}
      else
        {:error, :table_not_found}
      end
    rescue
      _ -> {:error, :table_access_error}
    end
  end

  @doc """
  Shuts down ETS storage, deleting the table.
  """
  @impl Darwinization.StorageBehaviour
  @spec shutdown(state()) :: :ok | {:error, term()}
  @doc """
  Executes shutdown.

    iex> Darwinization.Storage.ETSStorage.shutdown(match_1)
    result

    iex> Darwinization.Storage.ETSStorage.shutdown(match_2)
    result

    iex> Darwinization.Storage.ETSStorage.shutdown(match_3)
    result
  """
  def shutdown(%{table: table} = _state) do
    try do
      :ets.delete(table)
      Logger.info("Darwin ETS storage shut down")
      :ok
    rescue
      _ -> {:error, :table_delete_error}
    end
  end

  # ============================================================================
  # Lineage Operations
  # ============================================================================

  @impl Darwinization.StorageBehaviour
  @spec put_lineage(Lineage.t(), state()) :: {:ok, state()} | {:error, term()}
  @doc """
  Puts lineage.

    iex> Darwinization.Storage.ETSStorage.put_lineage(match_1, match_1)
    result

    iex> Darwinization.Storage.ETSStorage.put_lineage(match_2, match_2)
    result

    iex> Darwinization.Storage.ETSStorage.put_lineage(match_3, match_3)
    result
  """
  def put_lineage(%Lineage{id: lineage_id} = lineage, %{table: table} = state) do
    key = {:lineage, lineage_id}
    :ets.insert(table, {key, lineage})
    {:ok, state}
  end

  @impl Darwinization.StorageBehaviour
  @spec get_lineage(String.t(), state()) ::
          {:ok, Lineage.t(), state()} | {:error, :not_found}
  def get_lineage(lineage_id, %{table: table} = state) when is_binary(lineage_id) do
    key = {:lineage, lineage_id}

    case :ets.lookup(table, key) do
      [{^key, lineage}] -> {:ok, lineage, state}
      [] -> {:error, :not_found}
    end
  end

  @impl Darwinization.StorageBehaviour
  @spec list_lineages(keyword(), state()) ::
          {:ok, [Lineage.t()], state()} | {:error, term()}
  def list_lineages(filters, %{table: table} = state) do
    # Build match pattern
    pattern = {:lineage, :_}
    limit = Keyword.get(filters, :limit, 100)
    offset = Keyword.get(filters, :offset, 0)

    lineages =
      :ets.match_object(table, {pattern, :_})
      |> Enum.map(fn {{:lineage, _id}, lineage} -> lineage end)
      |> apply_lineage_filters(filters)
      |> Enum.drop(offset)
      |> Enum.take(limit)

    {:ok, lineages, state}
  end

  @impl Darwinization.StorageBehaviour
  @spec delete_lineage(String.t(), state()) ::
          {:ok, state()} | {:error, :not_found}
  def delete_lineage(lineage_id, %{table: table} = state) when is_binary(lineage_id) do
    key = {:lineage, lineage_id}

    case :ets.lookup(table, key) do
      [{^key, _lineage}] ->
        :ets.delete(table, key)
        # Also delete associated fitness stats
        :ets.delete(table, {:fitness_stats, lineage_id})
        {:ok, state}

      [] ->
        {:error, :not_found}
    end
  end

  # ============================================================================
  # FitnessStats Operations
  # ============================================================================

  @impl Darwinization.StorageBehaviour
  @spec put_fitness_stats(String.t(), FitnessStats.t(), state()) ::
          {:ok, state()} | {:error, term()}
  def put_fitness_stats(lineage_id, %FitnessStats{} = stats, %{table: table} = state)
      when is_binary(lineage_id) do
    key = {:fitness_stats, lineage_id}
    :ets.insert(table, {key, stats})
    {:ok, state}
  end

  @impl Darwinization.StorageBehaviour
  @spec get_fitness_stats(String.t(), state()) ::
          {:ok, FitnessStats.t(), state()} | {:error, :not_found}
  def get_fitness_stats(lineage_id, %{table: table} = state) when is_binary(lineage_id) do
    key = {:fitness_stats, lineage_id}

    case :ets.lookup(table, key) do
      [{^key, stats}] -> {:ok, stats, state}
      [] -> {:error, :not_found}
    end
  end

  @impl Darwinization.StorageBehaviour
  @spec list_fitness_stats(keyword(), state()) ::
          {:ok, [{String.t(), FitnessStats.t()}], state()} | {:error, term()}
  def list_fitness_stats(filters, %{table: table} = state) do
    pattern = {:fitness_stats, :_}
    limit = Keyword.get(filters, :limit, 100)

    stats_list =
      :ets.match_object(table, {pattern, :_})
      |> Enum.map(fn {{:fitness_stats, lineage_id}, stats} -> {lineage_id, stats} end)
      |> apply_stats_filters(filters)
      |> Enum.take(limit)

    {:ok, stats_list, state}
  end

  @impl Darwinization.StorageBehaviour
  @spec delete_fitness_stats(String.t(), state()) ::
          {:ok, state()} | {:error, :not_found}
  def delete_fitness_stats(lineage_id, %{table: table} = state) when is_binary(lineage_id) do
    key = {:fitness_stats, lineage_id}

    case :ets.lookup(table, key) do
      [{^key, _stats}] ->
        :ets.delete(table, key)
        {:ok, state}

      [] ->
        {:error, :not_found}
    end
  end

  # ============================================================================
  # FitnessSample Operations
  # ============================================================================

  @impl Darwinization.StorageBehaviour
  @spec record_sample(FitnessSample.t(), state()) ::
          {:ok, state()} | {:error, term()}
  def record_sample(%FitnessSample{lineage_id: lineage_id, timestamp: timestamp} = sample, %{table: table} = state) do
    # Use timestamp as part of key for uniqueness
    timestamp_key = DateTime.to_unix(timestamp, :microsecond)
    key = {:sample, lineage_id, timestamp_key}
    :ets.insert(table, {key, sample})
    {:ok, state}
  end

  @impl Darwinization.StorageBehaviour
  @spec list_samples(String.t(), keyword(), state()) ::
          {:ok, [FitnessSample.t()], state()} | {:error, term()}
  def list_samples(lineage_id, filters, %{table: table} = state) when is_binary(lineage_id) do
    limit = Keyword.get(filters, :limit, 100)

    # Match all samples for this lineage
    samples =
      :ets.match_object(table, {{:sample, lineage_id, :_}, :_})
      |> Enum.map(fn {_key, sample} -> sample end)
      |> apply_sample_filters(filters)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      |> Enum.take(limit)

    {:ok, samples, state}
  end

  # ============================================================================
  # Aggregate Operations
  # ============================================================================

  @impl Darwinization.StorageBehaviour
  @spec info(state()) :: {:ok, map(), state()} | {:error, term()}
  def info(%{table: table, table_name: table_name, created_at: created_at} = state) do
    ets_info = :ets.info(table)

    lineage_count = count_by_pattern(table, {:lineage, :_})
    stats_count = count_by_pattern(table, {:fitness_stats, :_})
    sample_count = count_by_pattern(table, {:sample, :_, :_})

    info = %{
      backend: :ets,
      table_name: table_name,
      created_at: created_at,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), created_at),
      total_entries: Keyword.get(ets_info, :size, 0),
      memory_bytes: Keyword.get(ets_info, :memory, 0) * :erlang.system_info(:wordsize),
      lineage_count: lineage_count,
      fitness_stats_count: stats_count,
      sample_count: sample_count,
      table_type: Keyword.get(ets_info, :type),
      read_concurrency: Keyword.get(ets_info, :read_concurrency),
      write_concurrency: Keyword.get(ets_info, :write_concurrency)
    }

    {:ok, info, state}
  end

  @impl Darwinization.StorageBehaviour
  @spec count(atom(), keyword(), state()) ::
          {:ok, non_neg_integer(), state()} | {:error, term()}
  def count(entity_type, filters, %{table: table} = state) do
    pattern =
      case entity_type do
        :lineages -> {:lineage, :_}
        :fitness_stats -> {:fitness_stats, :_}
        :samples -> {:sample, :_, :_}
        _ -> {:error, {:invalid_entity_type, entity_type}}
      end

    case pattern do
      {:error, _} = error ->
        error

      _ ->
        count =
          :ets.match_object(table, {pattern, :_})
          |> maybe_apply_count_filters(entity_type, filters)
          |> length()

        {:ok, count, state}
    end
  end

  # ============================================================================
  # Optional Batch Operations
  # ============================================================================

  @impl Darwinization.StorageBehaviour
  @spec batch_put_lineages([Lineage.t()], state()) ::
          {:ok, state()} | {:error, {[String.t()], term()}}
  def batch_put_lineages(lineages, %{table: table} = state) when is_list(lineages) do
    entries =
      Enum.map(lineages, fn %Lineage{id: lineage_id} = lineage ->
        {{:lineage, lineage_id}, lineage}
      end)

    :ets.insert(table, entries)
    {:ok, state}
  end

  @impl Darwinization.StorageBehaviour
  @spec batch_delete_lineages([String.t()], state()) ::
          {:ok, state()} | {:error, {[String.t()], term()}}
  def batch_delete_lineages(lineage_ids, %{table: table} = state) when is_list(lineage_ids) do
    Enum.each(lineage_ids, fn lineage_id ->
      :ets.delete(table, {:lineage, lineage_id})
      :ets.delete(table, {:fitness_stats, lineage_id})
    end)

    {:ok, state}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec apply_lineage_filters([Lineage.t()], keyword()) :: [Lineage.t()]
  defp apply_lineage_filters(lineages, filters) do
    lineages
    |> filter_by_task_type(Keyword.get(filters, :task_type))
    |> filter_by_status(Keyword.get(filters, :status))
    |> filter_by_origin(Keyword.get(filters, :origin))
  end

  @spec filter_by_task_type([Lineage.t()], String.t() | nil) :: [Lineage.t()]
  defp filter_by_task_type(lineages, nil), do: lineages

  defp filter_by_task_type(lineages, task_type) do
    Enum.filter(lineages, &(&1.task_type == task_type))
  end

  @spec filter_by_status([Lineage.t()], atom() | [atom()] | nil) :: [Lineage.t()]
  defp filter_by_status(lineages, nil), do: lineages

  defp filter_by_status(lineages, statuses) when is_list(statuses) do
    Enum.filter(lineages, &(&1.status in statuses))
  end

  defp filter_by_status(lineages, status) when is_atom(status) do
    Enum.filter(lineages, &(&1.status == status))
  end

  @spec filter_by_origin([Lineage.t()], String.t() | nil) :: [Lineage.t()]
  defp filter_by_origin(lineages, nil), do: lineages

  defp filter_by_origin(lineages, origin) do
    Enum.filter(lineages, &(&1.origin == origin))
  end

  @spec apply_stats_filters([{String.t(), FitnessStats.t()}], keyword()) ::
          [{String.t(), FitnessStats.t()}]
  defp apply_stats_filters(stats_list, filters) do
    min_fitness = Keyword.get(filters, :min_fitness)
    min_samples = Keyword.get(filters, :min_samples)

    stats_list
    |> filter_by_min_fitness(min_fitness)
    |> filter_by_min_samples(min_samples)
  end

  @spec filter_by_min_fitness([{String.t(), FitnessStats.t()}], float() | nil) ::
          [{String.t(), FitnessStats.t()}]
  defp filter_by_min_fitness(stats_list, nil), do: stats_list

  defp filter_by_min_fitness(stats_list, min_fitness) do
    Enum.filter(stats_list, fn {_id, stats} ->
      stats.fitness_score >= min_fitness
    end)
  end

  @spec filter_by_min_samples([{String.t(), FitnessStats.t()}], non_neg_integer() | nil) ::
          [{String.t(), FitnessStats.t()}]
  defp filter_by_min_samples(stats_list, nil), do: stats_list

  defp filter_by_min_samples(stats_list, min_samples) do
    Enum.filter(stats_list, fn {_id, stats} ->
      stats.sample_count >= min_samples
    end)
  end

  @spec apply_sample_filters([FitnessSample.t()], keyword()) :: [FitnessSample.t()]
  defp apply_sample_filters(samples, filters) do
    samples
    |> filter_by_since(Keyword.get(filters, :since))
    |> filter_by_until(Keyword.get(filters, :until))
    |> filter_by_success(Keyword.get(filters, :success_only))
  end

  @spec filter_by_since([FitnessSample.t()], DateTime.t() | nil) :: [FitnessSample.t()]
  defp filter_by_since(samples, nil), do: samples

  defp filter_by_since(samples, since) do
    Enum.filter(samples, &(DateTime.compare(&1.timestamp, since) in [:gt, :eq]))
  end

  @spec filter_by_until([FitnessSample.t()], DateTime.t() | nil) :: [FitnessSample.t()]
  defp filter_by_until(samples, nil), do: samples

  defp filter_by_until(samples, until_time) do
    Enum.filter(samples, &(DateTime.compare(&1.timestamp, until_time) in [:lt, :eq]))
  end

  @spec filter_by_success([FitnessSample.t()], boolean() | nil) :: [FitnessSample.t()]
  defp filter_by_success(samples, nil), do: samples
  defp filter_by_success(samples, true), do: Enum.filter(samples, & &1.success?)
  defp filter_by_success(samples, false), do: samples

  @spec count_by_pattern(:ets.tid() | atom(), tuple()) :: non_neg_integer()
  defp count_by_pattern(table, pattern) do
    :ets.match_object(table, {pattern, :_})
    |> length()
  end

  @spec maybe_apply_count_filters(list(), atom(), keyword()) :: list()
  defp maybe_apply_count_filters(entries, :lineages, filters) do
    entries
    |> Enum.map(fn {_key, lineage} -> lineage end)
    |> apply_lineage_filters(filters)
  end

  defp maybe_apply_count_filters(entries, :fitness_stats, filters) do
    entries
    |> Enum.map(fn {_key, stats} -> {"", stats} end)
    |> apply_stats_filters(filters)
  end

  defp maybe_apply_count_filters(entries, :samples, filters) do
    entries
    |> Enum.map(fn {_key, sample} -> sample end)
    |> apply_sample_filters(filters)
  end

  defp maybe_apply_count_filters(entries, _, _filters), do: entries
end
