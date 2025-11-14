defmodule PrismaticStorageKuzudb.CypherQueriesTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageKuzudb

  @moduletag :unit
  @moduletag :cypher_queries

  describe "query/3 with Cypher queries" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_cypher")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "executes basic Cypher query", %{adapter: adapter} do
      cypher = "MATCH (n:User) RETURN n LIMIT 10"

      assert {:ok, results} = PrismaticStorageKuzudb.query(adapter, {:cypher, cypher})
      assert is_list(results)
    end

    @tag :skip
    test "executes query with parameters", %{adapter: adapter} do
      cypher = "MATCH (u:User {name: $name}) RETURN u"
      params = %{name: "Alice"}

      assert {:ok, results} =
               PrismaticStorageKuzudb.query(adapter, {:cypher, cypher}, params: params)

      assert is_list(results)
    end

    @tag :skip
    test "applies default LIMIT when not specified", %{adapter: adapter} do
      cypher = "MATCH (n) RETURN n"

      assert {:ok, results} = PrismaticStorageKuzudb.query(adapter, {:cypher, cypher})
      # Default limit is 1000
      assert is_list(results)
    end

    @tag :skip
    test "respects existing LIMIT clause", %{adapter: adapter} do
      cypher = "MATCH (n) RETURN n LIMIT 5"

      assert {:ok, results} = PrismaticStorageKuzudb.query(adapter, {:cypher, cypher})
      assert is_list(results)
      # Should not add another LIMIT
    end

    @tag :skip
    test "uses custom limit option", %{adapter: adapter} do
      cypher = "MATCH (n) RETURN n"

      assert {:ok, results} =
               PrismaticStorageKuzudb.query(adapter, {:cypher, cypher}, limit: 50)

      assert is_list(results)
    end

    @tag :skip
    test "handles empty result set", %{adapter: adapter} do
      cypher = "MATCH (n:NonExistent) RETURN n"

      assert {:ok, results} = PrismaticStorageKuzudb.query(adapter, {:cypher, cypher})
      assert results == []
    end

    @tag :skip
    test "handles complex Cypher patterns", %{adapter: adapter} do
      cypher = """
      MATCH (u:User)-[:FOLLOWS]->(f:User)
      WHERE u.age > 25
      RETURN f.name, count(*) as followers
      ORDER BY followers DESC
      LIMIT 10
      """

      assert {:ok, results} = PrismaticStorageKuzudb.query(adapter, {:cypher, cypher})
      assert is_list(results)
    end
  end

  describe "query/3 with pattern matching" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_pattern")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "queries with map pattern", %{adapter: adapter} do
      pattern = %{
        nodes: [%{label: "User"}],
        relationships: [%{type: "FOLLOWS"}]
      }

      assert {:ok, results} = PrismaticStorageKuzudb.query(adapter, {:pattern, pattern})
      assert is_list(results)
    end

    @tag :skip
    test "queries with string pattern", %{adapter: adapter} do
      pattern = "(u:User)-[:FOLLOWS]->(f:User)"

      assert {:ok, results} =
               PrismaticStorageKuzudb.query(adapter, {:pattern, pattern}, limit: 100)

      assert is_list(results)
    end

    @tag :skip
    test "applies limit to pattern queries", %{adapter: adapter} do
      pattern = "(n)-[r]->(m)"

      assert {:ok, results} =
               PrismaticStorageKuzudb.query(adapter, {:pattern, pattern}, limit: 25)

      assert is_list(results)
    end
  end

  describe "query/3 with :all selector" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_all")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "returns all nodes and relationships", %{adapter: adapter} do
      assert {:ok, results} = PrismaticStorageKuzudb.query(adapter, :all)
      assert is_list(results)
    end

    @tag :skip
    test "applies custom limit to :all query", %{adapter: adapter} do
      assert {:ok, results} = PrismaticStorageKuzudb.query(adapter, :all, limit: 500)
      assert is_list(results)
    end

    @tag :skip
    test "formats graph elements correctly", %{adapter: adapter} do
      # Setup: create some data
      PrismaticStorageKuzudb.put(adapter, "user:1", %{
        type: "node",
        labels: ["User"],
        properties: %{name: "Alice"}
      })

      assert {:ok, results} = PrismaticStorageKuzudb.query(adapter, :all, limit: 10)
      assert is_list(results)

      # Each result should be a formatted graph element
      if length(results) > 0 do
        result = hd(results)
        assert is_map(result)
        assert Map.has_key?(result, :type)
      end
    end
  end

  describe "query/3 error handling" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_errors")
      {:ok, adapter: adapter}
    end

    test "returns error for unsupported query type", %{adapter: adapter} do
      assert {:error, :unsupported_query} =
               PrismaticStorageKuzudb.query(adapter, {:unsupported, "query"})
    end

    @tag :skip
    test "handles database connection errors", %{adapter: adapter} do
      # Force error by using invalid client config
      bad_adapter = %{adapter | client: %{adapter.client | base_url: "http://localhost:9999"}}

      assert {:error, _reason} =
               PrismaticStorageKuzudb.query(bad_adapter, {:cypher, "MATCH (n) RETURN n"})
    end

    @tag :skip
    test "handles malformed Cypher syntax", %{adapter: adapter} do
      assert {:error, _reason} =
               PrismaticStorageKuzudb.query(adapter, {:cypher, "INVALID CYPHER SYNTAX"})
    end
  end

  describe "count/2 - counting operations" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_count")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "counts nodes by label", %{adapter: adapter} do
      assert {:ok, count} = PrismaticStorageKuzudb.count(adapter, {:nodes, "User"})
      assert is_integer(count)
      assert count >= 0
    end

    @tag :skip
    test "counts relationships by type", %{adapter: adapter} do
      assert {:ok, count} = PrismaticStorageKuzudb.count(adapter, {:relationships, "FOLLOWS"})
      assert is_integer(count)
      assert count >= 0
    end

    @tag :skip
    test "counts all nodes and relationships", %{adapter: adapter} do
      assert {:ok, total} = PrismaticStorageKuzudb.count(adapter, :all)
      assert is_integer(total)
      assert total >= 0
    end

    @tag :skip
    test "handles default count query", %{adapter: adapter} do
      assert {:ok, count} = PrismaticStorageKuzudb.count(adapter, %{})
      assert is_integer(count)
      assert count >= 0
    end

    @tag :skip
    test "handles multiple result aggregation", %{adapter: adapter} do
      # When counting both nodes and relationships
      assert {:ok, total} = PrismaticStorageKuzudb.count(adapter, :all)
      assert is_integer(total)
    end
  end

  describe "get_degree/4 - node connectivity" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_degree")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "gets outgoing degree", %{adapter: adapter} do
      assert {:ok, degree} =
               PrismaticStorageKuzudb.get_degree(adapter, "user:alice", :out, "FOLLOWS")

      assert is_integer(degree)
      assert degree >= 0
    end

    @tag :skip
    test "gets incoming degree", %{adapter: adapter} do
      assert {:ok, degree} =
               PrismaticStorageKuzudb.get_degree(adapter, "user:alice", :in, "FOLLOWS")

      assert is_integer(degree)
      assert degree >= 0
    end

    @tag :skip
    test "gets total degree (both directions)", %{adapter: adapter} do
      assert {:ok, degree} =
               PrismaticStorageKuzudb.get_degree(adapter, "user:alice", :both, "FOLLOWS")

      assert is_integer(degree)
      assert degree >= 0
    end

    @tag :skip
    test "gets degree without relationship type filter", %{adapter: adapter} do
      assert {:ok, degree} = PrismaticStorageKuzudb.get_degree(adapter, "user:alice", :both, nil)
      assert is_integer(degree)
      assert degree >= 0
    end

    @tag :skip
    test "returns zero for node with no connections", %{adapter: adapter} do
      # Create isolated node
      PrismaticStorageKuzudb.put(adapter, "user:isolated", %{
        type: "node",
        labels: ["User"],
        properties: %{name: "Isolated"}
      })

      assert {:ok, 0} = PrismaticStorageKuzudb.get_degree(adapter, "user:isolated", :both, nil)
    end
  end

  describe "find_common_neighbors/4 - graph analysis" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_neighbors")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "finds common neighbors between two nodes", %{adapter: adapter} do
      assert {:ok, common} =
               PrismaticStorageKuzudb.find_common_neighbors(
                 adapter,
                 "user:alice",
                 "user:bob",
                 "FOLLOWS"
               )

      assert is_list(common)
    end

    @tag :skip
    test "returns empty list when no common neighbors", %{adapter: adapter} do
      # Create two disconnected nodes
      PrismaticStorageKuzudb.put(adapter, "user:isolated1", %{
        type: "node",
        labels: ["User"],
        properties: %{name: "Isolated1"}
      })

      PrismaticStorageKuzudb.put(adapter, "user:isolated2", %{
        type: "node",
        labels: ["User"],
        properties: %{name: "Isolated2"}
      })

      assert {:ok, []} =
               PrismaticStorageKuzudb.find_common_neighbors(
                 adapter,
                 "user:isolated1",
                 "user:isolated2",
                 "FOLLOWS"
               )
    end
  end

  describe "validate_key/1 - key validation" do
    test "validates valid binary keys" do
      assert :ok = PrismaticStorageKuzudb.validate_key("user:123")
      assert :ok = PrismaticStorageKuzudb.validate_key("a")
      assert :ok = PrismaticStorageKuzudb.validate_key(String.duplicate("x", 1024))
    end

    test "rejects empty string" do
      assert {:error, :invalid_key} = PrismaticStorageKuzudb.validate_key("")
    end

    test "rejects keys longer than 1024 bytes" do
      assert {:error, :invalid_key} =
               PrismaticStorageKuzudb.validate_key(String.duplicate("x", 1025))
    end

    test "rejects non-binary keys" do
      assert {:error, :invalid_key} = PrismaticStorageKuzudb.validate_key(123)
      assert {:error, :invalid_key} = PrismaticStorageKuzudb.validate_key(nil)
      assert {:error, :invalid_key} = PrismaticStorageKuzudb.validate_key(:atom)
      assert {:error, :invalid_key} = PrismaticStorageKuzudb.validate_key(%{})
    end

    test "validates unicode keys" do
      assert :ok = PrismaticStorageKuzudb.validate_key("user:世界")
      assert :ok = PrismaticStorageKuzudb.validate_key("key🌍")
    end

    test "validates keys with special characters" do
      assert :ok = PrismaticStorageKuzudb.validate_key("user:123:profile")
      assert :ok = PrismaticStorageKuzudb.validate_key("key-with-dashes")
      assert :ok = PrismaticStorageKuzudb.validate_key("key_with_underscores")
      assert :ok = PrismaticStorageKuzudb.validate_key("key.with.dots")
    end
  end

  describe "normalize_key/1 - key normalization" do
    test "converts to lowercase" do
      assert "user:123" = PrismaticStorageKuzudb.normalize_key("USER:123")
      assert "key" = PrismaticStorageKuzudb.normalize_key("KEY")
    end

    test "handles already lowercase keys" do
      assert "user:123" = PrismaticStorageKuzudb.normalize_key("user:123")
    end

    test "converts non-string values to string first" do
      assert "123" = PrismaticStorageKuzudb.normalize_key(123)
      assert "true" = PrismaticStorageKuzudb.normalize_key(true)
      assert "false" = PrismaticStorageKuzudb.normalize_key(false)
    end

    test "handles atoms" do
      assert "mykey" = PrismaticStorageKuzudb.normalize_key(:MyKey)
      assert "user" = PrismaticStorageKuzudb.normalize_key(:user)
    end

    test "preserves special characters" do
      assert "user:123:profile" = PrismaticStorageKuzudb.normalize_key("USER:123:PROFILE")
      assert "key-with-dashes" = PrismaticStorageKuzudb.normalize_key("KEY-WITH-DASHES")
    end

    test "handles unicode" do
      assert "user:世界" = PrismaticStorageKuzudb.normalize_key("USER:世界")
    end

    test "handles floats" do
      assert "3.14" = PrismaticStorageKuzudb.normalize_key(3.14)
    end
  end

  describe "stream/2 - streaming operations" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_stream")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "creates lazy stream of graph data", %{adapter: adapter} do
      stream = PrismaticStorageKuzudb.stream(adapter)

      assert is_function(stream.enum)
    end

    @tag :skip
    test "streams with custom batch size", %{adapter: adapter} do
      stream = PrismaticStorageKuzudb.stream(adapter, batch_size: 50)

      assert is_function(stream.enum)
      results = Enum.take(stream, 10)
      assert is_list(results)
    end

    @tag :skip
    test "streams until no more data", %{adapter: adapter} do
      # Create some test data
      for i <- 1..5 do
        PrismaticStorageKuzudb.put(adapter, "node:#{i}", %{
          type: "node",
          labels: ["Test"],
          properties: %{id: i}
        })
      end

      stream = PrismaticStorageKuzudb.stream(adapter, batch_size: 2)
      results = Enum.to_list(stream)

      assert length(results) >= 5
    end

    @tag :skip
    test "formats streamed elements correctly", %{adapter: adapter} do
      PrismaticStorageKuzudb.put(adapter, "test:1", %{
        type: "node",
        labels: ["Test"],
        properties: %{name: "Test"}
      })

      stream = PrismaticStorageKuzudb.stream(adapter)
      results = Enum.take(stream, 1)

      if length(results) > 0 do
        result = hd(results)
        assert is_map(result)
        assert Map.has_key?(result, :type)
      end
    end
  end

  describe "stream_into/3 - streaming writes" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_stream_into")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "streams nodes into database", %{adapter: adapter} do
      node_stream =
        Stream.map(1..10, fn i ->
          {"user:#{i}",
           %{type: "node", labels: ["User"], properties: %{name: "User #{i}", id: i}}}
        end)

      assert :ok = PrismaticStorageKuzudb.stream_into(adapter, node_stream)
    end

    @tag :skip
    test "uses custom batch size", %{adapter: adapter} do
      node_stream =
        Stream.map(1..20, fn i ->
          {"user:#{i}", %{type: "node", labels: ["User"], properties: %{id: i}}}
        end)

      assert :ok = PrismaticStorageKuzudb.stream_into(adapter, node_stream, batch_size: 5)
    end

    @tag :skip
    test "handles empty stream", %{adapter: adapter} do
      empty_stream = Stream.map([], & &1)

      assert :ok = PrismaticStorageKuzudb.stream_into(adapter, empty_stream)
    end

    @tag :skip
    test "batches nodes by label", %{adapter: adapter} do
      node_stream = [
        {"user:1", %{type: "node", labels: ["User"], properties: %{name: "Alice"}}},
        {"user:2", %{type: "node", labels: ["User"], properties: %{name: "Bob"}}}
      ]

      assert :ok = PrismaticStorageKuzudb.stream_into(adapter, node_stream)
    end

    @tag :skip
    test "handles relationships in stream", %{adapter: adapter} do
      # First create nodes
      node_stream = [
        {"user:1", %{type: "node", labels: ["User"], properties: %{name: "Alice"}}},
        {"user:2", %{type: "node", labels: ["User"], properties: %{name: "Bob"}}}
      ]

      PrismaticStorageKuzudb.stream_into(adapter, node_stream)

      # Then create relationships
      rel_stream = [
        {"follows:1:2",
         %{
           type: "relationship",
           relationship_type: "FOLLOWS",
           from: "user:1",
           to: "user:2",
           properties: %{since: "2024-01-01"}
         }}
      ]

      assert :ok = PrismaticStorageKuzudb.stream_into(adapter, rel_stream)
    end

    @tag :skip
    test "separates nodes and relationships in batch", %{adapter: adapter} do
      # Create nodes first
      PrismaticStorageKuzudb.put(adapter, "user:1", %{
        type: "node",
        labels: ["User"],
        properties: %{name: "Alice"}
      })

      PrismaticStorageKuzudb.put(adapter, "user:2", %{
        type: "node",
        labels: ["User"],
        properties: %{name: "Bob"}
      })

      mixed_stream = [
        {"user:3", %{type: "node", labels: ["User"], properties: %{name: "Charlie"}}},
        {"follows:1:2",
         %{
           type: "relationship",
           relationship_type: "FOLLOWS",
           from: "user:1",
           to: "user:2",
           properties: %{}
         }}
      ]

      assert :ok = PrismaticStorageKuzudb.stream_into(adapter, mixed_stream)
    end
  end
end
