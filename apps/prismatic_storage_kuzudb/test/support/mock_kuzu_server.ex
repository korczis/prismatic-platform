defmodule PrismaticStorageKuzudb.Test.MockKuzuServer do
  @moduledoc """
  Mock KuzuDB HTTP server for testing purposes.

  Provides in-memory graph storage and Cypher-like query execution
  without requiring an actual KuzuDB instance.
  """

  use GenServer
  require Logger

  defstruct [:storage, :query_log, :port]

  @doc """
  Starts the mock server on a given port.
  """
  def start_link(opts \\ []) do
    port = Keyword.get(opts, :port, 8000)
    GenServer.start_link(__MODULE__, port, name: __MODULE__)
  end

  @doc """
  Stops the mock server.
  """
  def stop do
    GenServer.stop(__MODULE__)
  end

  @doc """
  Clears all data from the mock server.
  """
  def clear do
    GenServer.call(__MODULE__, :clear)
  end

  @doc """
  Gets the query log.
  """
  def query_log do
    GenServer.call(__MODULE__, :query_log)
  end

  ## Server Callbacks

  @impl true
  def init(port) do
    {:ok, %__MODULE__{storage: %{}, query_log: [], port: port}}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    {:reply, :ok, %{state | storage: %{}, query_log: []}}
  end

  @impl true
  def handle_call(:query_log, _from, state) do
    {:reply, state.query_log, state}
  end

  @impl true
  def handle_call({:query, cypher, params}, _from, state) do
    # Log the query
    new_log = [{cypher, params, System.monotonic_time()} | state.query_log]

    # Execute query
    {result, new_storage} = execute_query(cypher, params, state.storage)

    {:reply, result, %{state | storage: new_storage, query_log: new_log}}
  end

  ## Private Functions

  defp execute_query(cypher, _params, storage) when is_binary(cypher) do
    cond do
      String.contains?(cypher, "CREATE (n") ->
        # Node creation
        {node_id, new_storage} = create_node(cypher, storage)
        {{:ok, %{"results" => [%{"n" => %{id: node_id}}]}}, new_storage}

      String.contains?(cypher, "MATCH") and String.contains?(cypher, "RETURN") ->
        # Query execution
        results = match_nodes(cypher, storage)
        {{:ok, %{"results" => results}}, storage}

      String.contains?(cypher, "DELETE") ->
        # Delete operation
        new_storage = delete_nodes(cypher, storage)
        {{:ok, %{"results" => []}}, new_storage}

      String.contains?(cypher, "BEGIN") ->
        # Transaction begin
        {{:ok, %{"status" => "transaction_started"}}, storage}

      String.contains?(cypher, "COMMIT") ->
        # Transaction commit
        {{:ok, %{"status" => "transaction_committed"}}, storage}

      String.contains?(cypher, "ROLLBACK") ->
        # Transaction rollback
        {{:ok, %{"status" => "transaction_rolled_back"}}, storage}

      true ->
        # Unknown query
        {{:error, "Unsupported query"}, storage}
    end
  end

  defp create_node(cypher, storage) do
    # Extract node properties from Cypher (simplified)
    node_id = "node_#{map_size(storage)}"
    node_data = %{id: node_id, created_from: cypher}

    {node_id, Map.put(storage, node_id, node_data)}
  end

  defp match_nodes(cypher, storage) do
    # Simple pattern matching (simplified)
    cond do
      String.contains?(cypher, "WHERE n._key") ->
        # Match by key
        key = extract_key(cypher)

        case Map.get(storage, key) do
          nil -> []
          node -> [%{"n" => node, "node_labels" => ["User"]}]
        end

      String.contains?(cypher, "count(n)") ->
        # Count query
        [%{"count" => map_size(storage)}]

      true ->
        # Return all nodes
        Enum.map(storage, fn {_key, node} ->
          %{"n" => node, "node_labels" => ["User"]}
        end)
    end
  end

  defp delete_nodes(cypher, storage) do
    # Extract key to delete
    key = extract_key(cypher)

    Map.delete(storage, key)
  end

  defp extract_key(cypher) do
    # Simplified key extraction
    case Regex.run(~r/\{id: '([^']+)'\}/, cypher) do
      [_, key] -> key
      _ -> nil
    end
  end
end
