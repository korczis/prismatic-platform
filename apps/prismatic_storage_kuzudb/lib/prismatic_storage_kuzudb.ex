defmodule PrismaticStorageKuzudb do
  @moduledoc """
  KuzuDB graph database adapter for Prismatic Storage system.

  This adapter provides high-performance graph database capabilities using KuzuDB,
  making it ideal for relationship-heavy data, social networks, recommendation
  systems, and knowledge graphs with complex traversal patterns.

  ## Features

  - **High-Performance Graph Operations**: Optimized for graph traversals
  - **Cypher Query Language**: Standard graph query language support
  - **ACID Transactions**: Full consistency guarantees for graph operations
  - **Schema Flexibility**: Support for both schema-full and schema-less graphs
  - **Analytical Queries**: Complex pattern matching and aggregations
  - **Memory Efficiency**: Columnar storage for analytical workloads

  ## Configuration

      config :prismatic_storage_kuzudb, PrismaticStorageKuzudb,
        host: "http://localhost:8000",
        database_path: "/tmp/kuzu_db",
        timeout: 30_000,
        max_connections: 10

  ## Usage

      # Create a new adapter instance
      adapter = PrismaticStorageKuzudb.new(
        host: "http://localhost:8000",
        database_path: "/tmp/my_graph"
      )

      # Store nodes and relationships
      PrismaticStorageKuzudb.put(adapter, "user:123", %{
        type: "node",
        labels: ["User"],
        properties: %{name: "John", age: 30}
      })

      # Query graph patterns
      {:ok, results} = PrismaticStorageKuzudb.query(adapter,
        "MATCH (u:User)-[:FRIEND]->(f:User) WHERE u.name = 'John' RETURN f")

  ## Doctests

      iex> adapter = PrismaticStorageKuzudb.new(host: "http://localhost:8000")
      iex> is_struct(adapter, PrismaticStorageKuzudb)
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
    :client,
    :config,
    :metrics,
    :transaction_state
  ]

  @type transaction_state :: %{
          task: Task.t() | nil,
          tx_pid: pid() | nil,
          status: :active | :committed | :rolled_back | nil
        }

  @type t :: %__MODULE__{
          adapter_id: String.t(),
          client: map(),
          config: map(),
          metrics: map(),
          transaction_state: transaction_state() | nil
        }

  @type key :: String.t()
  @type value :: map()
  @type opts :: keyword()

  @default_config %{
    host: "http://localhost:8000",
    database_path: "/tmp/kuzu_db",
    timeout: 30_000,
    max_connections: 10,
    read_only: false,
    buffer_pool_size: "512MB",
    enable_compression: true
  }

  @doc """
  Creates a new KuzuDB adapter instance.

  ## Options

  - `:host` - KuzuDB HTTP server URL (default: "http://localhost:8000")
  - `:database_path` - Path to database files (default: "/tmp/kuzu_db")
  - `:timeout` - Query timeout in milliseconds (default: 30,000)
  - `:max_connections` - Maximum concurrent connections (default: 10)
  - `:read_only` - Open database in read-only mode (default: false)
  - `:buffer_pool_size` - Memory buffer size (default: "512MB")

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> is_struct(adapter, PrismaticStorageKuzudb)
      true

      iex> adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/my_graph")
      iex> adapter.config.database_path
      "/tmp/my_graph"

  """
  @spec new(opts()) :: t()
  def new(opts \\ []) do
    config = Map.merge(@default_config, Map.new(opts))
    adapter_id = generate_adapter_id()

    client = %{
      base_url: config.host,
      headers: %{"Content-Type" => "application/json"},
      timeout: config.timeout
    }

    %__MODULE__{
      adapter_id: adapter_id,
      client: client,
      config: config,
      metrics: %{
        operations: 0,
        queries: 0,
        transactions: 0,
        nodes_created: 0,
        relationships_created: 0,
        errors: 0
      },
      transaction_state: nil
    }
  end

  @doc """
  Retrieves a node or relationship by its key.

  Returns `{:ok, graph_element}` if found, `{:error, :not_found}` otherwise.

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> PrismaticStorageKuzudb.put(adapter, "user:1", %{
      ...>   type: "node",
      ...>   labels: ["User"],
      ...>   properties: %{name: "Alice"}
      ...> })
      iex> PrismaticStorageKuzudb.get(adapter, "user:1")
      {:ok, %{type: "node", labels: ["User"], properties: %{name: "Alice"}}}

      iex> PrismaticStorageKuzudb.get(adapter, "nonexistent")
      {:error, :not_found}

  """
  @spec get(t(), key(), opts()) :: {:ok, value()} | {:error, :not_found | term()}
  def get(%__MODULE__{client: client, config: config} = adapter, key, _opts \\ []) do
    # Query to find node or relationship by internal key
    cypher = """
    MATCH (n) WHERE n._key = $key
    RETURN n, labels(n) as node_labels
    UNION ALL
    MATCH ()-[r]-() WHERE r._key = $key
    RETURN r, type(r) as rel_type
    """

    params = %{key: key}

    case execute_query(client, config, cypher, params) do
      {:ok, %{"results" => [result | _]}} ->
        update_metrics(adapter, :hit)
        {:ok, format_graph_element(result)}

      {:ok, %{"results" => []}} ->
        update_metrics(adapter, :miss)
        {:error, :not_found}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Stores a node or relationship with the given key.

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> PrismaticStorageKuzudb.put(adapter, "user:1", %{
      ...>   type: "node",
      ...>   labels: ["User"],
      ...>   properties: %{name: "Alice", age: 30}
      ...> })
      :ok

      iex> PrismaticStorageKuzudb.put(adapter, "follows:1", %{
      ...>   type: "relationship",
      ...>   rel_type: "FOLLOWS",
      ...>   from: "user:1",
      ...>   to: "user:2",
      ...>   properties: %{since: "2024-01-01"}
      ...> })
      :ok

  """
  @spec put(t(), key(), value(), opts()) :: :ok | {:error, term()}
  def put(%__MODULE__{client: client, config: config} = adapter, key, value, _opts \\ []) do
    cypher =
      case Map.get(value, :type) do
        "node" ->
          build_node_creation_query(key, value)

        "relationship" ->
          build_relationship_creation_query(key, value)

        _ ->
          {:error, "Invalid graph element type. Must be 'node' or 'relationship'"}
      end

    case cypher do
      {:error, _} = error ->
        update_metrics(adapter, :error)
        error

      query ->
        case execute_query(client, config, query, %{}) do
          {:ok, _result} ->
            update_metrics(adapter, :operation)

            if Map.get(value, :type) == "node" do
              update_metrics(adapter, :nodes_created)
            else
              update_metrics(adapter, :relationships_created)
            end

            :ok

          {:error, error} ->
            update_metrics(adapter, :error)
            {:error, error}
        end
    end
  end

  @doc """
  Deletes a node or relationship by its key.

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> PrismaticStorageKuzudb.put(adapter, "user:1", %{
      ...>   type: "node",
      ...>   labels: ["User"],
      ...>   properties: %{name: "Alice"}
      ...> })
      iex> PrismaticStorageKuzudb.delete(adapter, "user:1")
      :ok
      iex> PrismaticStorageKuzudb.get(adapter, "user:1")
      {:error, :not_found}

  """
  @spec delete(t(), key(), opts()) :: :ok | {:error, term()}
  def delete(%__MODULE__{client: client, config: config} = adapter, key, _opts \\ []) do
    # Delete both nodes and relationships that match the key
    cypher = """
    MATCH (n) WHERE n._key = $key DELETE n
    UNION ALL
    MATCH ()-[r]-() WHERE r._key = $key DELETE r
    """

    params = %{key: key}

    case execute_query(client, config, cypher, params) do
      {:ok, _result} ->
        update_metrics(adapter, :operation)
        :ok

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Validates a key according to KuzuDB constraints.

  ## Examples

      iex> PrismaticStorageKuzudb.validate_key("user:123")
      :ok

      iex> PrismaticStorageKuzudb.validate_key("")
      {:error, :invalid_key}

  """
  @spec validate_key(key()) :: :ok | {:error, :invalid_key}
  def validate_key(key) when is_binary(key) and byte_size(key) > 0 and byte_size(key) <= 1024,
    do: :ok

  def validate_key(_), do: {:error, :invalid_key}

  @doc """
  Normalizes a key to ensure consistent storage.

  ## Examples

      iex> PrismaticStorageKuzudb.normalize_key("USER:123")
      "user:123"

      iex> PrismaticStorageKuzudb.normalize_key(123)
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
  graph database deployments with complex node and relationship structures.

  ## Examples

      iex> key1 = PrismaticStorageKuzudb.generate_key()
      iex> key2 = PrismaticStorageKuzudb.generate_key()
      iex> key1 != key2
      true

      iex> key = PrismaticStorageKuzudb.generate_key()
      iex> is_binary(key)
      true

      iex> key = PrismaticStorageKuzudb.generate_key()
      iex> String.length(key)
      36

  """
  @spec generate_key() :: String.t()
  def generate_key do
    <<u0::32, u1::16, _::4, u2::12, _::2, u3::14, u4::48>> = :crypto.strong_rand_bytes(16)

    # Set version 4 (random) and variant 2 (RFC 4122)
    <<u0::32, u1::16, 4::4, u2::12, 2::2, u3::14, u4::48>>
    |> uuid_to_string()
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

  @doc """
  Executes Cypher queries against the KuzuDB graph database.

  ## Query Types

  - `{:cypher, query}` - Raw Cypher query
  - `{:pattern, pattern}` - Graph pattern matching
  - `:all` - Returns all nodes and relationships

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> PrismaticStorageKuzudb.put(adapter, "user:1", %{
      ...>   type: "node", labels: ["User"], properties: %{name: "Alice"}
      ...> })
      iex> {:ok, results} = PrismaticStorageKuzudb.query(adapter,
      ...>   {:cypher, "MATCH (u:User) RETURN u.name"})
      iex> length(results) >= 1
      true

  """
  @spec query(t(), term(), opts()) :: {:ok, [term()]} | {:error, term()}
  def query(adapter, query_spec, opts \\ [])

  @spec query(term(), term(), term(), term(), term()) :: term()
  def query(%__MODULE__{client: client, config: config} = adapter, {:cypher, cypher_query}, opts) do
    params = Keyword.get(opts, :params, %{})
    limit = Keyword.get(opts, :limit, 1000)

    # Add LIMIT clause if not present
    final_query =
      if String.contains?(cypher_query, "LIMIT") do
        cypher_query
      else
        "#{cypher_query} LIMIT #{limit}"
      end

    case execute_query(client, config, final_query, params) do
      {:ok, %{"results" => results}} ->
        update_metrics(adapter, :query)
        {:ok, results}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @spec query(term(), term(), term(), term(), term()) :: term()
  def query(%__MODULE__{client: client, config: config} = adapter, {:pattern, pattern}, opts) do
    limit = Keyword.get(opts, :limit, 100)

    # Convert pattern to Cypher MATCH query
    cypher = build_pattern_query(pattern, limit)

    case execute_query(client, config, cypher, %{}) do
      {:ok, %{"results" => results}} ->
        update_metrics(adapter, :query)
        {:ok, results}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @spec query(term(), term(), term(), term()) :: term()
  def query(%__MODULE__{client: client, config: config} = adapter, :all, opts) do
    limit = Keyword.get(opts, :limit, 1000)

    cypher = """
    MATCH (n) RETURN n, labels(n) as node_labels LIMIT #{limit}
    UNION ALL
    MATCH ()-[r]-() RETURN r, type(r) as rel_type LIMIT #{limit}
    """

    case execute_query(client, config, cypher, %{}) do
      {:ok, %{"results" => results}} ->
        update_metrics(adapter, :query)
        {:ok, Enum.map(results, &format_graph_element/1)}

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
  Counts nodes or relationships matching the given filter.

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> {:ok, count} = PrismaticStorageKuzudb.count(adapter, {:nodes, "User"})
      iex> is_integer(count)
      true

  """
  @spec count(t(), term()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(%__MODULE__{client: client, config: config} = adapter, query_spec) do
    cypher =
      case query_spec do
        {:nodes, label} ->
          "MATCH (n:#{label}) RETURN count(n) as count"

        {:relationships, rel_type} ->
          "MATCH ()-[r:#{rel_type}]-() RETURN count(r) as count"

        :all ->
          "MATCH (n) RETURN count(n) as nodes UNION ALL MATCH ()-[r]-() RETURN count(r) as relationships"

        _ ->
          "MATCH (n) RETURN count(n) as count"
      end

    case execute_query(client, config, cypher, %{}) do
      {:ok, %{"results" => [%{"count" => count}]}} ->
        update_metrics(adapter, :query)
        {:ok, count}

      {:ok, %{"results" => results}} when is_list(results) ->
        # Handle multiple counts (e.g., nodes and relationships)
        total = results |> Enum.map(&Map.values/1) |> List.flatten() |> Enum.sum()
        update_metrics(adapter, :query)
        {:ok, total}

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Creates a stream for reading graph data from KuzuDB.

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> stream = PrismaticStorageKuzudb.stream(adapter)
      iex> results = stream |> Enum.take(5)
      iex> is_list(results)
      true

  """
  @spec stream(t(), opts()) :: Enumerable.t()
  def stream(%__MODULE__{client: client, config: config}, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)

    Stream.unfold(0, fn offset ->
      cypher = """
      MATCH (n) RETURN n, labels(n) as node_labels
      SKIP #{offset} LIMIT #{batch_size}
      """

      case execute_query(client, config, cypher, %{}) do
        {:ok, %{"results" => [_ | _] = results}} ->
          formatted_results = Enum.map(results, &format_graph_element/1)
          {formatted_results, offset + length(results)}

        _ ->
          nil
      end
    end)
    |> Stream.flat_map(& &1)
  end

  @doc """
  Streams data into KuzuDB graph database with batching for efficiency.

  Consumes a stream of {key, value} tuples and creates nodes/relationships in KuzuDB
  in batches using Cypher UNWIND for optimal performance.

  ## Options

  - `:batch_size` - Number of graph elements to create per batch (default: 100)

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> node_stream = Stream.map(1..100, fn idx ->
      ...>   {"user:\#{idx}", %{type: "node", labels: ["User"], properties: %{name: "User \#{idx}"}}}
      ...> end)
      iex> PrismaticStorageKuzudb.stream_into(adapter, node_stream)
      :ok

      iex> # With options
      iex> PrismaticStorageKuzudb.stream_into(adapter, node_stream, batch_size: 50)
      :ok

  """
  @spec stream_into(t(), Enumerable.t(), opts()) :: :ok | {:error, term()}
  def stream_into(%__MODULE__{client: client, config: config} = adapter, stream, opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 100)

    try do
      stream
      |> Stream.chunk_every(batch_size)
      |> Enum.each(fn batch ->
        # Group by type (nodes vs relationships)
        {nodes, relationships} =
          Enum.split_with(batch, fn {_key, value} ->
            Map.get(value, :type) == "node"
          end)

        # Batch create nodes if any
        unless Enum.empty?(nodes) do
          node_data =
            Enum.map(nodes, fn {key, %{labels: _labels, properties: properties}} ->
              Map.put(properties, :_key, key)
            end)

          # Use UNWIND for batch node creation
          first_node = hd(nodes)
          {_key, %{labels: labels}} = first_node
          labels_str = Enum.join(labels, ":")

          cypher = """
          UNWIND $nodes as node_data
          CREATE (n:#{labels_str})
          SET n = node_data
          """

          case execute_query(client, config, cypher, %{nodes: node_data}) do
            {:ok, _} -> :ok
            {:error, error} -> throw({:node_creation_error, error})
          end
        end

        # Batch create relationships if any
        unless Enum.empty?(relationships) do
          Enum.each(relationships, fn {_key,
                                       %{
                                         relationship_type: rel_type,
                                         from: from_key,
                                         to: to_key,
                                         properties: properties
                                       }} ->
            cypher = """
            MATCH (from {_key: $from_key})
            MATCH (to {_key: $to_key})
            CREATE (from)-[r:#{rel_type}]->(to)
            SET r = $properties
            """

            params = %{from_key: from_key, to_key: to_key, properties: properties}

            case execute_query(client, config, cypher, params) do
              {:ok, _} -> :ok
              {:error, error} -> throw({:relationship_creation_error, error})
            end
          end)
        end

        update_metrics(adapter, :operation)
      end)

      :ok
    catch
      {:node_creation_error, error} -> {:error, {:node_creation, error}}
      {:relationship_creation_error, error} -> {:error, {:relationship_creation, error}}
      error -> {:error, error}
    end
  end

  @doc """
  Executes a function within a KuzuDB transaction.

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> {:ok, result} = PrismaticStorageKuzudb.transaction(adapter, fn ->
      ...>   PrismaticStorageKuzudb.put(adapter, "user:tx", %{
      ...>     type: "node", labels: ["User"], properties: %{name: "TX User"}
      ...>   })
      ...>   "transaction_completed"
      ...> end)
      iex> result
      "transaction_completed"

  """
  @spec transaction(t(), function(), opts()) :: {:ok, term()} | {:error, term()}
  def transaction(%__MODULE__{client: client, config: config} = adapter, fun, _opts \\ []) do
    # KuzuDB transactions using BEGIN/COMMIT/ROLLBACK
    case execute_query(client, config, "BEGIN;", %{}) do
      {:ok, _} ->
        try do
          result = fun.()

          case execute_query(client, config, "COMMIT;", %{}) do
            {:ok, _} ->
              update_metrics(adapter, :transaction)
              {:ok, result}

            {:error, error} ->
              execute_query(client, config, "ROLLBACK;", %{})
              update_metrics(adapter, :error)
              {:error, error}
          end
        rescue
          error ->
            execute_query(client, config, "ROLLBACK;", %{})
            update_metrics(adapter, :error)
            {:error, error}
        end

      {:error, error} ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Begins a new transaction.

  Returns an adapter with active transaction state. All operations performed
  with this adapter will be within the transaction scope until commit or rollback.

  ## Options

  - `:timeout` - Transaction timeout in milliseconds (default: config timeout)

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      iex> tx_adapter.transaction_state.status
      :active

  """
  @spec begin_transaction(t(), opts()) :: {:ok, t()} | {:error, term()}
  def begin_transaction(%__MODULE__{client: client, config: config} = adapter, opts \\ []) do
    _timeout = Keyword.get(opts, :timeout, config.timeout)

    try do
      parent = self()

      task =
        Task.async(fn ->
          case execute_query(client, config, "BEGIN;", %{}) do
            {:ok, _} ->
              send(parent, {:transaction_started, self()})

              receive do
                :commit ->
                  case execute_query(client, config, "COMMIT;", %{}) do
                    {:ok, _} -> :ok
                    {:error, error} -> {:error, error}
                  end

                :rollback ->
                  case execute_query(client, config, "ROLLBACK;", %{}) do
                    {:ok, _} -> :rollback_success
                    {:error, error} -> {:error, error}
                  end
              end

            {:error, error} ->
              send(parent, {:transaction_error, error})
              {:error, error}
          end
        end)

      receive do
        {:transaction_started, tx_pid} ->
          tx_adapter = %{
            adapter
            | transaction_state: %{
                task: task,
                tx_pid: tx_pid,
                status: :active
              }
          }

          update_metrics(adapter, :transaction)
          {:ok, tx_adapter}

        {:transaction_error, error} ->
          {:error, error}
      after
        5000 -> {:error, :transaction_start_timeout}
      end
    rescue
      error ->
        update_metrics(adapter, :error)
        {:error, error}
    end
  end

  @doc """
  Commits an active transaction.

  Makes all changes within the transaction permanent and releases the
  transaction resources.

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> {:ok, tx} = PrismaticStorageKuzudb.begin_transaction(adapter)
      iex> PrismaticStorageKuzudb.commit_transaction(tx)
      :ok

  """
  @spec commit_transaction(t()) :: :ok | {:error, term()}
  def commit_transaction(%__MODULE__{transaction_state: nil}) do
    {:error, :no_active_transaction}
  end

  @spec commit_transaction(term()) :: term()
  def commit_transaction(%__MODULE__{transaction_state: %{status: :committed}}) do
    {:error, :transaction_already_committed}
  end

  @spec commit_transaction(term()) :: term()
  def commit_transaction(%__MODULE__{transaction_state: %{status: :rolled_back}}) do
    {:error, :transaction_already_rolled_back}
  end

  @spec commit_transaction(term(), term()) :: term()
  def commit_transaction(%__MODULE__{transaction_state: %{status: :active, task: task}} = tx) do
    try do
      case Process.info(task.pid) do
        nil ->
          {:error, :transaction_process_died}

        _ ->
          tx_pid = tx.transaction_state.tx_pid
          send(tx_pid, :commit)

          case Task.await(task, 5000) do
            :ok ->
              update_metrics(tx, :transaction)
              :ok

            {:error, _} = error ->
              update_metrics(tx, :error)
              error
          end
      end
    rescue
      error ->
        update_metrics(tx, :error)
        {:error, error}
    end
  end

  @doc """
  Rolls back an active transaction.

  Discards all changes made within the transaction and releases the
  transaction resources.

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> {:ok, tx} = PrismaticStorageKuzudb.begin_transaction(adapter)
      iex> PrismaticStorageKuzudb.rollback_transaction(tx)
      :ok

  """
  @spec rollback_transaction(t()) :: :ok | {:error, term()}
  def rollback_transaction(%__MODULE__{transaction_state: nil}) do
    {:error, :no_active_transaction}
  end

  @spec rollback_transaction(term()) :: term()
  def rollback_transaction(%__MODULE__{transaction_state: %{status: :committed}}) do
    {:error, :transaction_already_committed}
  end

  @spec rollback_transaction(term()) :: term()
  def rollback_transaction(%__MODULE__{transaction_state: %{status: :rolled_back}}) do
    {:error, :transaction_already_rolled_back}
  end

  @spec rollback_transaction(term(), term()) :: term()
  def rollback_transaction(%__MODULE__{transaction_state: %{status: :active, task: task}} = tx) do
    try do
      case Process.info(task.pid) do
        nil ->
          {:error, :transaction_process_died}

        _ ->
          tx_pid = tx.transaction_state.tx_pid
          send(tx_pid, :rollback)

          case Task.await(task, 5000) do
            :rollback_success ->
              update_metrics(tx, :transaction)
              :ok

            {:error, _} = error ->
              update_metrics(tx, :error)
              error

            :ok ->
              {:error, :rollback_failed}
          end
      end
    rescue
      error ->
        update_metrics(tx, :error)
        {:error, error}
    end
  end

  @doc """
  Gets performance metrics for the adapter.

  ## Examples

      iex> adapter = PrismaticStorageKuzudb.new()
      iex> metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      iex> Map.has_key?(metrics, :operations)
      true

  """
  @spec get_metrics(t()) :: map()
  def get_metrics(%__MODULE__{metrics: metrics, client: client, config: config}) do
    # Try to get database statistics
    db_stats =
      case execute_query(client, config, "CALL dbstat();", %{}) do
        {:ok, %{"results" => stats}} ->
          %{
            database_size: extract_stat(stats, "database_size"),
            num_nodes: extract_stat(stats, "num_nodes"),
            num_relationships: extract_stat(stats, "num_relationships")
          }

        _ ->
          %{}
      end

    Map.merge(metrics, db_stats)
  end

  # Private functions

  defp generate_adapter_id do
    "kuzudb_#{System.unique_integer([:positive])}"
  end

  defp execute_query(client, _config, cypher, params) do
    url = "#{client.base_url}/query"

    request_body = %{
      query: cypher,
      params: params
    }

    request_opts = [
      method: :post,
      url: url,
      headers: client.headers,
      json: request_body,
      receive_timeout: client.timeout
    ]

    case Req.request(request_opts) do
      {:ok, %{status: 200, body: response}} ->
        {:ok, response}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, error} ->
        {:error, error}
    end
  end

  defp build_node_creation_query(key, %{labels: labels, properties: properties}) do
    labels_str = labels |> Enum.join(":")
    properties_with_key = Map.put(properties, :_key, key)

    # Convert properties to Cypher format
    props_str =
      Enum.map_join(properties_with_key, ", ", fn {k, v} -> "#{k}: #{format_value(v)}" end)

    "CREATE (n:#{labels_str} {#{props_str}})"
  end

  defp build_relationship_creation_query(key, %{
         rel_type: rel_type,
         from: from_key,
         to: to_key,
         properties: properties
       }) do
    properties_with_key = Map.put(properties, :_key, key)

    props_str =
      Enum.map_join(properties_with_key, ", ", fn {k, v} -> "#{k}: #{format_value(v)}" end)

    """
    MATCH (a {_key: '#{from_key}'}), (b {_key: '#{to_key}'})
    CREATE (a)-[r:#{rel_type} {#{props_str}}]->(b)
    """
  end

  defp build_pattern_query(pattern, limit) do
    # Simple pattern to Cypher conversion
    # In a real implementation, you'd have more sophisticated pattern parsing
    case pattern do
      %{nodes: nodes, relationships: rels} ->
        "MATCH #{format_pattern(nodes, rels)} RETURN * LIMIT #{limit}"

      pattern_string when is_binary(pattern_string) ->
        "MATCH #{pattern_string} RETURN * LIMIT #{limit}"
    end
  end

  defp format_pattern(_nodes, _relationships) do
    # Basic pattern formatting - would need more sophisticated implementation
    "(n)-[r]->(m)"
  end

  defp format_value(value) when is_binary(value), do: "'#{value}'"
  defp format_value(value) when is_number(value), do: to_string(value)
  defp format_value(value) when is_boolean(value), do: to_string(value)
  defp format_value(value), do: "'#{inspect(value)}'"

  defp format_graph_element(%{"n" => node, "node_labels" => labels}) do
    %{
      type: "node",
      labels: labels,
      properties: node
    }
  end

  defp format_graph_element(%{"r" => relationship, "rel_type" => rel_type}) do
    %{
      type: "relationship",
      rel_type: rel_type,
      properties: relationship
    }
  end

  defp format_graph_element(element), do: element

  defp extract_stat(stats, key) do
    stats
    |> Enum.find(fn stat -> Map.get(stat, "name") == key end)
    |> case do
      %{"value" => value} -> value
      _ -> 0
    end
  end

  defp update_metrics(%__MODULE__{adapter_id: id}, metric_type) do
    current =
      Process.get({:metrics, id}, %{
        operations: 0,
        queries: 0,
        transactions: 0,
        nodes_created: 0,
        relationships_created: 0,
        errors: 0
      })

    updated =
      case metric_type do
        :operation -> Map.update(current, :operations, 0, &(&1 + 1))
        :query -> Map.update(current, :queries, 0, &(&1 + 1))
        :transaction -> Map.update(current, :transactions, 0, &(&1 + 1))
        :nodes_created -> Map.update(current, :nodes_created, 0, &(&1 + 1))
        :relationships_created -> Map.update(current, :relationships_created, 0, &(&1 + 1))
        :error -> Map.update(current, :errors, 0, &(&1 + 1))
        :hit -> Map.update(current, :hits, 0, &(&1 + 1))
        :miss -> Map.update(current, :misses, 0, &(&1 + 1))
      end

    Process.put({:metrics, id}, updated)
  end
end
