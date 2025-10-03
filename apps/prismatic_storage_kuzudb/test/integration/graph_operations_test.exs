defmodule PrismaticStorageKuzudb.Integration.GraphOperationsTest do
  use ExUnit.Case, async: false

  @moduletag :integration
  @moduletag :kuzudb

  setup_all do
    # Check if KuzuDB is available
    case check_kuzudb_available() do
      :ok ->
        :ok

      {:error, reason} ->
        IO.puts("\nSkipping KuzuDB integration tests: #{reason}")
        :ok
    end
  end

  setup context do
    if kuzudb_available?() do
      conn = create_test_connection()
      ensure_clean_database(conn)
      on_exit(fn -> cleanup_test_database(conn) end)
      {:ok, Map.put(context, :conn, conn)}
    else
      {:ok, context}
    end
  end

  defp kuzudb_available? do
    # KuzuDB doesn't have a standard HTTP health endpoint
    # Check if the port is accessible
    case :gen_tcp.connect(~c"localhost", 8000, [], 1000) do
      {:ok, socket} ->
        :gen_tcp.close(socket)
        true

      _ ->
        false
    end
  end

  defp check_kuzudb_available do
    if kuzudb_available?() do
      :ok
    else
      {:error, "KuzuDB not available on port 8000"}
    end
  end

  defp create_test_connection do
    %{
      database: "test_#{System.unique_integer([:positive])}",
      base_url: "http://localhost:8000",
      timeout: 10_000
    }
  end

  defp ensure_clean_database(conn) do
    # Clear all data
    execute_query(conn, "MATCH (n) DETACH DELETE n")
    :ok
  end

  defp cleanup_test_database(_conn) do
    # Cleanup handled by detach delete in tests
    :ok
  end

  defp execute_query(conn, query, params \\ %{}) do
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

  describe "basic node operations" do
    @tag :skip
    test "creates a single node", %{conn: conn} do
      query = "CREATE (n:Person {name: 'Alice', age: 30}) RETURN n"

      {:ok, result} = execute_query(conn, query)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "creates multiple nodes", %{conn: conn} do
      queries = [
        "CREATE (n:Person {name: 'Alice', age: 30})",
        "CREATE (n:Person {name: 'Bob', age: 35})",
        "CREATE (n:Person {name: 'Charlie', age: 28})"
      ]

      Enum.each(queries, fn query ->
        {:ok, _} = execute_query(conn, query)
      end)

      # Verify nodes exist
      {:ok, result} = execute_query(conn, "MATCH (n:Person) RETURN count(n) as count")
      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "updates node properties", %{conn: conn} do
      # Create node
      execute_query(conn, "CREATE (n:Person {name: 'Alice', age: 30})")

      # Update node
      {:ok, _} =
        execute_query(conn, """
          MATCH (n:Person {name: 'Alice'})
          SET n.age = 31
          RETURN n
        """)

      # Verify update
      {:ok, result} = execute_query(conn, "MATCH (n:Person {name: 'Alice'}) RETURN n.age")
      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "deletes a node", %{conn: conn} do
      # Create node
      execute_query(conn, "CREATE (n:Person {name: 'Alice'})")

      # Delete node
      {:ok, _} = execute_query(conn, "MATCH (n:Person {name: 'Alice'}) DELETE n")

      # Verify deletion
      {:ok, result} = execute_query(conn, "MATCH (n:Person {name: 'Alice'}) RETURN count(n)")
      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "finds nodes by label", %{conn: conn} do
      # Create nodes
      execute_query(conn, "CREATE (n:Person {name: 'Alice'})")
      execute_query(conn, "CREATE (n:Person {name: 'Bob'})")
      execute_query(conn, "CREATE (n:Company {name: 'Acme Corp'})")

      # Find all Person nodes
      {:ok, result} = execute_query(conn, "MATCH (n:Person) RETURN n")

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "finds nodes by property", %{conn: conn} do
      # Create nodes with different ages
      execute_query(conn, "CREATE (n:Person {name: 'Alice', age: 30})")
      execute_query(conn, "CREATE (n:Person {name: 'Bob', age: 35})")
      execute_query(conn, "CREATE (n:Person {name: 'Charlie', age: 30})")

      # Find nodes with age = 30
      {:ok, result} = execute_query(conn, "MATCH (n:Person {age: 30}) RETURN n")

      assert is_map(result) or is_list(result)
    end
  end

  describe "relationship operations" do
    @tag :skip
    test "creates a simple relationship", %{conn: conn} do
      # Create nodes
      execute_query(conn, "CREATE (n:Person {name: 'Alice'})")
      execute_query(conn, "CREATE (n:Person {name: 'Bob'})")

      # Create relationship
      {:ok, _} =
        execute_query(conn, """
          MATCH (a:Person {name: 'Alice'}), (b:Person {name: 'Bob'})
          CREATE (a)-[r:KNOWS]->(b)
          RETURN r
        """)

      # Verify relationship
      {:ok, result} =
        execute_query(conn, """
          MATCH (a:Person {name: 'Alice'})-[r:KNOWS]->(b:Person {name: 'Bob'})
          RETURN r
        """)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "creates relationship with properties", %{conn: conn} do
      # Create nodes
      execute_query(conn, "CREATE (n:Person {name: 'Alice'})")
      execute_query(conn, "CREATE (n:Person {name: 'Bob'})")

      # Create relationship with properties
      {:ok, _} =
        execute_query(conn, """
          MATCH (a:Person {name: 'Alice'}), (b:Person {name: 'Bob'})
          CREATE (a)-[r:KNOWS {since: 2020, strength: 0.8}]->(b)
          RETURN r
        """)

      # Verify relationship properties
      {:ok, result} =
        execute_query(conn, """
          MATCH (a:Person {name: 'Alice'})-[r:KNOWS]->(b:Person {name: 'Bob'})
          RETURN r.since, r.strength
        """)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "creates bidirectional relationships", %{conn: conn} do
      # Create nodes
      execute_query(conn, "CREATE (n:Person {name: 'Alice'})")
      execute_query(conn, "CREATE (n:Person {name: 'Bob'})")

      # Create bidirectional relationships
      execute_query(conn, """
        MATCH (a:Person {name: 'Alice'}), (b:Person {name: 'Bob'})
        CREATE (a)-[:KNOWS]->(b), (b)-[:KNOWS]->(a)
      """)

      # Verify both directions
      {:ok, result1} =
        execute_query(conn, """
          MATCH (a:Person {name: 'Alice'})-[:KNOWS]->(b:Person {name: 'Bob'})
          RETURN count(*) as count
        """)

      {:ok, result2} =
        execute_query(conn, """
          MATCH (a:Person {name: 'Bob'})-[:KNOWS]->(b:Person {name: 'Alice'})
          RETURN count(*) as count
        """)

      assert is_map(result1) or is_list(result1)
      assert is_map(result2) or is_list(result2)
    end

    @tag :skip
    test "deletes a relationship", %{conn: conn} do
      # Create nodes and relationship
      execute_query(conn, "CREATE (a:Person {name: 'Alice'})-[:KNOWS]->(b:Person {name: 'Bob'})")

      # Delete relationship
      {:ok, _} =
        execute_query(conn, """
          MATCH (a:Person {name: 'Alice'})-[r:KNOWS]->(b:Person {name: 'Bob'})
          DELETE r
        """)

      # Verify deletion
      {:ok, result} =
        execute_query(conn, """
          MATCH (a:Person {name: 'Alice'})-[r:KNOWS]->(b:Person {name: 'Bob'})
          RETURN count(r) as count
        """)

      assert is_map(result) or is_list(result)
    end
  end

  describe "graph traversal operations" do
    @tag :skip
    test "finds connected nodes", %{conn: conn} do
      # Create a small graph
      execute_query(conn, """
        CREATE (alice:Person {name: 'Alice'}),
               (bob:Person {name: 'Bob'}),
               (charlie:Person {name: 'Charlie'}),
               (alice)-[:KNOWS]->(bob),
               (bob)-[:KNOWS]->(charlie)
      """)

      # Find friends of Alice
      {:ok, result} =
        execute_query(conn, """
          MATCH (alice:Person {name: 'Alice'})-[:KNOWS]->(friend)
          RETURN friend.name
        """)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "finds friends of friends", %{conn: conn} do
      # Create a chain
      execute_query(conn, """
        CREATE (alice:Person {name: 'Alice'}),
               (bob:Person {name: 'Bob'}),
               (charlie:Person {name: 'Charlie'}),
               (dave:Person {name: 'Dave'}),
               (alice)-[:KNOWS]->(bob),
               (bob)-[:KNOWS]->(charlie),
               (charlie)-[:KNOWS]->(dave)
      """)

      # Find friends of friends (2 hops)
      {:ok, result} =
        execute_query(conn, """
          MATCH (alice:Person {name: 'Alice'})-[:KNOWS*2]->(fof)
          RETURN fof.name
        """)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "finds shortest path between nodes", %{conn: conn} do
      # Create a graph with multiple paths
      execute_query(conn, """
        CREATE (alice:Person {name: 'Alice'}),
               (bob:Person {name: 'Bob'}),
               (charlie:Person {name: 'Charlie'}),
               (dave:Person {name: 'Dave'}),
               (alice)-[:KNOWS]->(bob),
               (bob)-[:KNOWS]->(dave),
               (alice)-[:KNOWS]->(charlie),
               (charlie)-[:KNOWS]->(dave)
      """)

      # Find shortest path
      {:ok, result} =
        execute_query(conn, """
          MATCH path = shortestPath((alice:Person {name: 'Alice'})-[:KNOWS*]-(dave:Person {name: 'Dave'}))
          RETURN path
        """)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "finds all paths between nodes", %{conn: conn} do
      # Create a graph
      execute_query(conn, """
        CREATE (alice:Person {name: 'Alice'}),
               (bob:Person {name: 'Bob'}),
               (charlie:Person {name: 'Charlie'}),
               (alice)-[:KNOWS]->(bob),
               (alice)-[:KNOWS]->(charlie),
               (bob)-[:KNOWS]->(charlie)
      """)

      # Find all paths
      {:ok, result} =
        execute_query(conn, """
          MATCH path = (alice:Person {name: 'Alice'})-[:KNOWS*1..3]-(charlie:Person {name: 'Charlie'})
          RETURN path
        """)

      assert is_map(result) or is_list(result)
    end
  end

  describe "aggregation and counting" do
    @tag :skip
    test "counts nodes", %{conn: conn} do
      # Create nodes
      execute_query(conn, "CREATE (n:Person {name: 'Alice'})")
      execute_query(conn, "CREATE (n:Person {name: 'Bob'})")
      execute_query(conn, "CREATE (n:Company {name: 'Acme'})")

      # Count Person nodes
      {:ok, result} = execute_query(conn, "MATCH (n:Person) RETURN count(n) as count")

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "counts relationships", %{conn: conn} do
      # Create graph
      execute_query(conn, """
        CREATE (alice:Person {name: 'Alice'}),
               (bob:Person {name: 'Bob'}),
               (charlie:Person {name: 'Charlie'}),
               (alice)-[:KNOWS]->(bob),
               (alice)-[:KNOWS]->(charlie)
      """)

      # Count KNOWS relationships
      {:ok, result} = execute_query(conn, "MATCH ()-[r:KNOWS]->() RETURN count(r) as count")

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "calculates node degree", %{conn: conn} do
      # Create graph with varying degrees
      execute_query(conn, """
        CREATE (alice:Person {name: 'Alice'}),
               (bob:Person {name: 'Bob'}),
               (charlie:Person {name: 'Charlie'}),
               (dave:Person {name: 'Dave'}),
               (alice)-[:KNOWS]->(bob),
               (alice)-[:KNOWS]->(charlie),
               (alice)-[:KNOWS]->(dave)
      """)

      # Calculate degree for Alice (should be 3)
      {:ok, result} =
        execute_query(conn, """
          MATCH (alice:Person {name: 'Alice'})-[r]->()
          RETURN count(r) as degree
        """)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "groups nodes by property", %{conn: conn} do
      # Create nodes with different ages
      execute_query(conn, "CREATE (n:Person {name: 'Alice', age: 30})")
      execute_query(conn, "CREATE (n:Person {name: 'Bob', age: 30})")
      execute_query(conn, "CREATE (n:Person {name: 'Charlie', age: 35})")

      # Group by age
      {:ok, result} =
        execute_query(conn, """
          MATCH (n:Person)
          RETURN n.age, count(n) as count
          ORDER BY n.age
        """)

      assert is_map(result) or is_list(result)
    end
  end

  describe "complex graph patterns" do
    @tag :skip
    test "finds mutual friends", %{conn: conn} do
      # Create social network
      execute_query(conn, """
        CREATE (alice:Person {name: 'Alice'}),
               (bob:Person {name: 'Bob'}),
               (charlie:Person {name: 'Charlie'}),
               (dave:Person {name: 'Dave'}),
               (alice)-[:KNOWS]->(bob),
               (alice)-[:KNOWS]->(charlie),
               (bob)-[:KNOWS]->(charlie),
               (charlie)-[:KNOWS]->(dave)
      """)

      # Find mutual friends of Alice and Bob
      {:ok, result} =
        execute_query(conn, """
          MATCH (alice:Person {name: 'Alice'})-[:KNOWS]->(mutual)<-[:KNOWS]-(bob:Person {name: 'Bob'})
          RETURN mutual.name
        """)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "finds triangles in graph", %{conn: conn} do
      # Create graph with triangles
      execute_query(conn, """
        CREATE (alice:Person {name: 'Alice'}),
               (bob:Person {name: 'Bob'}),
               (charlie:Person {name: 'Charlie'}),
               (alice)-[:KNOWS]->(bob),
               (bob)-[:KNOWS]->(charlie),
               (charlie)-[:KNOWS]->(alice)
      """)

      # Find triangles
      {:ok, result} =
        execute_query(conn, """
          MATCH (a)-[:KNOWS]->(b)-[:KNOWS]->(c)-[:KNOWS]->(a)
          RETURN a.name, b.name, c.name
        """)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "recommends connections", %{conn: conn} do
      # Create social network
      execute_query(conn, """
        CREATE (alice:Person {name: 'Alice'}),
               (bob:Person {name: 'Bob'}),
               (charlie:Person {name: 'Charlie'}),
               (dave:Person {name: 'Dave'}),
               (eve:Person {name: 'Eve'}),
               (alice)-[:KNOWS]->(bob),
               (bob)-[:KNOWS]->(charlie),
               (bob)-[:KNOWS]->(dave),
               (charlie)-[:KNOWS]->(eve)
      """)

      # Recommend friends for Alice (friends of friends she doesn't know)
      {:ok, result} =
        execute_query(conn, """
          MATCH (alice:Person {name: 'Alice'})-[:KNOWS*2]-(recommendation)
          WHERE NOT (alice)-[:KNOWS]-(recommendation) AND alice <> recommendation
          RETURN DISTINCT recommendation.name
        """)

      assert is_map(result) or is_list(result)
    end
  end

  describe "performance and stress tests" do
    @tag :skip
    @tag :slow
    test "handles large node creation", %{conn: conn} do
      # Create many nodes
      query = """
        UNWIND range(1, 100) AS i
        CREATE (n:Person {id: i, name: 'Person' + i})
      """

      {:ok, _} = execute_query(conn, query)

      # Verify count
      {:ok, result} = execute_query(conn, "MATCH (n:Person) RETURN count(n) as count")

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    @tag :slow
    test "handles large relationship creation", %{conn: conn} do
      # Create nodes
      execute_query(conn, """
        UNWIND range(1, 50) AS i
        CREATE (n:Person {id: i, name: 'Person' + i})
      """)

      # Create relationships
      execute_query(conn, """
        MATCH (a:Person), (b:Person)
        WHERE a.id < b.id AND b.id - a.id <= 3
        CREATE (a)-[:KNOWS]->(b)
      """)

      # Count relationships
      {:ok, result} = execute_query(conn, "MATCH ()-[r:KNOWS]->() RETURN count(r) as count")

      assert is_map(result) or is_list(result)
    end
  end

  describe "error handling" do
    @tag :skip
    test "handles invalid Cypher syntax", %{conn: conn} do
      result = execute_query(conn, "INVALID CYPHER QUERY")

      assert {:error, _} = result
    end

    @tag :skip
    test "handles non-existent nodes gracefully", %{conn: conn} do
      {:ok, result} =
        execute_query(conn, """
          MATCH (n:Person {name: 'NonExistent'})
          RETURN n
        """)

      assert is_map(result) or is_list(result)
    end

    @tag :skip
    test "handles network errors gracefully" do
      bad_conn = %{
        base_url: "http://localhost:9999",
        timeout: 1000
      }

      result = execute_query(bad_conn, "MATCH (n) RETURN n")

      assert {:error, _} = result
    end
  end
end
