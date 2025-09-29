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
  def normalize_key(key) when is_binary(key), do: String.downcase(key)
  def normalize_key(key), do: key |> to_string() |> String.downcase()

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
  Subscribes to Redis pub/sub channels for real-time events.

  ## Examples

      iex> adapter = PrismaticStorageRedis.new()
      iex> PrismaticStorageRedis.subscribe(adapter, "user_events", fn event ->
      ...>   IO.puts("Received event: " <> inspect(event))
      ...> end)
      :ok

  """
  @spec subscribe(t(), String.t(), function()) :: :ok | {:error, term()}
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
        spawn_link(fn -> handle_pubsub_messages(pubsub, callback, adapter) end)

        :ok

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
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

  # Private functions

  defp generate_adapter_id do
    "redis_#{System.unique_integer([:positive])}"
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
