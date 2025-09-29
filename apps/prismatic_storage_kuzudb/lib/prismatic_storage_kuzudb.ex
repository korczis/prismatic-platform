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
    :metrics
  ]

  @type t :: %__MODULE__{
          adapter_id: String.t(),
          client: map(),
          config: map(),
          metrics: map()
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
      }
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
  def normalize_key(key) when is_binary(key), do: String.downcase(key)
  def normalize_key(key), do: key |> to_string() |> String.downcase()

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
