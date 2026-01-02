defmodule PrismaticCore.Behaviour.Storage do
  @moduledoc """
  Shared storage behavior for all Prismatic Platform storage adapters.

  This behavior defines the common interface that all storage adapters must implement,
  providing consistency across different storage backends (ETS, PostgreSQL, Meilisearch,
  KuzuDB, Redis, S3, etc.).

  ## Required Callbacks

  ### Basic Operations
  - `get/2` - Retrieve a value by key
  - `put/3` - Store a key-value pair
  - `delete/2` - Remove a key
  - `exists?/2` - Check if a key exists

  ### Batch Operations
  - `get_batch/2` - Retrieve multiple values
  - `put_batch/2` - Store multiple key-value pairs
  - `delete_batch/2` - Remove multiple keys

  ### Health & Introspection
  - `health_check/1` - Check adapter health
  - `stats/1` - Get adapter statistics

  ## Optional Callbacks

  Adapters may implement additional callbacks for advanced functionality:
  - `query/2` - Execute queries (for queryable adapters)
  - `stream/2` - Stream data (for streamable adapters)
  - `transaction/2` - Execute transactions (for transactional adapters)

  ## Usage

      defmodule MyStorageAdapter do
        @behaviour PrismaticCore.Behaviour.Storage

        @impl true
        @spec get(term(), term()) :: term()
        def get(adapter, key) do
          # Implementation
        end

        @impl true
        @spec put(term(), term(), term()) :: term()
        def put(adapter, key, value) do
          # Implementation
        end

        # ... other required callbacks
      end

  ## Error Handling

  All callbacks should return standardized error tuples:
  - `{:ok, result}` - Successful operation
  - `{:error, reason}` - Failed operation with reason
  - `{:error, reason, details}` - Failed operation with additional details

  """

  @type adapter :: term()
  @type key :: term()
  @type value :: term()
  @type reason :: atom() | String.t()
  @type options :: keyword()

  # Basic Operations

  @doc """
  Retrieves a value from storage by key.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `key` - Key to retrieve

  ## Returns

    - `{:ok, value}` if key exists
    - `{:error, :not_found}` if key doesn't exist
    - `{:error, reason}` on failure

  ## Examples

      {:ok, user} = MyAdapter.get(adapter, "user:123")
      {:error, :not_found} = MyAdapter.get(adapter, "missing_key")

  """
  @callback get(adapter(), key()) :: {:ok, value()} | {:error, reason()}

  @doc """
  Stores a key-value pair in storage.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `key` - Key to store
    - `value` - Value to store

  ## Returns

    - `:ok` on success
    - `{:error, reason}` on failure

  ## Examples

      :ok = MyAdapter.put(adapter, "user:123", user_data)
      {:error, :invalid_key} = MyAdapter.put(adapter, nil, data)

  """
  @callback put(adapter(), key(), value()) :: :ok | {:error, reason()}

  @doc """
  Removes a key from storage.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `key` - Key to delete

  ## Returns

    - `:ok` on success (even if key didn't exist)
    - `{:error, reason}` on failure

  ## Examples

      :ok = MyAdapter.delete(adapter, "user:123")

  """
  @callback delete(adapter(), key()) :: :ok | {:error, reason()}

  @doc """
  Checks if a key exists in storage.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `key` - Key to check

  ## Returns

    - `{:ok, true}` if key exists
    - `{:ok, false}` if key doesn't exist
    - `{:error, reason}` on failure

  ## Examples

      {:ok, true} = MyAdapter.exists?(adapter, "user:123")
      {:ok, false} = MyAdapter.exists?(adapter, "missing_key")

  """
  @callback exists?(adapter(), key()) :: {:ok, boolean()} | {:error, reason()}

  # Batch Operations

  @doc """
  Retrieves multiple values from storage.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `keys` - List of keys to retrieve

  ## Returns

    - `{:ok, results}` where results is a map of key -> value
    - `{:error, reason}` on failure

  Missing keys should not be included in the results map.

  ## Examples

      {:ok, %{"user:123" => user1, "user:456" => user2}} =
        MyAdapter.get_batch(adapter, ["user:123", "user:456", "missing"])

  """
  @callback get_batch(adapter(), [key()]) :: {:ok, %{key() => value()}} | {:error, reason()}

  @doc """
  Stores multiple key-value pairs in storage.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `items` - List of {key, value} tuples or map of key -> value

  ## Returns

    - `:ok` on success
    - `{:error, reason}` on failure
    - `{:partial, succeeded, failed}` if some operations failed

  ## Examples

      :ok = MyAdapter.put_batch(adapter, [{"user:123", user1}, {"user:456", user2}])
      :ok = MyAdapter.put_batch(adapter, %{"key1" => "value1", "key2" => "value2"})

  """
  @callback put_batch(adapter(), [{key(), value()}] | %{key() => value()}) ::
    :ok | {:error, reason()} | {:partial, succeeded :: [key()], failed :: [{key(), reason()}]}

  @doc """
  Removes multiple keys from storage.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `keys` - List of keys to delete

  ## Returns

    - `:ok` on success
    - `{:error, reason}` on failure
    - `{:partial, succeeded, failed}` if some operations failed

  ## Examples

      :ok = MyAdapter.delete_batch(adapter, ["user:123", "user:456"])

  """
  @callback delete_batch(adapter(), [key()]) ::
    :ok | {:error, reason()} | {:partial, succeeded :: [key()], failed :: [{key(), reason()}]}

  # Health & Introspection

  @doc """
  Performs a health check on the storage adapter.

  ## Parameters

    - `adapter` - Adapter instance or configuration

  ## Returns

    - `:ok` if adapter is healthy
    - `{:ok, details}` if adapter is healthy with additional info
    - `{:error, reason}` if adapter is unhealthy

  ## Examples

      :ok = MyAdapter.health_check(adapter)
      {:ok, %{connections: 5, latency_ms: 12}} = MyAdapter.health_check(adapter)
      {:error, :connection_failed} = MyAdapter.health_check(adapter)

  """
  @callback health_check(adapter()) :: :ok | {:ok, map()} | {:error, reason()}

  @doc """
  Gets statistics and metrics for the storage adapter.

  ## Parameters

    - `adapter` - Adapter instance or configuration

  ## Returns

    - `{:ok, stats}` where stats is a map of metrics
    - `{:error, reason}` on failure

  Statistics should include common metrics like:
  - `total_keys` - Number of stored keys
  - `memory_usage` - Memory usage in bytes
  - `operations_count` - Total operations performed
  - `avg_latency_ms` - Average operation latency

  ## Examples

      {:ok, %{total_keys: 1000, memory_usage: 1024000}} = MyAdapter.stats(adapter)

  """
  @callback stats(adapter()) :: {:ok, map()} | {:error, reason()}

  # Optional Callbacks (with default implementations)

  @doc """
  Executes a query against the storage adapter.

  This is an optional callback for adapters that support querying.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `query` - Query specification (adapter-specific format)

  ## Returns

    - `{:ok, results}` where results is adapter-specific
    - `{:error, reason}` on failure
    - `{:error, :not_supported}` if querying is not supported

  """
  @callback query(adapter(), term()) :: {:ok, term()} | {:error, reason()}

  @doc """
  Streams data from the storage adapter.

  This is an optional callback for adapters that support streaming.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `options` - Streaming options (batch_size, filters, etc.)

  ## Returns

    - `{:ok, stream}` where stream is an Enumerable
    - `{:error, reason}` on failure
    - `{:error, :not_supported}` if streaming is not supported

  """
  @callback stream(adapter(), options()) :: {:ok, Enumerable.t()} | {:error, reason()}

  @doc """
  Executes a function within a transaction.

  This is an optional callback for adapters that support transactions.

  ## Parameters

    - `adapter` - Adapter instance or configuration
    - `fun` - Function to execute within transaction

  ## Returns

    - `{:ok, result}` where result is the function's return value
    - `{:error, reason}` on failure
    - `{:error, :not_supported}` if transactions are not supported

  """
  @callback transaction(adapter(), function()) :: {:ok, term()} | {:error, reason()}

  # Default implementations for optional callbacks

  @optional_callbacks [
    query: 2,
    stream: 2,
    transaction: 2
  ]

  @doc """
  Provides a default implementation that returns `:not_supported` for optional callbacks.

  Include this in your adapter module to get default implementations:

      defmodule MyAdapter do
        @behaviour PrismaticCore.Behaviour.Storage
        use PrismaticCore.Behaviour.Storage

        # Required callbacks...
      end

  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticCore.Behaviour.Storage

      # Default implementations for optional callbacks
      def query(_adapter, _query), do: {:error, :not_supported}
      def stream(_adapter, _options), do: {:error, :not_supported}
      def transaction(_adapter, _fun), do: {:error, :not_supported}

      # Allow overriding
      defoverridable query: 2, stream: 2, transaction: 2
    end
  end

  @doc """
  Utility function to normalize batch input to a consistent format.

  ## Parameters

    - `items` - Items in various formats

  ## Returns

    - List of {key, value} tuples

  """
  @spec normalize_batch_items([{key(), value()}] | %{key() => value()}) :: [{key(), value()}]
  @doc """
  Executes normalize batch items.

    iex> PrismaticCore.Behaviour.Storage.normalize_batch_items(arg_1)
    result

    iex> PrismaticCore.Behaviour.Storage.normalize_batch_items(arg_2)
    result

    iex> PrismaticCore.Behaviour.Storage.normalize_batch_items(arg_3)
    result
  """
  def normalize_batch_items(items) when is_map(items) do
    Map.to_list(items)
  end

  @spec normalize_batch_items(term()) :: term()
  def normalize_batch_items(items) when is_list(items) do
    items
  end

  @doc """
  Utility function to validate storage keys.

  ## Parameters

    - `key` - Key to validate

  ## Returns

    - `:ok` if key is valid
    - `{:error, reason}` if key is invalid

  """
  @spec validate_key(key()) :: :ok | {:error, reason()}
  @doc """
  Validates key.

    iex> PrismaticCore.Behaviour.Storage.validate_key(:value)
    {:ok, validated}

    iex> PrismaticCore.Behaviour.Storage.validate_key(:value)
    {:ok, validated}

    iex> PrismaticCore.Behaviour.Storage.validate_key(:value)
    {:ok, validated}
  """
  def validate_key(nil), do: {:error, :nil_key}
  def validate_key(""), do: {:error, :empty_key}
  @spec validate_key(term()) :: :ok | {:error, term()}
  def validate_key(key) when is_binary(key), do: :ok
  @spec validate_key(term()) :: :ok | {:error, term()}
  def validate_key(key) when is_atom(key), do: :ok
  @spec validate_key(term()) :: :ok | {:error, term()}
  def validate_key(key) when is_integer(key), do: :ok
  def validate_key(_), do: {:error, :invalid_key_type}

  @doc """
  Utility function to validate storage values.

  ## Parameters

    - `value` - Value to validate

  ## Returns

    - `:ok` if value is valid
    - `{:error, reason}` if value is invalid

  """
  @spec validate_value(value()) :: :ok | {:error, reason()}
  @doc """
  Validates value.

    iex> PrismaticCore.Behaviour.Storage.validate_value(:value)
    {:ok, validated}

    iex> PrismaticCore.Behaviour.Storage.validate_value(:value)
    {:ok, validated}

    iex> PrismaticCore.Behaviour.Storage.validate_value(:value)
    {:ok, validated}
  """
  def validate_value(nil), do: {:error, :nil_value}
  def validate_value(_), do: :ok

  @doc """
  Utility function to measure operation timing.

  ## Parameters

    - `fun` - Function to time
    - `operation` - Operation name for telemetry

  ## Returns

    - `{result, duration_microseconds}`

  """
  @spec time_operation(function(), String.t()) :: {term(), non_neg_integer()}
  @doc """
  Executes time operation.

    iex> PrismaticCore.Behaviour.Storage.time_operation(fn x -> x end, arg_1)
    result

    iex> PrismaticCore.Behaviour.Storage.time_operation(fn x -> x end, arg_2)
    result

    iex> PrismaticCore.Behaviour.Storage.time_operation(fn x -> x end, arg_3)
    result
  """
  def time_operation(fun, operation) when is_function(fun, 0) do
    start_time = System.monotonic_time(:microsecond)
    result = fun.()
    end_time = System.monotonic_time(:microsecond)
    duration = end_time - start_time

    # Emit telemetry
    PrismaticCore.Utils.Telemetry.emit(
      [:prismatic, :core, :storage, :operation],
      %{duration: duration},
      %{operation: operation}
    )

    {result, duration}
  end
end
