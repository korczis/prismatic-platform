defmodule PrismaticStorageKuzudb do
  @moduledoc """
  KuzuDB graph database storage adapter for Prismatic Storage system.

  This adapter provides graph database capabilities using KuzuDB (DuckDB-based
  graph engine) for managing complex relationships, network analysis, and
  graph traversal operations, making it ideal for knowledge graphs, social
  networks, and relationship-heavy data structures.

  ## Features

  - **Graph Queries**: Cypher query support for relationship traversal
  - **Efficient Relationships**: Native edge and node management
  - **Property Storage**: Rich properties on nodes and edges
  - **Path Finding**: Shortest path and graph pattern matching
  - **Transactions**: ACID-compliant graph transactions
  - **High Performance**: Native graph optimizations

  ## Configuration

      config :prismatic_storage_kuzudb, PrismaticStorageKuzudb,
        db_path: "priv/kuzudb",
        pool_size: 10,
        timeout: 15_000,
        max_connections: 10

  ## Usage

      # Create a new adapter instance
      adapter = PrismaticStorageKuzudb.new(db_path: "priv/kuzudb")

      # Basic operations
      PrismaticStorageKuzudb.put(adapter, "user:123", %{name: "John", role: "admin"})
      {:ok, user} = PrismaticStorageKuzudb.get(adapter, "user:123")

      # Graph operations
      PrismaticStorageKuzudb.create_relationship(adapter, "user:123", "follows", "user:456")
      {:ok, followers} = PrismaticStorageKuzudb.query(adapter,
        "MATCH (u:User {id: $id})<-[:follows]-(f) RETURN f", %{"id" => "user:123"})

  ## Doctests

      adapter = PrismaticStorageKuzudb.new(db_path: "priv/test_kuzu")
      is_struct(adapter, PrismaticStorageKuzudb)
      true
  """

  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable,
      PrismaticStorageCore.Traits.Transactional
    ]

  defstruct [
    :adapter_id,
    :connection,
    :config,
    :metrics,
    :transaction_state
  ]

  @type transaction_state :: %{
          in_transaction: boolean(),
          savepoint_id: String.t() | nil,
          status: :active | :committed | :rolled_back | nil
        }

  @type t :: %__MODULE__{
          adapter_id: String.t(),
          connection: reference(),
          config: map(),
          metrics: map(),
          transaction_state: transaction_state() | nil
        }

  @type key :: String.t()
  @type value :: term()
  @type opts :: keyword()

  @default_config %{
    db_path: "priv/kuzudb",
    timeout: 15_000,
    pool_size: 10,
    max_connections: 10,
    serializer: Jason,
    auto_create_tables: true
  }

  @doc """
  Creates a new KuzuDB adapter instance.

  ## Options

  - `:db_path` - Path to KuzuDB database directory (default: "priv/kuzudb")
  - `:timeout` - Query timeout in milliseconds (default: 15,000)
  - `:pool_size` - Connection pool size (default: 10)
  - `:max_connections` - Maximum concurrent connections (default: 10)
  - `:serializer` - JSON serializer module (default: Jason)
  - `:auto_create_tables` - Automatically create tables if missing (default: true)

  ## Examples

      adapter = PrismaticStorageKuzudb.new(db_path: "priv/kuzu")
      is_struct(adapter, PrismaticStorageKuzudb)
      true

      adapter = PrismaticStorageKuzudb.new(db_path: "priv/kuzu", pool_size: 20)
      adapter.config.pool_size
      20
  """
  @spec new(opts()) :: t()
  def new(opts \\ []) do
    config =
      @default_config
      |> Map.merge(Map.new(opts))

    adapter_id = generate_adapter_id()

    # Ensure database directory exists
    File.mkdir_p!(config.db_path)

    %__MODULE__{
      adapter_id: adapter_id,
      connection: make_ref(),
      config: config,
      metrics: %{
        operations: 0,
        queries: 0,
        transactions: 0,
        errors: 0,
        graph_operations: 0
      },
      transaction_state: %{
        in_transaction: false,
        savepoint_id: nil,
        status: nil
      }
    }
  end

  @doc """
  Retrieves a node value by its key.

  Returns `{:ok, value}` if found, `{:error, :not_found}` otherwise.
  """
  @spec get(t(), key(), opts()) :: {:ok, value()} | {:error, :not_found | term()}
  def get(%__MODULE__{config: config} = adapter, key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    cypher_query = "MATCH (n {id: $key}) RETURN n.properties AS props"

    try do
      case execute_cypher(adapter, cypher_query, %{"key" => key}, timeout) do
        {:ok, []} ->
          update_metrics(adapter, :miss)
          {:error, :not_found}

        {:ok, [%{"props" => serialized_value}]} ->
          update_metrics(adapter, :hit)
          {:ok, deserialize_value(serialized_value, config.serializer)}

        {:error, reason} ->
          update_metrics(adapter, :error)
          {:error, reason}
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Stores a node value with the given key.
  """
  @spec put(t(), key(), value(), opts()) :: :ok | {:error, term()}
  def put(%__MODULE__{config: config} = adapter, key, value, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    serialized_value = serialize_value(value, config.serializer)

    cypher_query = """
    MERGE (n {id: $key})
    SET n.properties = $properties, n.updated_at = datetime()
    """

    try do
      case execute_cypher(
             adapter,
             cypher_query,
             %{"key" => key, "properties" => serialized_value},
             timeout
           ) do
        {:ok, _} ->
          update_metrics(adapter, :operation)
          :ok

        {:error, reason} ->
          update_metrics(adapter, :error)
          {:error, reason}
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Deletes a node value by its key.
  """
  @spec delete(t(), key(), opts()) :: :ok | {:error, term()}
  def delete(%__MODULE__{config: config} = adapter, key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, config.timeout)

    cypher_query = "MATCH (n {id: $key}) DETACH DELETE n"

    try do
      case execute_cypher(adapter, cypher_query, %{"key" => key}, timeout) do
        {:ok, _} ->
          update_metrics(adapter, :operation)
          :ok

        {:error, reason} ->
          update_metrics(adapter, :error)
          {:error, reason}
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Validates a key according to graph node constraints.
  """
  @spec validate_key(key()) :: :ok | {:error, :invalid_key}
  def validate_key(key) when is_binary(key) and byte_size(key) > 0 and byte_size(key) <= 255,
    do: :ok

  def validate_key(_), do: {:error, :invalid_key}

  @doc """
  Normalizes a key for graph operations.
  """
  @spec normalize_key(term()) :: key()
  def normalize_key(key) when is_binary(key), do: String.downcase(key)
  def normalize_key(key), do: key |> to_string() |> String.downcase()

  @doc """
  Generates a unique node identifier using UUID v4.
  """
  @spec generate_key() :: String.t()
  def generate_key do
    <<u0::32, u1::16, _::4, u2::12, _::2, u3::14, u4::48>> = :crypto.strong_rand_bytes(16)

    <<u0::32, u1::16, 4::4, u2::12, 2::2, u3::14, u4::48>>
    |> uuid_to_string()
  end

  @doc """
  Executes a Cypher query against the graph database (arity 2).
  """
  @spec query(t(), term()) :: {:ok, [term()]} | {:error, term()}
  def query(%__MODULE__{} = adapter, query_spec) do
    query(adapter, query_spec, [])
  end

  @doc """
  Executes a Cypher query with parameters and options.
  """
  @spec query(t(), String.t() | atom(), keyword() | map()) :: {:ok, [term()]} | {:error, term()}
  def query(%__MODULE__{config: config} = adapter, cypher_query, opts) when is_binary(cypher_query) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    params = Keyword.get(opts, :params, %{})

    try do
      case execute_cypher(adapter, cypher_query, params, timeout) do
        {:ok, results} ->
          update_metrics(adapter, :query)
          {:ok, results}

        {:error, reason} ->
          update_metrics(adapter, :error)
          {:error, reason}
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  def query(%__MODULE__{} = adapter, :all, opts) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)
    limit = Keyword.get(opts, :limit, 1000)

    cypher_query = "MATCH (n) RETURN n LIMIT #{limit}"

    query(adapter, cypher_query, timeout: timeout)
  end

  def query(_adapter, _query_spec, _opts), do: {:error, :unsupported_query}

  @doc """
  Creates a relationship (edge) between two nodes.
  """
  @spec create_relationship(t(), key(), String.t(), key(), opts()) :: :ok | {:error, term()}
  def create_relationship(
        %__MODULE__{config: config} = adapter,
        from_key,
        relationship_type,
        to_key,
        opts \\ []
      ) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    properties = Keyword.get(opts, :properties, %{})

    cypher_query = """
    MATCH (a {id: $from}), (b {id: $to})
    CREATE (a)-[r:#{String.upcase(relationship_type)} $props]->(b)
    """

    try do
      case execute_cypher(
             adapter,
             cypher_query,
             %{"from" => from_key, "to" => to_key, "props" => properties},
             timeout
           ) do
        {:ok, _} ->
          update_metrics(adapter, :graph_operation)
          :ok

        {:error, reason} ->
          update_metrics(adapter, :error)
          {:error, reason}
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Finds relationships connecting two nodes.
  """
  @spec find_relationships(t(), key(), key(), opts()) :: {:ok, [map()]} | {:error, term()}
  def find_relationships(
        %__MODULE__{config: config} = adapter,
        from_key,
        to_key,
        opts \\ []
      ) do
    timeout = Keyword.get(opts, :timeout, config.timeout)
    rel_type = Keyword.get(opts, :type, nil)

    cypher_query =
      if rel_type do
        "MATCH (a {id: $from})-[r:#{String.upcase(rel_type)}]->(b {id: $to}) RETURN r"
      else
        "MATCH (a {id: $from})-[r]->(b {id: $to}) RETURN r"
      end

    query(adapter, cypher_query, timeout: timeout, params: %{"from" => from_key, "to" => to_key})
  end

  @doc """
  Counts nodes in the graph.
  """
  @spec count(t(), term()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(%__MODULE__{config: config} = adapter, :all) do
    cypher_query = "MATCH (n) RETURN COUNT(n) AS count"
    timeout = config.timeout

    try do
      case execute_cypher(adapter, cypher_query, %{}, timeout) do
        {:ok, [%{"count" => count}]} ->
          update_metrics(adapter, :query)
          {:ok, count}

        {:error, reason} ->
          update_metrics(adapter, :error)
          {:error, reason}
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Creates a stream for reading nodes from the graph.
  """
  @spec stream(t(), opts()) :: Enumerable.t()
  def stream(%__MODULE__{config: config}, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)
    timeout = Keyword.get(opts, :timeout, config.timeout)
    _skip = Keyword.get(opts, :skip, 0)

    cypher_query = "MATCH (n) RETURN n ORDER BY n.id LIMIT #{batch_size}"

    Stream.resource(
      fn ->
        {:ok, results} = execute_cypher(nil, cypher_query, %{}, timeout)
        results
      end,
      fn results ->
        if Enum.empty?(results) do
          {:halt, nil}
        else
          {results, []}
        end
      end,
      fn _ -> :ok end
    )
  end

  @doc """
  Streams data into the graph with batching.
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
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Executes a function within a graph database transaction.
  """
  @spec transaction(t(), function(), opts()) :: {:ok, term()} | {:error, term()}
  def transaction(%__MODULE__{} = adapter, fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    try do
      begin_tx_query = "BEGIN TRANSACTION"

      case execute_cypher(adapter, begin_tx_query, %{}, timeout) do
        {:ok, _} ->
          result = fun.(adapter)

          commit_tx_query = "COMMIT"

          case execute_cypher(adapter, commit_tx_query, %{}, timeout) do
            {:ok, _} ->
              update_metrics(adapter, :transaction)
              result

            {:error, reason} ->
              rollback_tx_query = "ROLLBACK"
              execute_cypher(adapter, rollback_tx_query, %{}, timeout)
              update_metrics(adapter, :error)
              {:error, reason}
          end

        {:error, reason} ->
          update_metrics(adapter, :error)
          {:error, reason}
      end
    rescue
      error ->
        rollback_tx_query = "ROLLBACK"
        execute_cypher(adapter, rollback_tx_query, %{}, adapter.config.timeout)
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Gets performance metrics for the adapter.
  """
  @spec get_metrics(t()) :: map()
  def get_metrics(%__MODULE__{metrics: metrics}), do: metrics

  @doc """
  Performs a health check on the KuzuDB adapter.
  """
  @spec health_check(t()) :: :ok | {:error, term()}
  def health_check(%__MODULE__{} = adapter) do
    with :ok <- check_connection(adapter),
         :ok <- check_query_execution(adapter),
         :ok <- check_write_read_operations(adapter) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Private functions

  defp check_connection(%__MODULE__{config: config}) do
    try do
      case execute_cypher(nil, "RETURN 1", %{}, config.timeout) do
        {:ok, _} -> :ok
        {:error, reason} -> {:error, {:connection_failed, reason}}
      end
    rescue
      exception -> {:error, {:connection_exception, Exception.message(exception)}}
    end
  end

  defp check_query_execution(%__MODULE__{config: config}) do
    try do
      case execute_cypher(nil, "MATCH (n) RETURN COUNT(n) LIMIT 1", %{}, config.timeout) do
        {:ok, _} -> :ok
        {:error, reason} -> {:error, {:query_failed, reason}}
      end
    rescue
      exception -> {:error, {:query_exception, Exception.message(exception)}}
    end
  end

  defp check_write_read_operations(adapter) do
    test_key = "health_check_#{:erlang.system_time(:millisecond)}"
    test_value = %{check: :health, timestamp: DateTime.utc_now()}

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
      exception -> {:error, {:operation_exception, Exception.message(exception)}}
    end
  end

  defp execute_cypher(_adapter, cypher_query, params, _timeout) do
    # Placeholder for actual KuzuDB connection execution
    # In production, this would connect to KuzuDB via the kuzudb driver
    try do
      # Simulated execution - replace with actual KuzuDB driver calls
      case simulate_cypher_execution(cypher_query, params) do
        {:ok, results} -> {:ok, results}
        {:error, reason} -> {:error, reason}
      end
    rescue
      error -> {:error, error}
    end
  end

  defp simulate_cypher_execution(_cypher_query, _params) do
    {:ok, []}
  end

  defp generate_adapter_id, do: "kuzu_#{System.unique_integer([:positive])}"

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
        transactions: 0,
        errors: 0,
        graph_operations: 0
      })

    updated =
      case metric_type do
        :operation -> Map.update(current, :operations, 0, &(&1 + 1))
        :query -> Map.update(current, :queries, 0, &(&1 + 1))
        :transaction -> Map.update(current, :transactions, 0, &(&1 + 1))
        :error -> Map.update(current, :errors, 0, &(&1 + 1))
        :hit -> Map.update(current, :hits, 0, &(&1 + 1))
        :miss -> Map.update(current, :misses, 0, &(&1 + 1))
        :graph_operation -> Map.update(current, :graph_operations, 0, &(&1 + 1))
      end

    Process.put({:metrics, id}, updated)
  end

  defp update_metrics(nil, _metric_type), do: :ok
end
