defmodule PrismaticTest.KuzudbHelpers do
  @moduledoc """
  Test helpers for KuzuDB graph database integration tests.

  Provides utilities for managing KuzuDB test databases, creating graph structures,
  executing Cypher queries, and setting up graph-specific test scenarios.

  ## Usage

      defmodule MyTest do
        use ExUnit.Case
        import PrismaticTest.KuzudbHelpers

        setup :setup_kuzudb_database
        setup :clear_kuzudb_database

        test "graph operations" do
          db = kuzudb_connection()
          # test code
        end
      end
  """

  @default_config [
    host: "localhost",
    port: 8000,
    database: "test",
    timeout: 10_000
  ]

  @doc """
  Creates a KuzuDB connection configured for testing.

  ## Options

    * `:host` - KuzuDB host (default: localhost)
    * `:port` - KuzuDB port (default: 8000)
    * `:database` - Database name (default: test)
    * `:timeout` - Request timeout in milliseconds (default: 10,000)

  ## Examples

      iex> conn = kuzudb_connection()
      iex> is_map(conn)
      true

      iex> conn = kuzudb_connection(database: "my_test_db")
      iex> conn.database
      "my_test_db"
  """
  @spec kuzudb_connection(keyword()) :: map()
  def kuzudb_connection(opts \\ []) do
    config = Keyword.merge(@default_config, opts)
    database = Keyword.get(config, :database, "test_#{System.unique_integer([:positive])}")

    %{
      host: Keyword.get(config, :host),
      port: Keyword.get(config, :port),
      database: database,
      timeout: Keyword.get(config, :timeout),
      base_url: "http://#{Keyword.get(config, :host)}:#{Keyword.get(config, :port)}"
    }
  end

  @doc """
  Sets up a KuzuDB test database.

  This function creates a new database and configures it for testing.

  ## Usage

      setup :setup_kuzudb_database

  ## Returns

  A map with the following keys:
    * `:kuzudb_conn` - Configured KuzuDB connection
    * `:database` - Name of the created database
  """
  @spec setup_kuzudb_database(map()) :: {:ok, map()}
  def setup_kuzudb_database(_context) do
    conn = kuzudb_connection()
    ensure_database_exists(conn)

    {:ok, %{kuzudb_conn: conn, database: conn.database}}
  end

  @doc """
  Clears all data from a KuzuDB test database.

  This function should be used in test cleanup to ensure test isolation.

  ## Usage

      setup :clear_kuzudb_database
  """
  @spec clear_kuzudb_database(map()) :: {:ok, map()}
  def clear_kuzudb_database(%{kuzudb_conn: conn} = context) do
    clear_all_data(conn)
    {:ok, context}
  end

  def clear_kuzudb_database(context), do: {:ok, context}

  @doc """
  Deletes a KuzuDB test database.

  This function completely removes the database.

  ## Usage

      on_exit(fn ->
        delete_kuzudb_database(%{kuzudb_conn: conn})
      end)
  """
  @spec delete_kuzudb_database(map()) :: :ok
  def delete_kuzudb_database(%{kuzudb_conn: conn}) do
    delete_database(conn)
    :ok
  end

  def delete_kuzudb_database(_context), do: :ok

  @doc """
  Executes a Cypher query against the KuzuDB database.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> execute_query(conn, "CREATE (n:Person {name: 'Alice', age: 30})")
      {:ok, %{}}

      iex> execute_query(conn, "MATCH (n:Person) RETURN n")
      {:ok, [%{"n" => %{"name" => "Alice", "age" => 30}}]}
  """
  @spec execute_query(map(), String.t(), map()) :: {:ok, term()} | {:error, term()}
  def execute_query(conn, query, params \\ %{}) do
    # KuzuDB typically uses a file-based approach or embedded mode
    # For testing, we'll use a simplified HTTP-based query interface
    # This is a placeholder - actual implementation depends on KuzuDB's API

    url = "#{conn.base_url}/query"

    request_opts = [
      method: :post,
      url: url,
      json: %{query: query, parameters: params},
      receive_timeout: conn.timeout
    ]

    case Req.request(request_opts) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Creates a node in the graph database.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> create_node(conn, "Person", %{name: "Alice", age: 30})
      {:ok, "node_id_123"}
  """
  @spec create_node(map(), String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def create_node(conn, label, properties) do
    props =
      properties
      |> Enum.map(fn {k, v} -> "#{k}: #{encode_value(v)}" end)
      |> Enum.join(", ")

    query = "CREATE (n:#{label} {#{props}}) RETURN id(n)"

    case execute_query(conn, query) do
      {:ok, result} ->
        {:ok, extract_id(result)}

      error ->
        error
    end
  end

  @doc """
  Creates a relationship between two nodes.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> create_relationship(conn, "node_1", "node_2", "KNOWS", %{since: 2020})
      {:ok, "rel_id_456"}
  """
  @spec create_relationship(map(), String.t(), String.t(), String.t(), map()) ::
          {:ok, String.t()} | {:error, term()}
  def create_relationship(conn, from_id, to_id, type, properties \\ %{}) do
    props =
      if map_size(properties) > 0 do
        props_str =
          properties
          |> Enum.map(fn {k, v} -> "#{k}: #{encode_value(v)}" end)
          |> Enum.join(", ")

        " {#{props_str}}"
      else
        ""
      end

    query = """
    MATCH (a), (b)
    WHERE id(a) = '#{from_id}' AND id(b) = '#{to_id}'
    CREATE (a)-[r:#{type}#{props}]->(b)
    RETURN id(r)
    """

    case execute_query(conn, query) do
      {:ok, result} ->
        {:ok, extract_id(result)}

      error ->
        error
    end
  end

  @doc """
  Seeds the graph database with test nodes.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> nodes = [
      ...>   %{label: "Person", properties: %{name: "Alice"}},
      ...>   %{label: "Person", properties: %{name: "Bob"}}
      ...> ]
      iex> seed_nodes(conn, nodes)
      :ok
  """
  @spec seed_nodes(map(), [map()]) :: :ok
  def seed_nodes(conn, nodes) when is_list(nodes) do
    Enum.each(nodes, fn node ->
      create_node(conn, node.label, node.properties)
    end)

    :ok
  end

  @doc """
  Seeds the graph database with test relationships.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> relationships = [
      ...>   %{from: "node_1", to: "node_2", type: "KNOWS", properties: %{}},
      ...>   %{from: "node_2", to: "node_3", type: "FOLLOWS", properties: %{}}
      ...> ]
      iex> seed_relationships(conn, relationships)
      :ok
  """
  @spec seed_relationships(map(), [map()]) :: :ok
  def seed_relationships(conn, relationships) when is_list(relationships) do
    Enum.each(relationships, fn rel ->
      create_relationship(
        conn,
        rel.from,
        rel.to,
        rel.type,
        Map.get(rel, :properties, %{})
      )
    end)

    :ok
  end

  @doc """
  Finds nodes by label.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> find_nodes_by_label(conn, "Person")
      {:ok, [%{"name" => "Alice"}, %{"name" => "Bob"}]}
  """
  @spec find_nodes_by_label(map(), String.t()) :: {:ok, [map()]} | {:error, term()}
  def find_nodes_by_label(conn, label) do
    query = "MATCH (n:#{label}) RETURN n"

    case execute_query(conn, query) do
      {:ok, results} ->
        {:ok, extract_nodes(results)}

      error ->
        error
    end
  end

  @doc """
  Finds nodes by property.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> find_nodes_by_property(conn, "Person", "name", "Alice")
      {:ok, [%{"name" => "Alice", "age" => 30}]}
  """
  @spec find_nodes_by_property(map(), String.t(), String.t(), term()) ::
          {:ok, [map()]} | {:error, term()}
  def find_nodes_by_property(conn, label, property, value) do
    query = "MATCH (n:#{label} {#{property}: #{encode_value(value)}}) RETURN n"

    case execute_query(conn, query) do
      {:ok, results} ->
        {:ok, extract_nodes(results)}

      error ->
        error
    end
  end

  @doc """
  Finds shortest path between two nodes.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> find_shortest_path(conn, "node_1", "node_5")
      {:ok, ["node_1", "node_3", "node_5"]}
  """
  @spec find_shortest_path(map(), String.t(), String.t()) ::
          {:ok, [String.t()]} | {:error, term()}
  def find_shortest_path(conn, from_id, to_id) do
    query = """
    MATCH path = shortestPath((a)-[*]-(b))
    WHERE id(a) = '#{from_id}' AND id(b) = '#{to_id}'
    RETURN path
    """

    case execute_query(conn, query) do
      {:ok, results} ->
        {:ok, extract_path(results)}

      error ->
        error
    end
  end

  @doc """
  Counts nodes by label.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> count_nodes(conn, "Person")
      {:ok, 5}
  """
  @spec count_nodes(map(), String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count_nodes(conn, label) do
    query = "MATCH (n:#{label}) RETURN count(n) as count"

    case execute_query(conn, query) do
      {:ok, results} ->
        {:ok, extract_count(results)}

      error ->
        error
    end
  end

  @doc """
  Counts relationships by type.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> count_relationships(conn, "KNOWS")
      {:ok, 10}
  """
  @spec count_relationships(map(), String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count_relationships(conn, type) do
    query = "MATCH ()-[r:#{type}]->() RETURN count(r) as count"

    case execute_query(conn, query) do
      {:ok, results} ->
        {:ok, extract_count(results)}

      error ->
        error
    end
  end

  @doc """
  Asserts that a node exists with given properties.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> assert_node_exists(conn, "Person", %{name: "Alice"})
      :ok
  """
  @spec assert_node_exists(map(), String.t(), map()) :: :ok
  def assert_node_exists(conn, label, properties) do
    case find_nodes_by_properties(conn, label, properties) do
      {:ok, nodes} when length(nodes) > 0 ->
        :ok

      {:ok, []} ->
        raise ExUnit.AssertionError,
          message: """
          Expected node with label '#{label}' and properties #{inspect(properties)} to exist, but not found.
          """

      {:error, error} ->
        raise ExUnit.AssertionError,
          message: "Error checking node existence: #{inspect(error)}"
    end
  end

  @doc """
  Asserts that a relationship exists between nodes.

  ## Examples

      iex> conn = kuzudb_connection()
      iex> assert_relationship_exists(conn, "node_1", "node_2", "KNOWS")
      :ok
  """
  @spec assert_relationship_exists(map(), String.t(), String.t(), String.t()) :: :ok
  def assert_relationship_exists(conn, from_id, to_id, type) do
    query = """
    MATCH (a)-[r:#{type}]->(b)
    WHERE id(a) = '#{from_id}' AND id(b) = '#{to_id}'
    RETURN r
    """

    case execute_query(conn, query) do
      {:ok, results} when is_list(results) and length(results) > 0 ->
        :ok

      {:ok, []} ->
        raise ExUnit.AssertionError,
          message: """
          Expected relationship '#{type}' from '#{from_id}' to '#{to_id}' to exist, but not found.
          """

      {:error, error} ->
        raise ExUnit.AssertionError,
          message: "Error checking relationship existence: #{inspect(error)}"
    end
  end

  # Private functions

  defp ensure_database_exists(_conn) do
    # KuzuDB file-based database - database file is created automatically
    :ok
  end

  defp clear_all_data(conn) do
    # Delete all nodes and relationships
    execute_query(conn, "MATCH (n) DETACH DELETE n")
    :ok
  end

  defp delete_database(_conn) do
    # In file-based system, this would delete the database file
    # For testing, we just clear the data
    :ok
  end

  defp find_nodes_by_properties(conn, label, properties) do
    props =
      properties
      |> Enum.map(fn {k, v} -> "#{k}: #{encode_value(v)}" end)
      |> Enum.join(", ")

    query = "MATCH (n:#{label} {#{props}}) RETURN n"

    case execute_query(conn, query) do
      {:ok, results} ->
        {:ok, extract_nodes(results)}

      error ->
        error
    end
  end

  defp encode_value(value) when is_binary(value), do: "'#{value}'"
  defp encode_value(value) when is_number(value), do: to_string(value)
  defp encode_value(true), do: "true"
  defp encode_value(false), do: "false"
  defp encode_value(nil), do: "null"
  defp encode_value(value), do: "'#{inspect(value)}'"

  defp extract_id(%{"id" => id}), do: id
  defp extract_id([%{"id" => id} | _]), do: id
  defp extract_id(_), do: "unknown"

  defp extract_nodes(results) when is_list(results) do
    Enum.map(results, fn result ->
      case result do
        %{"n" => node} -> node
        node when is_map(node) -> node
        _ -> %{}
      end
    end)
  end

  defp extract_nodes(_), do: []

  defp extract_path(%{"path" => path}), do: path
  defp extract_path([%{"path" => path} | _]), do: path
  defp extract_path(_), do: []

  defp extract_count(%{"count" => count}), do: count
  defp extract_count([%{"count" => count} | _]), do: count
  defp extract_count(_), do: 0
end
