defmodule PrismaticStorageRedis do
  @moduledoc """
  Redis distributed caching and pub/sub adapter for Prismatic Storage system.

  This adapter provides high-performance distributed caching, session storage,
  real-time messaging, and data structures using Redis, making it ideal for
  distributed applications, real-time features, and high-throughput caching.

  ## Features

  - **High-Performance Caching**: Sub-millisecond read/write operations
  - **Distributed Storage**: Multi-node Redis cluster support
  - **Data Structures**: Lists, sets, sorted sets, hashes, and streams
  - **TTL Support**: Automatic expiration and eviction policies
  - **Pub/Sub Messaging**: Real-time messaging and event distribution
  - **Persistence Options**: RDB snapshots and AOF logging
  - **Atomic Operations**: ACID transactions and atomic commands

  ## Configuration

      config :prismatic_storage_redis, PrismaticStorageRedis,
        host: "localhost",
        port: 6379,
        password: nil,
        database: 0,
        pool_size: 10,
        timeout: 5_000

  ## Usage

      # Create a new adapter instance
      adapter = PrismaticStorageRedis.new(
        host: "localhost",
        port: 6379,
        database: 1
      )

      # Basic operations
      PrismaticStorageRedis.put(adapter, "user:123", %{name: "John", age: 30})
      {:ok, user} = PrismaticStorageRedis.get(adapter, "user:123")

      # Data structures
      PrismaticStorageRedis.list_push(adapter, "events", "user_login")
      PrismaticStorageRedis.set_add(adapter, "active_users", "user:123")

  ## Doctests

      iex> adapter = PrismaticStorageRedis.new(host: "localhost")
      iex> is_struct(adapter, PrismaticStorageRedis)
      true

  """

  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable,
      PrismaticStorageCore.Traits.Observable
    ]

  defstruct [
    :adapter_id,
    :connection,
    :config,
    :metrics
  ]

  @type t :: %__MODULE__{
          adapter_id: String.t(),
          connection: pid(),
          config: map(),
          metrics: map()
        }

  @type key :: String.t()
  @type value :: term()
  @type opts :: keyword()

  @default_config %{
    host: "localhost",
    port: 6379,
    password: nil,
    database: 0,
    pool_size: 10,
    timeout: 5_000,
    max_reconnection_attempts: 3,
    reconnection_delay: 1_000,
    serializer: Jason,
    key_prefix: "prismatic:",
    # No TTL by default
    default_ttl: nil
  }

  @doc """
  Creates a new Redis adapter instance.

  ## Options

  - `:host` - Redis server hostname (default: "localhost")
  - `:port` - Redis server port (default: 6379)
  - `:password` - Redis password for authentication
  - `:database` - Redis database number (default: 0)
  - `:pool_size` - Connection pool size (default: 10)
  - `:timeout` - Command timeout in milliseconds (default: 5,000)
  - `:key_prefix` - Prefix for all keys (default: "prismatic:")
  - `:serializer` - JSON serializer module (default: Jason)

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> is_struct(adapter, PrismaticStorageRedis)
      true

      iex> adapter = PrismaticStorageRedis.new(database: 1)
      iex> adapter.config.database
      1

  """
  @spec new(opts()) :: t()
  def new(opts \\ []) do
    config = Map.merge(@default_config, Map.new(opts))
    adapter_id = generate_adapter_id()

    # Start Redis connection
    connection_opts =
      [
        host: config.host,
        port: config.port,
        password: config.password,
        database: config.database,
        timeout: config.timeout
      ]
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)

    {:ok, conn} = Redix.start_link(connection_opts)

    %__MODULE__{
      adapter_id: adapter_id,
      connection: conn,
      config: config,
      metrics: %{
        operations: 0,
        cache_hits: 0,
        cache_misses: 0,
        pub_sub_messages: 0,
        errors: 0
      }
    }
  end

  @doc """
  Retrieves a value by its key.

  Returns `{:ok, value}` if found, `{:error, :not_found}` otherwise.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.put(adapter, "key1", "value1")
      iex> PrismaticStorageRedis.get(adapter, "key1")
      {:ok, "value1"}
      iex> PrismaticStorageRedis.get(adapter, "nonexistent")
      {:error, :not_found}

  """
  @spec get(t(), key(), opts()) :: {:ok, value()} | {:error, :not_found | term()}
  def get(%__MODULE__{connection: conn, config: config} = adapter, key, _opts \\ []) do
    redis_key = build_key(config, key)

    case Redix.command(conn, ["GET", redis_key]) do
      {:ok, nil} ->
        update_metrics(adapter, :cache_miss)
        {:error, :not_found}

      {:ok, serialized_value} ->
        update_metrics(adapter, :cache_hit)
        {:ok, deserialize_value(serialized_value, config.serializer)}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Stores a value with the given key.

  ## Options

  - `:ttl` - Time to live in seconds (overrides default)
  - `:nx` - Only set if key doesn't exist
  - `:xx` - Only set if key exists

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.put(adapter, "key1", "value1")
      :ok
      iex> PrismaticStorageRedis.put(adapter, "key2", %{name: "John"}, ttl: 3600)
      :ok

  """
  @spec put(t(), key(), value(), opts()) :: :ok | {:error, term()}
  def put(%__MODULE__{connection: conn, config: config} = adapter, key, value, opts \\ []) do
    redis_key = build_key(config, key)
    serialized_value = serialize_value(value, config.serializer)

    command = build_set_command(redis_key, serialized_value, opts, config)

    case Redix.command(conn, command) do
      {:ok, "OK"} ->
        update_metrics(adapter, :operation)
        :ok

      {:ok, nil} ->
        # SET with NX/XX conditions not met
        {:error, :condition_not_met}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Deletes a value by its key.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.put(adapter, "key1", "value1")
      iex> PrismaticStorageRedis.delete(adapter, "key1")
      :ok
      iex> PrismaticStorageRedis.get(adapter, "key1")
      {:error, :not_found}

  """
  @spec delete(t(), key(), opts()) :: :ok | {:error, term()}
  def delete(%__MODULE__{connection: conn, config: config} = adapter, key, _opts \\ []) do
    redis_key = build_key(config, key)

    case Redix.command(conn, ["DEL", redis_key]) do
      {:ok, _count} ->
        update_metrics(adapter, :operation)
        :ok

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Validates a key according to Redis constraints.

  ## Examples

      iex> PrismaticStorageRedis.validate_key("valid_key")
      :ok

      iex> PrismaticStorageRedis.validate_key("")
      {:error, :invalid_key}

  """
  @spec validate_key(key()) :: :ok | {:error, :invalid_key}
  def validate_key(key) when is_binary(key) and byte_size(key) > 0 and byte_size(key) <= 512,
    do: :ok

  def validate_key(_), do: {:error, :invalid_key}

  @doc """
  Normalizes a key to ensure consistent storage.

  ## Examples

      iex> PrismaticStorageRedis.normalize_key("USER:123")
      "user:123"

      iex> PrismaticStorageRedis.normalize_key(123)
      "123"

  """
  @spec normalize_key(term()) :: key()
  def normalize_key(key) when is_binary(key) do
    String.downcase(key)
  end

  @spec normalize_key(term()) :: term()
  def normalize_key(key) do
    key |> to_string() |> String.downcase()
  end

  @doc """
  Generates a unique key for storage.

  Uses UUID v4 for globally unique key generation, suitable for distributed
  Redis deployments across multiple nodes.

  ## Examples

      iex> key1 = PrismaticStorageRedis.generate_key()
      iex> key2 = PrismaticStorageRedis.generate_key()
      iex> key1 != key2
      true

      iex> key = PrismaticStorageRedis.generate_key()
      iex> is_binary(key)
      true

      iex> key = PrismaticStorageRedis.generate_key()
      iex> String.length(key)
      36

  """
  @spec generate_key() :: String.t()
  def generate_key do
    <<u0::48, _::4, u1::12, _::2, u2::62>> = :crypto.strong_rand_bytes(16)

    <<u0::48, 4::4, u1::12, 2::2, u2::62>>
    |> uuid_to_string()
  end

  @doc """
  Executes queries and operations against Redis.

  ## Query Types

  - `{:scan, pattern}` - Scan keys matching pattern
  - `{:keys, pattern}` - Get keys matching pattern (use with caution)
  - `{:info, section}` - Get Redis server information
  - `{:command, cmd}` - Execute raw Redis command

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.put(adapter, "user:1", "Alice")
      iex> PrismaticStorageRedis.put(adapter, "user:2", "Bob")
      iex> {:ok, results} = PrismaticStorageRedis.query(adapter, {:scan, "user:*"})
      iex> length(results) >= 2
      true

  """
  @spec query(t(), term(), opts()) :: {:ok, [term()]} | {:error, term()}
  def query(adapter, query_spec, opts \\ [])

  @spec query(term(), term(), term(), term(), term()) :: term()
  def query(%__MODULE__{connection: conn, config: config} = adapter, {:scan, pattern}, opts) do
    redis_pattern = build_key(config, pattern)
    cursor = Keyword.get(opts, :cursor, "0")
    count = Keyword.get(opts, :count, 10)

    case Redix.command(conn, ["SCAN", cursor, "MATCH", redis_pattern, "COUNT", count]) do
      {:ok, [_new_cursor, keys]} ->
        # Remove prefix from keys and get values
        results =
          keys
          |> Enum.map(&remove_key_prefix(&1, config))
          |> Enum.map(fn key ->
            case get(adapter, key) do
              {:ok, value} -> {key, value}
              _ -> nil
            end
          end)
          |> Enum.reject(&is_nil/1)

        update_metrics(adapter, :query)
        {:ok, results}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @spec query(term(), term(), term(), term(), term()) :: term()
  def query(%__MODULE__{connection: conn, config: config} = adapter, {:keys, pattern}, _opts) do
    redis_pattern = build_key(config, pattern)

    case Redix.command(conn, ["KEYS", redis_pattern]) do
      {:ok, keys} ->
        results =
          keys
          |> Enum.map(&remove_key_prefix(&1, config))
          |> Enum.map(fn key ->
            case get(adapter, key) do
              {:ok, value} -> {key, value}
              _ -> nil
            end
          end)
          |> Enum.reject(&is_nil/1)

        update_metrics(adapter, :query)
        {:ok, results}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @spec query(term(), term(), term(), term()) :: term()
  def query(%__MODULE__{connection: conn} = adapter, {:info, section}, _opts) do
    case Redix.command(conn, ["INFO", section]) do
      {:ok, info_string} ->
        parsed_info = parse_info_string(info_string)
        update_metrics(adapter, :query)
        {:ok, parsed_info}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  def query(%__MODULE__{connection: conn} = adapter, {:command, command}, _opts)
      when is_list(command) do
    case Redix.command(conn, command) do
      {:ok, result} ->
        update_metrics(adapter, :query)
        {:ok, result}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @spec query(term(), term(), term()) :: term()
  def query(_adapter, _query_spec, _opts) do
    {:error, :unsupported_query}
  end

  @doc """
  Counts keys matching the given pattern.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.put(adapter, "user:1", "Alice")
      iex> PrismaticStorageRedis.put(adapter, "user:2", "Bob")
      iex> {:ok, count} = PrismaticStorageRedis.count(adapter, "user:*")
      iex> count >= 2
      true

  """
  @spec count(t(), String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(%__MODULE__{connection: conn, config: config} = adapter, pattern) do
    redis_pattern = build_key(config, pattern)

    # Use EVAL with Lua script for atomic counting
    lua_script = """
    local keys = redis.call('KEYS', ARGV[1])
    return #keys
    """

    case Redix.command(conn, ["EVAL", lua_script, "0", redis_pattern]) do
      {:ok, count} ->
        update_metrics(adapter, :query)
        {:ok, count}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Creates a stream for reading data from Redis.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> for i <- 1..5, do: PrismaticStorageRedis.put(adapter, "item:" <> Integer.to_string(i), "value" <> Integer.to_string(i))
      iex> stream = PrismaticStorageRedis.stream(adapter, pattern: "item:*")
      iex> results = stream |> Enum.take(3)
      iex> length(results)
      3

  """
  @spec stream(t(), opts()) :: Enumerable.t()
  def stream(%__MODULE__{connection: conn, config: config}, opts \\ []) do
    pattern = Keyword.get(opts, :pattern, "*")
    batch_size = Keyword.get(opts, :batch_size, 100)
    redis_pattern = build_key(config, pattern)

    Stream.unfold("0", fn cursor ->
      case cursor do
        # End of scan
        "0" when cursor != "0" ->
          nil

        current_cursor ->
          case Redix.command(conn, [
                 "SCAN",
                 current_cursor,
                 "MATCH",
                 redis_pattern,
                 "COUNT",
                 batch_size
               ]) do
            {:ok, [new_cursor, [_ | _] = keys]} ->
              results =
                keys
                |> Enum.map(&remove_key_prefix(&1, config))
                |> Enum.map(fn key ->
                  case get(%__MODULE__{connection: conn, config: config}, key) do
                    {:ok, value} -> {key, value}
                    _ -> nil
                  end
                end)
                |> Enum.reject(&is_nil/1)

              if new_cursor == "0" do
                {results, nil}
              else
                {results, new_cursor}
              end

            _ ->
              nil
          end
      end
    end)
    |> Stream.flat_map(& &1)
  end

  @doc """
  Streams data into Redis storage with batching for efficiency.

  Consumes a stream of {key, value} tuples and writes them to Redis in batches
  using pipelining for optimal performance.

  ## Options

  - `:batch_size` - Number of items to write per batch (default: 1000)
  - `:ttl` - Time to live in seconds for all keys

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> data_stream = Stream.map(1..1000, fn idx -> {"key:\#{idx}", "value\#{idx}"} end)
      iex> PrismaticStorageRedis.stream_into(adapter, data_stream)
      :ok

      iex> # With options
      iex> adapter = PrismaticStorageRedis.new()
      iex> data_stream = Stream.map(1..1000, fn idx -> {"key:\#{idx}", "value\#{idx}"} end)
      iex> PrismaticStorageRedis.stream_into(adapter, data_stream, batch_size: 500, ttl: 3600)
      :ok

  """
  @spec stream_into(t(), Enumerable.t(), opts()) :: :ok | {:error, term()}
  def stream_into(%__MODULE__{connection: conn, config: config} = adapter, stream, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)
    ttl = Keyword.get(opts, :ttl, config.default_ttl)

    try do
      stream
      |> Stream.chunk_every(batch_size)
      |> Enum.each(fn batch ->
        # Build pipeline commands for batch
        commands =
          Enum.map(batch, fn {key, value} ->
            redis_key = build_key(config, key)
            serialized_value = serialize_value(value, config.serializer)

            case ttl do
              nil -> ["SET", redis_key, serialized_value]
              seconds -> ["SET", redis_key, serialized_value, "EX", seconds]
            end
          end)

        # Execute batch via pipeline
        case Redix.pipeline(conn, commands) do
          {:ok, _results} ->
            update_metrics(adapter, :operation)
            :ok

          {:error, error} ->
            update_metrics(adapter, :error)
            throw({:pipeline_error, error})
        end
      end)

      :ok
    catch
      {:pipeline_error, error} -> {:error, error}
      error -> {:error, error}
    end
  end

  @doc """
  Subscribes to Redis pub/sub channels for real-time events.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.subscribe(adapter, "user_events", fn event ->
      ...>   IO.puts("Received event: " <> inspect(event))
      ...> end)
      :ok

  """
  @spec subscribe(t(), String.t(), function()) :: {:ok, map()} | {:error, term()}
  def subscribe(%__MODULE__{config: config} = adapter, channel, callback) do
    # Start a separate connection for pub/sub
    connection_opts =
      [
        host: config.host,
        port: config.port,
        password: config.password,
        database: config.database
      ]
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)

    case Redix.PubSub.start_link(connection_opts) do
      {:ok, pubsub} ->
        Redix.PubSub.subscribe(pubsub, channel, self())

        # Start message handling process
        handler_pid = spawn_link(fn -> handle_pubsub_messages(pubsub, callback, adapter) end)

        # Return subscription handle for cleanup
        subscription = %{
          pubsub: pubsub,
          handler: handler_pid,
          channel: channel,
          adapter_id: adapter.adapter_id
        }

        {:ok, subscription}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Unsubscribes from a Redis pub/sub channel and cleans up resources.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> {:ok, subscription} = PrismaticStorageRedis.subscribe(adapter, "user_events", fn event ->
      ...>   IO.puts("Event: \#{inspect(event)}")
      ...> end)
      iex> PrismaticStorageRedis.unsubscribe(adapter, subscription)
      :ok

  """
  @spec unsubscribe(t(), map()) :: :ok | {:error, term()}
  def unsubscribe(%__MODULE__{} = _adapter, subscription) do
    # Unsubscribe from Redis channel
    Redix.PubSub.unsubscribe(subscription.pubsub, [subscription.channel])

    # Stop handler process
    if Process.alive?(subscription.handler) do
      Process.exit(subscription.handler, :normal)
    end

    # Stop pubsub connection
    if Process.alive?(subscription.pubsub) do
      GenServer.stop(subscription.pubsub, :normal)
    end

    :ok
  rescue
    error ->
      {:error, error}
  end

  @doc """
  Emits an event to storage observers (Observable trait implementation).

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.emit_event(adapter, :put, %{key: "user:123", value: "data"})
      :ok

  """
  @spec emit_event(t(), atom(), map()) :: :ok
  def emit_event(%__MODULE__{} = _adapter, _event_type, _metadata) do
    # For Redis, events are handled via pub/sub channels
    # This is a no-op implementation for trait compliance
    :ok
  end

  @doc """
  Publishes an event to a Redis pub/sub channel.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.publish_event(adapter, "user_events", "user_login", %{user_id: 123})
      :ok

  """
  @spec publish_event(t(), String.t(), String.t(), map()) :: :ok | {:error, term()}
  def publish_event(%__MODULE__{connection: conn} = adapter, channel, event_type, data) do
    event = %{
      type: event_type,
      data: data,
      timestamp: System.system_time(:millisecond)
    }

    serialized_event = serialize_value(event, adapter.config.serializer)

    case Redix.command(conn, ["PUBLISH", channel, serialized_event]) do
      {:ok, _subscriber_count} ->
        update_metrics(adapter, :pub_sub_message)
        :ok

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Gets performance metrics for the adapter.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> metrics = PrismaticStorageRedis.get_metrics(adapter)
      iex> Map.has_key?(metrics, :operations)
      true

  """
  @spec get_metrics(t()) :: map()
  def get_metrics(%__MODULE__{metrics: metrics, connection: conn}) do
    # Get Redis info for additional metrics
    redis_info =
      case Redix.command(conn, ["INFO", "memory"]) do
        {:ok, info_string} ->
          parse_info_string(info_string)

        _ ->
          %{}
      end

    Map.merge(metrics, redis_info)
  end

  @doc """
  Performs a health check on the Redis adapter.

  Tests Redis functionality including:
  - PING command test (connection verification)
  - Write/read operations
  - Memory availability check
  - Connection status verification

  Returns `:ok` if all checks pass, `{:error, reason}` otherwise.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.health_check(adapter)
      :ok
  """
  @spec health_check(t()) :: :ok | {:error, term()}
  def health_check(%__MODULE__{connection: conn} = adapter) do
    with :ok <- check_ping(conn),
         :ok <- check_write_read_operations(adapter),
         :ok <- check_memory_availability(conn) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Private functions

  defp check_ping(conn) do
    try do
      case Redix.command(conn, ["PING"], timeout: 5_000) do
        {:ok, "PONG"} -> :ok
        {:ok, other} -> {:error, {:unexpected_ping_response, other}}
        {:error, reason} -> {:error, {:ping_failed, reason}}
      end
    rescue
      exception -> {:error, {:ping_exception, Exception.message(exception)}}
    end
  end

  defp check_write_read_operations(adapter) do
    test_key = "health_check_#{:erlang.system_time(:millisecond)}"
    test_value = %{check: :health, timestamp: DateTime.utc_now()}

    try do
      # Test write
      case put(adapter, test_key, test_value, timeout: 5_000) do
        :ok ->
          # Test read
          case get(adapter, test_key) do
            {:ok, ^test_value} ->
              # Clean up
              delete(adapter, test_key)
              :ok

            {:ok, _other} ->
              delete(adapter, test_key)
              {:error, :data_mismatch}

            {:error, reason} ->
              {:error, {:read_failed, reason}}
          end

        {:error, reason} ->
          {:error, {:write_failed, reason}}
      end
    rescue
      exception -> {:error, {:operation_exception, Exception.message(exception)}}
    end
  end

  defp check_memory_availability(conn) do
    try do
      case Redix.command(conn, ["INFO", "memory"], timeout: 5_000) do
        {:ok, info_string} ->
          memory_info = parse_info_string(info_string)

          # Check if memory usage is reasonable (not using more than 90% of max memory)
          case {Map.get(memory_info, "used_memory"), Map.get(memory_info, "maxmemory")} do
            {used, max} when is_integer(used) and is_integer(max) and max > 0 ->
              usage_percent = used / max * 100

              if usage_percent < 90 do
                :ok
              else
                {:error, {:memory_threshold_exceeded, usage_percent}}
              end

            {used, 0} when is_integer(used) ->
              # No max memory limit set, just check that we have some memory info
              :ok

            _ ->
              # Can't determine memory status, assume OK
              :ok
          end

        {:error, reason} ->
          {:error, {:memory_check_failed, reason}}
      end
    rescue
      exception -> {:error, {:memory_check_exception, Exception.message(exception)}}
    end
  end

  defp generate_adapter_id do
    "redis_#{System.unique_integer([:positive])}"
  end

  defp uuid_to_string(<<u0::32, u1::16, u2::16, u3::16, u4::48>>) do
    [
      Base.encode16(<<u0::32>>, case: :lower),
      Base.encode16(<<u1::16>>, case: :lower),
      Base.encode16(<<u2::16>>, case: :lower),
      Base.encode16(<<u3::16>>, case: :lower),
      Base.encode16(<<u4::48>>, case: :lower)
    ]
    |> Enum.join("-")
  end

  defp build_key(config, key) do
    "#{config.key_prefix}#{key}"
  end

  defp remove_key_prefix(redis_key, config) do
    String.replace_prefix(redis_key, config.key_prefix, "")
  end

  defp build_set_command(key, value, opts, config) do
    base_command = ["SET", key, value]

    # Add TTL if specified
    command_with_ttl =
      case Keyword.get(opts, :ttl, config.default_ttl) do
        nil -> base_command
        ttl when is_integer(ttl) -> base_command ++ ["EX", ttl]
      end

    # Add conditional flags
    case {Keyword.get(opts, :nx), Keyword.get(opts, :xx)} do
      {true, _} -> command_with_ttl ++ ["NX"]
      {_, true} -> command_with_ttl ++ ["XX"]
      _ -> command_with_ttl
    end
  end

  defp serialize_value(value, serializer) do
    case serializer.encode(value) do
      {:ok, json} -> json
      json when is_binary(json) -> json
      _ -> to_string(value)
    end
  end

  defp deserialize_value(serialized_value, serializer) do
    case serializer.decode(serialized_value) do
      {:ok, value} -> value
      # Return as-is if deserialization fails
      {:error, _} -> serialized_value
      value -> value
    end
  end

  defp parse_info_string(info_string) do
    info_string
    |> String.split("\r\n")
    |> Enum.reject(&(String.starts_with?(&1, "#") or &1 == ""))
    |> Enum.map(&String.split(&1, ":"))
    |> Enum.filter(&(length(&1) == 2))
    |> Enum.into(%{}, fn [key, value] ->
      parsed_value =
        case Integer.parse(value) do
          {int_val, ""} -> int_val
          _ -> value
        end

      {key, parsed_value}
    end)
  end

  defp handle_pubsub_messages(pubsub, callback, adapter) do
    receive do
      {:redix_pubsub, ^pubsub, _ref, :subscribed, %{channel: _channel}} ->
        handle_pubsub_messages(pubsub, callback, adapter)

      {:redix_pubsub, ^pubsub, _ref, :message, %{channel: _channel, payload: payload}} ->
        event = deserialize_value(payload, adapter.config.serializer)
        callback.(event)
        update_metrics(adapter, :pub_sub_message)
        handle_pubsub_messages(pubsub, callback, adapter)

      {:redix_pubsub, ^pubsub, _ref, :disconnected, _} ->
        # Handle reconnection logic here
        Process.sleep(adapter.config.reconnection_delay)
        handle_pubsub_messages(pubsub, callback, adapter)
    end
  end

  defp update_metrics(%__MODULE__{adapter_id: id}, metric_type) do
    current =
      Process.get({:metrics, id}, %{
        operations: 0,
        cache_hits: 0,
        cache_misses: 0,
        pub_sub_messages: 0,
        errors: 0
      })

    updated =
      case metric_type do
        :operation -> Map.update(current, :operations, 0, &(&1 + 1))
        :cache_hit -> Map.update(current, :cache_hits, 0, &(&1 + 1))
        :cache_miss -> Map.update(current, :cache_misses, 0, &(&1 + 1))
        :pub_sub_message -> Map.update(current, :pub_sub_messages, 0, &(&1 + 1))
        :error -> Map.update(current, :errors, 0, &(&1 + 1))
        :query -> Map.update(current, :queries, 0, &(&1 + 1))
      end

    Process.put({:metrics, id}, updated)
  end
end
