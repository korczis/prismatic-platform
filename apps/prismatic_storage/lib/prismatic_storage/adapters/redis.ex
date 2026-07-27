defmodule PrismaticStorage.Adapters.Redis do
  @moduledoc """
  Redis cache and pub/sub storage adapter for Prismatic Storage system.

  This adapter provides high-performance in-memory caching with pub/sub messaging,
  data structures (lists, sets, sorted sets, hashes), and stream operations,
  making it ideal for caching, sessions, real-time data, and message queuing.

  ## Features

  - **Ultra-Fast Caching**: Sub-millisecond read/write operations
  - **Data Structures**: Strings, lists, sets, sorted sets, hashes, streams
  - **Pub/Sub Messaging**: Real-time message broadcasting
  - **Expiration**: Automatic key expiration (TTL support)
  - **Transactions**: MULTI/EXEC command pipelining
  - **Persistence Options**: RDB snapshots and AOF logging

  ## Configuration

      config :prismatic_storage_redis, PrismaticStorage.Adapters.Redis,
        host: "localhost",
        port: 6379,
        password: nil,
        database: 0,
        pool_size: 10,
        timeout: 5_000,
        max_connections: 50

  ## Usage

      # Create a new adapter instance
      adapter = PrismaticStorage.Adapters.Redis.new(host: "localhost", port: 6379)

      # Basic operations
      PrismaticStorage.Adapters.Redis.put(adapter, "user:123", %{name: "John"})
      {:ok, user} = PrismaticStorage.Adapters.Redis.get(adapter, "user:123")

      # With expiration (TTL)
      PrismaticStorage.Adapters.Redis.put(adapter, "session:abc", data, ttl: 3600)

      # Pub/Sub operations
      PrismaticStorage.Adapters.Redis.publish(adapter, "events", %{event: "user_login"})
      {:ok, _sub} = PrismaticStorage.Adapters.Redis.subscribe(adapter, "events", callback)

      # Data structures
      PrismaticStorage.Adapters.Redis.lpush(adapter, "queue:tasks", %{id: 1})
      {:ok, task} = PrismaticStorage.Adapters.Redis.lpop(adapter, "queue:tasks")

  ## Doctests

      adapter = PrismaticStorage.Adapters.Redis.new(host: "localhost", port: 6379)
      is_struct(adapter, PrismaticStorage.Adapters.Redis)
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

  require Logger

  defstruct [
    :adapter_id,
    :connection,
    :config,
    :metrics,
    :pubsub_handlers
  ]

  @type t :: %__MODULE__{
          adapter_id: String.t(),
          connection: reference(),
          config: map(),
          metrics: map(),
          pubsub_handlers: map()
        }

  @type key :: String.t()
  @type value :: term()
  @type opts :: keyword()

  @default_config %{
    host: "localhost",
    port: 6379,
    password: nil,
    database: 0,
    timeout: 5_000,
    pool_size: 10,
    max_connections: 50,
    serializer: Jason,
    ssl: false,
    reconnect_interval: 1_000
  }

  @doc """
  Creates a new Redis adapter instance.

  ## Options

  - `:host` - Redis server hostname (default: "localhost")
  - `:port` - Redis server port (default: 6379)
  - `:password` - Redis authentication password (optional)
  - `:database` - Redis database number 0-15 (default: 0)
  - `:timeout` - Command timeout in milliseconds (default: 5,000)
  - `:pool_size` - Connection pool size (default: 10)
  - `:max_connections` - Maximum concurrent connections (default: 50)
  - `:serializer` - JSON serializer module (default: Jason)
  - `:ssl` - Enable SSL/TLS connections (default: false)
  - `:reconnect_interval` - Milliseconds between reconnection attempts (default: 1,000)

  ## Examples

      adapter = PrismaticStorage.Adapters.Redis.new(host: "localhost", port: 6379)
      is_struct(adapter, PrismaticStorage.Adapters.Redis)
      true

      adapter = PrismaticStorage.Adapters.Redis.new(host: "redis.example.com", port: 6380, password: "secret")
      adapter.config.host
      "redis.example.com"
  """
  @spec new(opts()) :: t()
  def new(opts \\ []) do
    # Extract connection if provided (for tests with pre-established connections)
    {connection, opts} = Keyword.pop(opts, :connection)

    config =
      @default_config
      |> Map.merge(Map.new(opts))

    adapter_id = generate_adapter_id()

    # Use provided connection PID or create a reference placeholder
    conn = if is_pid(connection), do: connection, else: make_ref()

    %__MODULE__{
      adapter_id: adapter_id,
      connection: conn,
      config: config,
      metrics: %{
        operations: 0,
        queries: 0,
        cache_hits: 0,
        cache_misses: 0,
        pubsub_messages: 0,
        errors: 0
      },
      pubsub_handlers: %{}
    }
  end

  @doc """
  Retrieves a value by its key from cache.

  Returns `{:ok, value}` if found, `{:error, :not_found}` otherwise.
  """
  @spec get(t(), key(), opts()) :: {:ok, value()} | {:error, :not_found | term()}
  def get(%__MODULE__{config: config} = adapter, key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      case execute_redis(adapter, ["GET", key], timeout) do
        {:ok, nil} ->
          update_metrics(adapter, :cache_miss)
          {:error, :not_found}

        {:ok, serialized_value} ->
          update_metrics(adapter, :cache_hit)
          {:ok, deserialize_value(serialized_value, config.serializer)}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Stores a value in Redis cache with optional TTL.
  """
  @spec put(t(), key(), value(), opts()) :: :ok | {:error, term()}
  def put(%__MODULE__{config: config} = adapter, key, value, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    ttl = Keyword.get(opts, :ttl, nil)
    serialized_value = serialize_value(value, config.serializer)

    try do
      command =
        if ttl do
          ["SET", key, serialized_value, "EX", to_string(ttl)]
        else
          ["SET", key, serialized_value]
        end

      case execute_redis(adapter, command, timeout) do
        {:ok, "OK"} ->
          update_metrics(adapter, :operation)
          :ok
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Deletes a value from Redis cache.
  """
  @spec delete(t(), key(), opts()) :: :ok | {:error, term()}
  def delete(%__MODULE__{config: config} = adapter, key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      case execute_redis(adapter, ["DEL", key], timeout) do
        {:ok, _} ->
          update_metrics(adapter, :operation)
          :ok
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Validates a Redis key.
  """
  @spec validate_key(key()) :: :ok | {:error, :invalid_key}
  def validate_key(key) when is_binary(key) and byte_size(key) > 0 and byte_size(key) <= 512,
    do: :ok

  def validate_key(_), do: {:error, :invalid_key}

  @doc """
  Normalizes a key for Redis operations.
  """
  @spec normalize_key(term()) :: key()
  def normalize_key(key) when is_binary(key), do: key
  def normalize_key(key), do: key |> to_string()

  @doc """
  Generates a unique cache key using UUID v4.
  """
  @spec generate_key() :: String.t()
  def generate_key do
    <<u0::32, u1::16, _::4, u2::12, _::2, u3::14, u4::48>> = :crypto.strong_rand_bytes(16)

    <<u0::32, u1::16, 4::4, u2::12, 2::2, u3::14, u4::48>>
    |> uuid_to_string()
  end

  @doc """
  Executes a query against Redis (arity 2).
  """
  @spec query(t(), term()) :: {:ok, [term()]} | {:error, term()}
  def query(%__MODULE__{} = adapter, query_spec) do
    query(adapter, query_spec, [])
  end

  @doc """
  Executes a query against Redis with options.
  """
  @spec query(t(), term(), opts()) :: {:ok, [term()]} | {:error, term()}
  def query(%__MODULE__{config: config} = adapter, :all, opts) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    limit = Keyword.get(opts, :limit, 1000)

    try do
      case execute_redis(adapter, ["SCAN", "0", "COUNT", to_string(limit)], timeout) do
        {:ok, [_cursor, keys]} ->
          update_metrics(adapter, :query)
          {:ok, keys}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  def query(%__MODULE__{} = adapter, command, opts) when is_list(command) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    try do
      case execute_redis(adapter, command, timeout) do
        {:ok, result} ->
          update_metrics(adapter, :query)
          {:ok, result}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  def query(_adapter, _query_spec, _opts), do: {:error, :unsupported_query}

  @doc """
  Publishes a message to a Redis channel.
  """
  @spec publish(t(), String.t(), value(), opts()) :: {:ok, non_neg_integer()} | {:error, term()}
  def publish(%__MODULE__{config: config} = adapter, channel, message, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    serialized_message = serialize_value(message, config.serializer)

    try do
      case execute_redis(adapter, ["PUBLISH", channel, serialized_message], timeout) do
        {:ok, num_subscribers} ->
          update_metrics(adapter, :pubsub_message)
          {:ok, num_subscribers}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Subscribes to a Redis channel with a callback handler.
  """
  @spec subscribe(t(), String.t(), function(), opts()) :: {:ok, reference()} | {:error, term()}
  def subscribe(%__MODULE__{} = adapter, channel, handler, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)
    subscription_id = generate_subscription_id()

    try do
      case execute_redis(adapter, ["SUBSCRIBE", channel], timeout) do
        {:ok, _subscription} ->
          handlers = Map.put(adapter.pubsub_handlers, subscription_id, handler)
          updated_adapter = %{adapter | pubsub_handlers: handlers}
          update_metrics(updated_adapter, :pubsub_message)
          {:ok, subscription_id}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Unsubscribes from a Redis channel.
  """
  @spec unsubscribe(t(), reference(), opts()) :: :ok | {:error, term()}
  def unsubscribe(%__MODULE__{} = adapter, subscription_id, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    try do
      handlers = Map.delete(adapter.pubsub_handlers, subscription_id)
      updated_adapter = %{adapter | pubsub_handlers: handlers}

      case execute_redis(updated_adapter, ["UNSUBSCRIBE"], timeout) do
        {:ok, _} -> :ok
        {:error, reason} -> {:error, reason}
      end
    rescue
      # ZERO:RESCUE_OK - case above already exhausts {:ok,_}/{:error,_} from execute_redis; no known raise source remains here, kept as defensive boundary
      error -> {:error, error}
    end
  end

  @doc """
  Pushes a value to the head of a Redis list.
  """
  @spec lpush(t(), key(), value(), opts()) :: {:ok, non_neg_integer()} | {:error, term()}
  def lpush(%__MODULE__{config: config} = adapter, key, value, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    serialized_value = serialize_value(value, config.serializer)

    try do
      case execute_redis(adapter, ["LPUSH", key, serialized_value], timeout) do
        {:ok, length} ->
          update_metrics(adapter, :operation)
          {:ok, length}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Pops a value from the head of a Redis list.
  """
  @spec lpop(t(), key(), opts()) :: {:ok, value()} | {:error, :not_found | term()}
  def lpop(%__MODULE__{config: config} = adapter, key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      case execute_redis(adapter, ["LPOP", key], timeout) do
        {:ok, nil} ->
          {:error, :not_found}

        {:ok, serialized_value} ->
          update_metrics(adapter, :operation)
          {:ok, deserialize_value(serialized_value, config.serializer)}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Gets the length of a Redis list.
  """
  @spec llen(t(), key(), opts()) :: {:ok, non_neg_integer()} | {:error, term()}
  def llen(%__MODULE__{config: config} = adapter, key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      case execute_redis(adapter, ["LLEN", key], timeout) do
        {:ok, length} ->
          update_metrics(adapter, :query)
          {:ok, length}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Adds a member to a Redis set.
  """
  @spec sadd(t(), key(), value(), opts()) :: {:ok, non_neg_integer()} | {:error, term()}
  def sadd(%__MODULE__{config: config} = adapter, key, value, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    serialized_value = serialize_value(value, config.serializer)

    try do
      case execute_redis(adapter, ["SADD", key, serialized_value], timeout) do
        {:ok, count} ->
          update_metrics(adapter, :operation)
          {:ok, count}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Gets all members of a Redis set.
  """
  @spec smembers(t(), key(), opts()) :: {:ok, [value()]} | {:error, term()}
  def smembers(%__MODULE__{config: config} = adapter, key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      case execute_redis(adapter, ["SMEMBERS", key], timeout) do
        {:ok, members} ->
          deserialized = Enum.map(members, &deserialize_value(&1, config.serializer))
          update_metrics(adapter, :query)
          {:ok, deserialized}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Counts keys matching a pattern using SCAN.
  """
  @spec count(t(), term()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(%__MODULE__{config: config} = adapter, :all) do
    timeout = config.timeout

    try do
      case execute_redis(adapter, ["DBSIZE"], timeout) do
        {:ok, count} ->
          update_metrics(adapter, :query)
          {:ok, count}
      end
    rescue
      error in [CaseClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Creates a stream for reading cache entries.
  """
  @spec stream(t(), opts()) :: Enumerable.t()
  def stream(%__MODULE__{config: config} = adapter, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)
    timeout = Keyword.get(opts, :timeout, config.timeout)

    Stream.resource(
      fn -> {0, []} end,
      fn
        {cursor, _} when cursor == "0" ->
          {:halt, nil}

        {_cursor, _} ->
          case execute_redis(adapter, ["SCAN", "0", "COUNT", to_string(batch_size)], timeout) do
            {:ok, [new_cursor, keys]} ->
              {keys, {new_cursor, keys}}

            {:ok, _other} ->
              # Unexpected response format, halt iteration
              {:halt, nil}

            {:error, _} ->
              {:halt, nil}
          end

        _ ->
          {:halt, nil}
      end,
      fn _ -> :ok end
    )
  end

  @doc """
  Streams data into Redis with batching.
  """
  @spec stream_into(t(), Enumerable.t(), opts()) :: :ok | {:error, term()}
  def stream_into(%__MODULE__{config: config} = adapter, stream, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)
    timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      stream
      |> Stream.chunk_every(batch_size)
      |> Enum.each(fn batch ->
        Enum.each(batch, fn {key, value} ->
          put(adapter, key, value, timeout: timeout)
        end)

        update_metrics(adapter, :operation)
      end)

      :ok
    rescue
      error in [FunctionClauseError] ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Executes a function within a Redis MULTI/EXEC transaction.
  """
  @spec transaction(t(), function(), opts()) :: {:ok, term()} | {:error, term()}
  def transaction(%__MODULE__{} = adapter, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    try do
      case execute_redis(adapter, ["MULTI"], timeout) do
        {:ok, "OK"} ->
          _ = fun.(adapter)

          case execute_redis(adapter, ["EXEC"], timeout) do
            {:ok, responses} ->
              {:ok, responses}
          end
      end
    rescue
      # ZERO:RESCUE_OK - fun/1 is caller-supplied and may raise arbitrary exceptions mid-transaction; must always issue DISCARD and surface the error, narrowing would risk skipping rollback
      error ->
        execute_redis(adapter, ["DISCARD"], adapter.config.timeout)
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Emits an event to Observable trait subscribers.

  This is used for monitoring and auditing storage operations.
  Events are published to a Redis pub/sub channel for distributed observability.

  ## Event Structure

  Events are published as JSON with the following structure:
  - `event_type`: The type of event (e.g., :put, :get, :delete)
  - `metadata`: Additional metadata about the operation
  - `timestamp`: ISO8601 timestamp of the event
  - `source`: Identifier of the emitting adapter

  ## Channels

  Events are published to: `prismatic:storage:events:{event_type}`
  """
  @spec emit_event(t(), atom(), map()) :: :ok
  def emit_event(%__MODULE__{} = adapter, event_type, metadata) do
    # Build event payload
    event = %{
      event_type: event_type,
      metadata: metadata,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      source: "redis_adapter",
      adapter_id: Map.get(adapter.config, :id, "default")
    }

    # Publish to Redis pub/sub channel
    channel = "prismatic:storage:events:#{event_type}"

    try do
      payload = Jason.encode!(event)
      execute_redis(adapter, ["PUBLISH", channel, payload], adapter.config.timeout)

      # Also emit telemetry event for local observability
      :telemetry.execute(
        [:prismatic_storage, :redis, :event],
        %{count: 1},
        %{event_type: event_type, metadata: metadata}
      )

      :ok
    rescue
      # ZERO:RESCUE_OK - guards Jason.encode!/1 and :telemetry.execute/3 (arbitrary attached handlers); event emission must never break the calling storage operation
      error ->
        # Log but don't fail - event emission should not break operations
        require Logger
        Logger.debug("Failed to emit event #{event_type}: #{inspect(error)}")
        :ok
    end
  end

  @doc """
  Gets performance metrics for the adapter.
  """
  @spec get_metrics(t()) :: map()
  def get_metrics(%__MODULE__{metrics: metrics}), do: metrics

  @doc """
  Performs a health check on the Redis adapter.
  """
  @spec health_check(t()) :: :ok | {:error, term()}
  def health_check(%__MODULE__{} = adapter) do
    with :ok <- check_connection(adapter),
         :ok <- check_command_execution(adapter),
         :ok <- check_write_read_operations(adapter) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Private functions

  defp check_connection(%__MODULE__{config: config} = adapter) do
    case execute_redis(adapter, ["PING"], config.timeout) do
      {:ok, "PONG"} -> :ok
      {:ok, _other} -> {:error, {:connection_failed, :unexpected_response}}
      {:error, reason} -> {:error, {:connection_failed, reason}}
    end
  rescue
    # ZERO:RESCUE_OK - health-check boundary; case above already exhausts execute_redis's {:ok,_}/{:error,_} contract, kept defensive so health checks never crash
    exception -> {:error, {:connection_exception, Exception.message(exception)}}
  end

  defp check_command_execution(%__MODULE__{config: config} = adapter) do
    case execute_redis(adapter, ["INFO", "server"], config.timeout) do
      {:ok, _info} -> :ok
      {:error, reason} -> {:error, {:query_failed, reason}}
    end
  rescue
    # ZERO:RESCUE_OK - health-check boundary; case above already exhausts execute_redis's {:ok,_}/{:error,_} contract, kept defensive so health checks never crash
    exception -> {:error, {:query_exception, Exception.message(exception)}}
  end

  defp check_write_read_operations(adapter) do
    test_key = "health_check_#{:erlang.system_time(:millisecond)}"
    test_value = %{check: :health, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}

    try do
      case put(adapter, test_key, test_value, timeout: 5_000) do
        :ok ->
          case get(adapter, test_key, timeout: 5_000) do
            {:ok, _} ->
              delete(adapter, test_key, timeout: 5_000)
              :ok

            {:error, reason} ->
              {:error, {:read_failed, reason}}
          end

        {:error, reason} ->
          {:error, {:write_failed, reason}}
      end
    rescue
      # ZERO:RESCUE_OK - health-check boundary; put/get/delete already return typed {:ok,_}/{:error,_} tuples exhaustively handled above, kept defensive so health checks never crash
      exception -> {:error, {:operation_exception, Exception.message(exception)}}
    end
  end

  defp execute_redis(%__MODULE__{connection: conn}, command, timeout) when is_pid(conn) do
    # Use real Redix connection if available
    case Redix.command(conn, command, timeout: timeout) do
      {:ok, result} -> {:ok, result}
      {:error, reason} -> {:error, reason}
    end
  rescue
    error in [ArgumentError, NimbleOptions.ValidationError] -> {:error, error}
  end

  defp execute_redis(%__MODULE__{config: config}, command, timeout) do
    # Create temporary connection for operations without persistent connection
    connection_opts = build_connection_opts(config)

    try do
      case Redix.start_link(connection_opts) do
        {:ok, conn} ->
          result = Redix.command(conn, command, timeout: timeout)
          Redix.stop(conn)
          result

        {:error, reason} ->
          # ZERO TOLERANCE: Return proper error instead of simulation
          Logger.warning(
            "[PrismaticStorage.Adapters.Redis] Redis unavailable: #{inspect(reason)}"
          )

          {:error, {:redis_unavailable, reason}}
      end
    rescue
      error in [ArgumentError, NimbleOptions.ValidationError] ->
        # ZERO TOLERANCE: Return proper error instead of simulation
        Logger.warning("[PrismaticStorage.Adapters.Redis] Redis error: #{inspect(error)}")
        {:error, {:redis_error, error}}
    end
  end

  defp build_connection_opts(config) do
    opts = [
      host: Map.get(config, :host, "localhost"),
      port: Map.get(config, :port, 6379),
      database: Map.get(config, :database, 0)
    ]

    # Add password if configured
    case Map.get(config, :password) do
      nil -> opts
      password -> Keyword.put(opts, :password, password)
    end
  end

  # ALL SIMULATION FUNCTIONS ELIMINATED - ZERO TOLERANCE POLICY ENFORCED
  # Redis adapter now returns proper errors when Redis is unavailable
  # This ensures no fake data is returned and proper error handling is enforced

  defp generate_adapter_id, do: "redis_#{System.unique_integer([:positive])}"

  defp generate_subscription_id do
    "sub_#{:erlang.system_time(:microsecond)}_#{System.unique_integer([:positive])}"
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

  defp serialize_value(value, serializer) do
    case serializer.encode(value) do
      {:ok, json} -> json
      json when is_binary(json) -> json
      _error -> raise "Failed to serialize value"
    end
  end

  defp deserialize_value(serialized_value, serializer) do
    case serializer.decode(serialized_value) do
      {:ok, value} -> value
      {:error, _reason} -> serialized_value
      value -> value
    end
  end

  defp update_metrics(%__MODULE__{adapter_id: id}, metric_type) do
    current =
      Process.get({:metrics, id}, %{
        operations: 0,
        queries: 0,
        cache_hits: 0,
        cache_misses: 0,
        pubsub_messages: 0,
        errors: 0
      })

    updated =
      case metric_type do
        :operation -> Map.update(current, :operations, 0, &(&1 + 1))
        :query -> Map.update(current, :queries, 0, &(&1 + 1))
        :cache_hit -> Map.update(current, :cache_hits, 0, &(&1 + 1))
        :cache_miss -> Map.update(current, :cache_misses, 0, &(&1 + 1))
        :pubsub_message -> Map.update(current, :pubsub_messages, 0, &(&1 + 1))
        :error -> Map.update(current, :errors, 0, &(&1 + 1))
      end

    Process.put({:metrics, id}, updated)
  end

  # Removed unused clause: update_metrics/2 is always called with valid adapter struct
end
