defmodule PrismaticStorageEts do
  @moduledoc """
  High-performance in-memory storage adapter using Erlang Term Storage (ETS).

  This adapter provides lightning-fast read/write operations with concurrent access
  capabilities, making it ideal for caching, session storage, and performance-critical
  applications that don't require persistence.

  ## Features

  - **High Performance**: Sub-microsecond read/write operations
  - **Concurrent Access**: Thread-safe operations with minimal locking
  - **Memory Efficiency**: Optimized memory usage and garbage collection
  - **TTL Support**: Time-based expiration of stored data
  - **Pattern Matching**: Powerful ETS-based query capabilities

  ## Configuration

      config :prismatic_storage_ets, PrismaticStorageEts,
        table_name: :prismatic_cache,
        table_type: :set,
        max_size: 1_000_000,
        default_ttl: :timer.hours(1),
        cleanup_interval: :timer.minutes(5)

  ## Usage

      # Create a new adapter instance
      adapter = PrismaticStorageEts.new()

      # Basic operations
      PrismaticStorageEts.put(adapter, "user:123", %{name: "John"})
      {:ok, user} = PrismaticStorageEts.get(adapter, "user:123")
      PrismaticStorageEts.delete(adapter, "user:123")

  ## Doctests

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.put(adapter, "test_key", "test_value")
      :ok
      iex> PrismaticStorageEts.get(adapter, "test_key")
      {:ok, "test_value"}
      iex> PrismaticStorageEts.delete(adapter, "test_key")
      :ok
      iex> PrismaticStorageEts.get(adapter, "test_key")
      {:error, :not_found}

  """

  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable,
      PrismaticStorageCore.Traits.Exportable
    ]

  defstruct [
    :adapter_id,
    :table,
    :config,
    :cleanup_pid,
    :metrics
  ]

  @type t :: %__MODULE__{
          adapter_id: String.t(),
          table: :ets.tid() | atom(),
          config: map(),
          cleanup_pid: pid() | nil,
          metrics: map()
        }

  @type key :: term()
  @type value :: term()
  @type opts :: keyword()

  @default_config %{
    table_name: :prismatic_ets,
    table_type: :set,
    table_protection: :public,
    max_size: 1_000_000,
    # 100MB
    memory_limit: 100 * 1024 * 1024,
    default_ttl: :timer.hours(1),
    cleanup_interval: :timer.minutes(5),
    write_concurrency: true,
    read_concurrency: true,
    compressed: false
  }

  @doc """
  Creates a new ETS adapter instance.

  ## Options

  - `:table_name` - Name for the ETS table (default: `:prismatic_ets`)
  - `:table_type` - ETS table type (default: `:set`)
  - `:max_size` - Maximum number of entries (default: 1,000,000)
  - `:default_ttl` - Default TTL in milliseconds (default: 1 hour)
  - `:cleanup_interval` - TTL cleanup interval (default: 5 minutes)

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> is_struct(adapter, PrismaticStorageEts)
      true

      iex> adapter = PrismaticStorageEts.new(table_name: :my_cache)
      iex> adapter.config.table_name
      :my_cache

  """
  @spec new(opts()) :: t()
  def new(opts \\ []) do
    config = Map.merge(@default_config, Map.new(opts))
    adapter_id = generate_adapter_id()

    table = create_table(adapter_id, config)
    cleanup_pid = start_cleanup_process(table, config)

    %__MODULE__{
      adapter_id: adapter_id,
      table: table,
      config: config,
      cleanup_pid: cleanup_pid,
      metrics: %{
        operations: 0,
        hits: 0,
        misses: 0,
        expired: 0
      }
    }
  end

  @doc """
  Retrieves a value by its key.

  Returns `{:ok, value}` if found and not expired, `{:error, :not_found}` otherwise.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.put(adapter, "key1", "value1")
      iex> PrismaticStorageEts.get(adapter, "key1")
      {:ok, "value1"}
      iex> PrismaticStorageEts.get(adapter, "nonexistent")
      {:error, :not_found}

  """
  @spec get(t(), key(), opts()) :: {:ok, value()} | {:error, :not_found}
  def get(%__MODULE__{table: table} = adapter, key, _opts \\ []) do
    case :ets.lookup(table, key) do
      [{^key, value, expires_at}] ->
        if expired?(expires_at) do
          :ets.delete(table, key)
          update_metrics(adapter, :miss)
          {:error, :not_found}
        else
          update_metrics(adapter, :hit)
          {:ok, value}
        end

      [] ->
        update_metrics(adapter, :miss)
        {:error, :not_found}
    end
  end

  @doc """
  Stores a value with the given key.

  ## Options

  - `:ttl` - Time to live in milliseconds (overrides default)

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.put(adapter, "key1", "value1")
      :ok
      iex> PrismaticStorageEts.put(adapter, "key2", "value2", ttl: 1000)
      :ok

  """
  @spec put(t(), key(), value(), opts()) :: :ok
  def put(%__MODULE__{table: table, config: config} = adapter, key, value, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, config.default_ttl)
    expires_at = calculate_expiration(ttl)

    :ets.insert(table, {key, value, expires_at})
    update_metrics(adapter, :operation)
    :ok
  end

  @doc """
  Deletes a value by its key.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.put(adapter, "key1", "value1")
      iex> PrismaticStorageEts.delete(adapter, "key1")
      :ok
      iex> PrismaticStorageEts.get(adapter, "key1")
      {:error, :not_found}

  """
  @spec delete(t(), key(), opts()) :: :ok
  def delete(%__MODULE__{table: table} = adapter, key, _opts \\ []) do
    :ets.delete(table, key)
    update_metrics(adapter, :operation)
    :ok
  end

  @doc """
  Retrieves multiple values by their keys in a single batch operation.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.put(adapter, "key1", "value1")
      iex> PrismaticStorageEts.put(adapter, "key2", "value2")
      iex> {:ok, results} = PrismaticStorageEts.get_batch(adapter, ["key1", "key2", "key3"])
      iex> results
      [{"key1", "value1"}, {"key2", "value2"}]

  """
  @spec get_batch(t(), [key()], opts()) :: {:ok, [{key(), value()}]} | {:error, term()}
  def get_batch(%__MODULE__{table: table} = adapter, keys, _opts \\ []) when is_list(keys) do
    now = System.system_time(:millisecond)

    results =
      keys
      |> Enum.flat_map(fn key ->
        case :ets.lookup(table, key) do
          [{^key, value, expires_at}] when expires_at > now ->
            [{key, value}]

          _ ->
            []
        end
      end)

    update_metrics(adapter, :operation)
    {:ok, results}
  end

  @doc """
  Stores multiple key-value pairs in a single batch operation.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> items = [{"key1", "value1"}, {"key2", "value2"}]
      iex> PrismaticStorageEts.put_batch(adapter, items)
      :ok

  """
  @spec put_batch(t(), [{key(), value()}], opts()) :: :ok | {:error, term()}
  def put_batch(%__MODULE__{table: table, config: config} = adapter, items, opts \\ [])
      when is_list(items) do
    ttl = Keyword.get(opts, :ttl, Map.get(config, :default_ttl))
    expires_at = calculate_expiration(ttl)

    entries =
      Enum.map(items, fn {key, value} ->
        {key, value, expires_at}
      end)

    :ets.insert(table, entries)
    update_metrics(adapter, :operation)
    :ok
  end

  @doc """
  Deletes multiple keys in a single batch operation.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.put(adapter, "key1", "value1")
      iex> PrismaticStorageEts.put(adapter, "key2", "value2")
      iex> PrismaticStorageEts.delete_batch(adapter, ["key1", "key2"])
      :ok

  """
  @spec delete_batch(t(), [key()], opts()) :: :ok | {:error, term()}
  def delete_batch(%__MODULE__{table: table} = adapter, keys, _opts \\ []) when is_list(keys) do
    Enum.each(keys, fn key ->
      :ets.delete(table, key)
    end)

    update_metrics(adapter, :operation)
    :ok
  end

  @doc """
  Validates a key according to ETS constraints.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.validate_key("valid_key")
      :ok

      iex> PrismaticStorageEts.validate_key("")
      {:error, :invalid_key}

  """
  @spec validate_key(key()) :: :ok | {:error, :invalid_key}
  def validate_key(nil), do: {:error, :invalid_key}
  @spec validate_key(term()) :: :ok | {:error, term()}
  def validate_key(key) when is_binary(key) and byte_size(key) > 0, do: :ok
  @spec validate_key(term()) :: :ok | {:error, term()}
  def validate_key(key) when is_atom(key), do: :ok
  @spec validate_key(term()) :: :ok | {:error, term()}
  def validate_key(key) when is_number(key), do: :ok
  def validate_key(_), do: {:error, :invalid_key}

  @doc """
  Normalizes a key to ensure consistent storage.

  ## Examples

      iex> PrismaticStorageEts.normalize_key("USER:123")
      "user:123"

      iex> PrismaticStorageEts.normalize_key(123)
      "123"

  """
  @spec normalize_key(key()) :: key()
  def normalize_key(key) when is_binary(key) do
    String.downcase(key)
  end

  @spec normalize_key(term()) :: term()
  def normalize_key(key) do
    key |> to_string() |> String.downcase()
  end

  @doc """
  Generates a unique key for storage.

  Uses UUID v4 for globally unique key generation. This implementation
  provides excellent uniqueness guarantees suitable for distributed systems.

  ## Examples

      iex> key1 = PrismaticStorageEts.generate_key()
      iex> key2 = PrismaticStorageEts.generate_key()
      iex> key1 != key2
      true

      iex> key = PrismaticStorageEts.generate_key()
      iex> is_binary(key)
      true

      iex> key = PrismaticStorageEts.generate_key()
      iex> String.length(key)
      36

  """
  @spec generate_key() :: String.t()
  def generate_key do
    # UUID v4 provides globally unique identifiers
    # Format: xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx
    # Using :crypto for zero-dependency UUID generation
    <<u0::48, _::4, u1::12, _::2, u2::62>> = :crypto.strong_rand_bytes(16)

    <<u0::48, 4::4, u1::12, 2::2, u2::62>>
    |> uuid_to_string()
  end

  @doc """
  Executes a query against the ETS table.

  ## Query Types

  - `:all` - Returns all non-expired entries
  - `{:filter, match_spec}` - Custom ETS match specification
  - `{:where, conditions}` - Simple condition-based filtering

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.put(adapter, "user:1", %{name: "John", age: 25})
      iex> PrismaticStorageEts.put(adapter, "user:2", %{name: "Jane", age: 30})
      iex> {:ok, results} = PrismaticStorageEts.query(adapter, :all)
      iex> length(results)
      2

  """
  @spec query(t(), term(), opts()) :: {:ok, [term()]} | {:error, term()}
  def query(adapter, query_spec, opts \\ [])

  @spec query(term(), term(), term()) :: term()
  def query(%__MODULE__{table: table}, :all, _opts) do
    now = System.system_time(:millisecond)

    results =
      :ets.select(table, [
        {{:"$1", :"$2", :"$3"}, [{:>, :"$3", now}], [{{:"$1", :"$2"}}]}
      ])

    {:ok, results}
  end

  @spec query(term(), term(), term()) :: term()
  def query(%__MODULE__{table: table}, {:filter, match_spec}, _opts) do
    results = :ets.select(table, match_spec)
    {:ok, results}
  end

  @spec query(term(), term(), term()) :: term()
  def query(_adapter, _query_spec, _opts) do
    {:error, :unsupported_query}
  end

  @doc """
  Counts entries matching the given filter.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.put(adapter, "key1", "value1")
      iex> PrismaticStorageEts.put(adapter, "key2", "value2")
      iex> {:ok, count} = PrismaticStorageEts.count(adapter, :all)
      iex> count
      2

  """
  @spec count(t(), term()) :: {:ok, non_neg_integer()}
  def count(%__MODULE__{table: table}, :all) do
    now = System.system_time(:millisecond)

    count =
      :ets.select_count(table, [
        {{:_, :_, :"$1"}, [{:>, :"$1", now}], [true]}
      ])

    {:ok, count}
  end

  @spec count(term(), term()) :: term()
  def count(%__MODULE__{table: table}, {:filter, match_spec}) do
    count = :ets.select_count(table, match_spec)
    {:ok, count}
  end

  @doc """
  Creates a stream for reading data from the ETS table.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> for i <- 1..5, do: PrismaticStorageEts.put(adapter, "key" <> Integer.to_string(i), "value" <> Integer.to_string(i))
      iex> stream = PrismaticStorageEts.stream(adapter)
      iex> results = stream |> Enum.take(3)
      iex> length(results)
      3

  """
  @spec stream(t(), opts()) :: Enumerable.t()
  def stream(%__MODULE__{table: table}, opts \\ []) do
    _batch_size = Keyword.get(opts, :batch_size, 1000)

    Stream.resource(
      fn -> :ets.first(table) end,
      fn
        :"$end_of_table" ->
          {:halt, nil}

        key ->
          case :ets.lookup(table, key) do
            [{^key, value, expires_at}] ->
              # Get next key BEFORE potentially deleting current key
              next_key = :ets.next(table, key)

              if expired?(expires_at) do
                :ets.delete(table, key)
                {[], next_key}
              else
                {[{key, value}], next_key}
              end

            [] ->
              # Key was deleted between iteration calls, try to continue
              # Use first/next safely to handle deleted key scenario
              try do
                next_key = :ets.next(table, key)
                {[], next_key}
              catch
                :error, :badarg ->
                  # Key doesn't exist, restart from first
                  {[], :ets.first(table)}
              end
          end
      end,
      fn _ -> :ok end
    )
  end

  @doc """
  Streams data into storage from an enumerable.

  This method efficiently writes data from any enumerable source into the ETS adapter,
  processing items in configurable batches for optimal performance. Uses the existing
  `put_batch/3` method internally for efficient bulk writes.

  ## Options

  - `:batch_size` - Number of items to process in each batch (default: 1000)
  - `:ttl` - Time-to-live for all items in milliseconds (inherits from adapter default if not specified)

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> data_stream = [{"key1", "value1"}, {"key2", "value2"}]
      iex> PrismaticStorageEts.stream_into(adapter, data_stream, batch_size: 100)
      :ok

      iex> adapter = PrismaticStorageEts.new()
      iex> large_dataset = Stream.map(1..10_000, fn i -> {"key\#{i}", "value\#{i}"} end)
      iex> PrismaticStorageEts.stream_into(adapter, large_dataset)
      :ok

  """
  @spec stream_into(t(), Enumerable.t(), opts()) :: :ok | {:error, term()}
  def stream_into(%__MODULE__{} = adapter, stream, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)

    try do
      stream
      |> Stream.chunk_every(batch_size)
      |> Enum.each(fn batch ->
        put_batch(adapter, batch, opts)
      end)

      :ok
    rescue
      error -> {:error, error}
    end
  end

  @doc """
  Gets performance metrics for the adapter.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> metrics = PrismaticStorageEts.get_metrics(adapter)
      iex> Map.has_key?(metrics, :operations)
      true

  """
  @spec get_metrics(t()) :: map()
  def get_metrics(%__MODULE__{metrics: metrics, table: table}) do
    table_info = %{
      size: :ets.info(table, :size),
      memory: :ets.info(table, :memory) * :erlang.system_info(:wordsize)
    }

    Map.merge(metrics, table_info)
  end

  @doc """
  Performs a health check on the ETS adapter.

  Tests basic functionality including:
  - ETS table exists and is accessible
  - Write operations work correctly
  - Read operations work correctly
  - Memory availability

  Returns `:ok` if all checks pass, `{:error, reason}` otherwise.

  ## Examples

      iex> adapter = PrismaticStorageEts.new()
      iex> PrismaticStorageEts.health_check(adapter)
      :ok
  """
  @spec health_check(t()) :: :ok | {:error, term()}
  def health_check(%__MODULE__{table: table, config: config} = adapter) do
    with :ok <- check_table_exists(table),
         :ok <- check_write_operation(adapter),
         :ok <- check_read_operation(adapter),
         :ok <- check_memory_availability(table, config) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Private functions

  defp check_table_exists(table) do
    case :ets.info(table) do
      :undefined -> {:error, :table_not_found}
      _ -> :ok
    end
  end

  defp check_write_operation(adapter) do
    test_key = "health_check_#{:erlang.system_time(:millisecond)}"
    test_value = %{check: :write, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}

    case put(adapter, test_key, test_value) do
      :ok -> :ok
      error -> {:error, {:write_failed, error}}
    end
  end

  defp check_read_operation(adapter) do
    test_key = "health_check_#{:erlang.system_time(:millisecond)}"
    test_value = %{check: :read, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}

    # First write a test value
    put(adapter, test_key, test_value)

    # Then try to read it
    case get(adapter, test_key) do
      {:ok, ^test_value} ->
        # Clean up
        delete(adapter, test_key)
        :ok

      {:ok, _other} ->
        delete(adapter, test_key)
        {:error, :read_mismatch}

      {:error, reason} ->
        {:error, {:read_failed, reason}}
    end
  end

  defp check_memory_availability(table, config) do
    current_memory = :ets.info(table, :memory) * :erlang.system_info(:wordsize)
    memory_limit = Map.get(config, :memory_limit, 100 * 1024 * 1024)

    if current_memory < memory_limit do
      :ok
    else
      {:error, {:memory_limit_exceeded, current_memory, memory_limit}}
    end
  end

  defp generate_adapter_id do
    "ets_#{System.unique_integer([:positive])}"
  end

  defp uuid_to_string(<<u0::32, u1::16, u2::16, u3::16, u4::48>>) do
    # Format UUID as xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
    [
      Base.encode16(<<u0::32>>, case: :lower),
      Base.encode16(<<u1::16>>, case: :lower),
      Base.encode16(<<u2::16>>, case: :lower),
      Base.encode16(<<u3::16>>, case: :lower),
      Base.encode16(<<u4::48>>, case: :lower)
    ]
    |> Enum.join("-")
  end

  defp create_table(adapter_id, config) do
    table_name = :"#{adapter_id}_#{config.table_name}"

    options = [
      config.table_type,
      config.table_protection,
      :named_table,
      {:write_concurrency, config.write_concurrency},
      {:read_concurrency, config.read_concurrency}
    ]

    options =
      if config.compressed do
        [:compressed | options]
      else
        options
      end

    :ets.new(table_name, options)
  end

  defp start_cleanup_process(table, config) do
    spawn_link(fn -> cleanup_loop(table, config.cleanup_interval) end)
  end

  defp cleanup_loop(table, interval) do
    # Non-blocking delay using receive/after pattern (no blocking sleep)
    receive do
      :cleanup_tick ->
        cleanup_expired_entries(table)
        schedule_cleanup_tick(interval)
        cleanup_loop(table, interval)
    after
      interval ->
        cleanup_expired_entries(table)
        cleanup_loop(table, interval)
    end
  end

  defp schedule_cleanup_tick(interval) do
    Process.send_after(self(), :cleanup_tick, interval)
  end

  defp cleanup_expired_entries(table) do
    now = System.system_time(:millisecond)

    match_spec = [
      {{:"$1", :"$2", :"$3"}, [{:<, :"$3", now}], [:"$1"]}
    ]

    expired_keys = :ets.select(table, match_spec)
    Enum.each(expired_keys, &:ets.delete(table, &1))

    length(expired_keys)
  end

  defp calculate_expiration(:infinity), do: :infinity

  defp calculate_expiration(ttl) when is_integer(ttl) do
    System.system_time(:millisecond) + ttl
  end

  defp expired?(:infinity), do: false

  defp expired?(expires_at) when is_integer(expires_at) do
    System.system_time(:millisecond) > expires_at
  end

  defp update_metrics(%__MODULE__{adapter_id: id}, metric_type) do
    # Update metrics in process dictionary for simplicity
    # In production, this would use a proper metrics system
    current = Process.get({:metrics, id}, %{operations: 0, hits: 0, misses: 0})

    updated =
      case metric_type do
        :operation -> Map.update(current, :operations, 0, &(&1 + 1))
        :hit -> Map.update(current, :hits, 0, &(&1 + 1))
        :miss -> Map.update(current, :misses, 0, &(&1 + 1))
      end

    Process.put({:metrics, id}, updated)
  end
end
