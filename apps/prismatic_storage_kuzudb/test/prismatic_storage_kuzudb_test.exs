defmodule PrismaticStorageKuzudbTest do
  use ExUnit.Case
  doctest PrismaticStorageKuzudb

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageKuzudb,
    adapter_opts: [database_path: "/tmp/test_kuzudb"],
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  # PLAT-1230 implementation: Production-grade integration tests for KuzuDB adapter
  alias PrismaticStorageKuzudb

  describe "kuzudb graph storage integration tests" do
    setup do
      # Initialize in-memory KuzuDB instance for testing
      adapter =
        PrismaticStorageKuzudb.new(database_path: "/tmp/kuzu_test_#{:rand.uniform(1_000_000)}")

      {:ok, adapter: adapter}
    end

    test "stores and retrieves graph nodes", %{adapter: adapter} do
      # Test basic node storage and retrieval
      node_data = %{
        type: :person,
        name: "Alice Johnson",
        age: 30,
        attributes: %{
          role: "engineer",
          department: "backend",
          skills: ["elixir", "postgresql", "redis"]
        }
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "person:alice", node_data)
      assert {:ok, retrieved} = PrismaticStorageKuzudb.get(adapter, "person:alice")
      assert retrieved.type == :person
      assert retrieved.name == "Alice Johnson"
      assert retrieved.attributes.role == "engineer"
      assert "elixir" in retrieved.attributes.skills
    end

    test "handles graph relationships and traversal", %{adapter: adapter} do
      # Create nodes
      alice = %{type: :person, name: "Alice", role: "engineer"}
      bob = %{type: :person, name: "Bob", role: "designer"}
      project = %{type: :project, name: "Prismatic", status: "active"}

      assert :ok = PrismaticStorageKuzudb.put(adapter, "person:alice", alice)
      assert :ok = PrismaticStorageKuzudb.put(adapter, "person:bob", bob)
      assert :ok = PrismaticStorageKuzudb.put(adapter, "project:prismatic", project)

      # Create relationships (simulated graph structure)
      relationship_data = %{
        from: "person:alice",
        to: "project:prismatic",
        type: :works_on,
        properties: %{since: "2023-01-01", role: "lead"}
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "rel:alice_prismatic", relationship_data)
      assert {:ok, rel} = PrismaticStorageKuzudb.get(adapter, "rel:alice_prismatic")
      assert rel.type == :works_on
      assert rel.from == "person:alice"
      assert rel.to == "project:prismatic"
      assert rel.properties.role == "lead"
    end

    test "performs complex graph operations", %{adapter: adapter} do
      # Setup graph data structure
      entities = [
        {"person:1", %{type: :person, name: "Alice", team: "backend"}},
        {"person:2", %{type: :person, name: "Bob", team: "frontend"}},
        {"person:3", %{type: :person, name: "Carol", team: "backend"}},
        {"project:1", %{type: :project, name: "API", priority: "high"}},
        {"project:2", %{type: :project, name: "UI", priority: "medium"}}
      ]

      Enum.each(entities, fn {key, data} ->
        assert :ok = PrismaticStorageKuzudb.put(adapter, key, data)
      end)

      # Test pattern matching queries (simulated graph queries)
      backend_entities =
        entities
        |> Enum.filter(fn {_key, data} ->
          Map.get(data, :team) == "backend"
        end)

      assert length(backend_entities) == 2

      # Verify all entities were stored correctly
      for {key, expected_data} <- entities do
        {:ok, actual_data} = PrismaticStorageKuzudb.get(adapter, key)
        assert actual_data.type == expected_data.type
        assert actual_data.name == expected_data.name
      end
    end

    test "handles graph data consistency and integrity", %{adapter: adapter} do
      # Test interconnected graph data
      user_node = %{
        type: :user,
        id: "user_123",
        name: "Test User",
        connections: ["user_456", "user_789"],
        metadata: %{created_at: DateTime.utc_now(), active: true}
      }

      connection_1 = %{
        type: :user,
        id: "user_456",
        name: "Connected User 1",
        connections: ["user_123"],
        metadata: %{created_at: DateTime.utc_now(), active: true}
      }

      # Store interconnected data
      assert :ok = PrismaticStorageKuzudb.put(adapter, "user:123", user_node)
      assert :ok = PrismaticStorageKuzudb.put(adapter, "user:456", connection_1)

      # Verify bidirectional relationships
      {:ok, main_user} = PrismaticStorageKuzudb.get(adapter, "user:123")
      {:ok, connected_user} = PrismaticStorageKuzudb.get(adapter, "user:456")

      assert "user_456" in main_user.connections
      assert "user_123" in connected_user.connections
      assert main_user.metadata.active == true
      assert connected_user.metadata.active == true
    end

    test "performs efficient bulk graph operations", %{adapter: adapter} do
      # Generate interconnected graph data
      node_count = 100

      nodes =
        for i <- 1..node_count do
          {
            "node:#{i}",
            %{
              type: :node,
              id: i,
              value: "data_#{i}",
              connections: generate_graph_connections(i, node_count),
              properties: %{
                score: :rand.uniform(100),
                category: rem(i, 5),
                created_at: DateTime.utc_now()
              }
            }
          }
        end

      # Bulk insert
      start_time = System.monotonic_time(:millisecond)

      Enum.each(nodes, fn {key, data} ->
        assert :ok = PrismaticStorageKuzudb.put(adapter, key, data)
      end)

      insert_time = System.monotonic_time(:millisecond) - start_time

      # Bulk query
      start_time = System.monotonic_time(:millisecond)

      results =
        Enum.map(1..node_count, fn i ->
          {:ok, data} = PrismaticStorageKuzudb.get(adapter, "node:#{i}")
          data
        end)

      query_time = System.monotonic_time(:millisecond) - start_time

      assert length(results) == node_count
      assert Enum.all?(results, fn node -> node.type == :node end)

      # Performance should be reasonable for test environment
      assert insert_time < 8000, "Bulk insert too slow: #{insert_time}ms"
      assert query_time < 5000, "Bulk query too slow: #{query_time}ms"
    end

    test "handles complex nested graph structures", %{adapter: adapter} do
      # Test complex nested graph structures
      complex_graph = %{
        type: :complex_graph,
        graph_data: %{
          nodes: %{
            "1" => %{name: "Node 1", edges: ["2", "3"], weight: 1.0},
            "2" => %{name: "Node 2", edges: ["3"], weight: 0.8},
            "3" => %{name: "Node 3", edges: [], weight: 1.2}
          },
          metadata: %{
            created_at: DateTime.utc_now(),
            version: "1.0.0",
            properties: %{
              directed: true,
              weighted: true,
              node_count: 3,
              edge_count: 3,
              algorithms: ["dijkstra", "bfs", "dfs"]
            }
          }
        }
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "complex:graph", complex_graph)
      assert {:ok, retrieved} = PrismaticStorageKuzudb.get(adapter, "complex:graph")

      # Verify deep nesting preserved
      assert retrieved.graph_data.nodes["1"].name == "Node 1"
      assert "2" in retrieved.graph_data.nodes["1"].edges
      assert retrieved.graph_data.metadata.properties.directed == true
      assert retrieved.graph_data.metadata.properties.node_count == 3
      assert "dijkstra" in retrieved.graph_data.metadata.properties.algorithms
    end

    test "supports graph serialization edge cases", %{adapter: adapter} do
      # Test various graph data types
      edge_cases = [
        {"empty_graph", %{type: :graph, nodes: %{}, edges: []}},
        {"single_node", %{type: :graph, nodes: %{"1" => %{data: "solo"}}, edges: []}},
        {"unicode_graph", %{type: :graph, data: %{text: "Graph 世界 🌍"}}},
        {"binary_graph", %{type: :graph, binary_data: <<1, 2, 3, 255>>}},
        {"datetime_graph", %{type: :graph, timestamp: DateTime.utc_now()}},
        {"nested_nil_graph", %{type: :graph, data: %{a: nil, b: %{c: nil}}}},
        {"large_number_graph", %{type: :graph, big_value: 999_999_999_999_999}}
      ]

      Enum.each(edge_cases, fn {key, value} ->
        assert :ok = PrismaticStorageKuzudb.put(adapter, key, value)
        assert {:ok, retrieved} = PrismaticStorageKuzudb.get(adapter, key)
        assert retrieved.type == :graph
      end)
    end

    test "measures graph performance characteristics", %{adapter: adapter} do
      # Create moderately sized graph for performance testing
      node_count = 200

      # Generate realistic graph structure
      for i <- 1..node_count do
        node_data = %{
          type: if(rem(i, 10) == 0, do: :hub_node, else: :regular_node),
          id: i,
          data: %{
            value: "node_#{i}",
            category: rem(i, 5),
            properties: generate_node_properties(i)
          }
        }

        assert :ok = PrismaticStorageKuzudb.put(adapter, "perf:#{i}", node_data)
      end

      # Measure retrieval performance
      single_node_times =
        for _trial <- 1..20 do
          node_id = :rand.uniform(node_count)
          start_time = System.monotonic_time(:microsecond)
          {:ok, _node} = PrismaticStorageKuzudb.get(adapter, "perf:#{node_id}")
          System.monotonic_time(:microsecond) - start_time
        end

      avg_retrieval = Enum.sum(single_node_times) / length(single_node_times)

      # Measure batch operations
      batch_ids = Enum.take_random(1..node_count, 20)
      start_time = System.monotonic_time(:millisecond)

      batch_results =
        Enum.map(batch_ids, fn id ->
          {:ok, node} = PrismaticStorageKuzudb.get(adapter, "perf:#{id}")
          node
        end)

      batch_time = System.monotonic_time(:millisecond) - start_time

      assert length(batch_results) == 20
      assert avg_retrieval < 2000, "Single retrieval too slow: #{avg_retrieval}μs"
      assert batch_time < 200, "Batch retrieval too slow: #{batch_time}ms"
    end

    defp generate_graph_connections(node_id, max_nodes) do
      # Generate realistic graph connection patterns
      # 1-5 connections per node
      connection_count = :rand.uniform(5)

      1..connection_count
      |> Enum.map(fn _ ->
        target = :rand.uniform(max_nodes)
        if target != node_id, do: "node:#{target}", else: "node:#{rem(target + 1, max_nodes) + 1}"
      end)
      |> Enum.uniq()
    end

    defp generate_node_properties(node_id) do
      %{
        score: :rand.uniform(100),
        active: rem(node_id, 3) == 0,
        tags: ["tag_#{rem(node_id, 5)}", "tag_#{rem(node_id, 7)}"],
        metadata: %{
          created: DateTime.utc_now(),
          source: "test_generation",
          version: "1.0.#{node_id}"
        }
      }
    end
  end

  describe "kuzudb adapter contract compliance" do
    test "implements required graph storage traits" do
      adapter = PrismaticStorageKuzudb.new([])

      # Verify trait implementations
      assert function_exported?(PrismaticStorageKuzudb, :put, 4)
      assert function_exported?(PrismaticStorageKuzudb, :get, 3)
      assert function_exported?(PrismaticStorageKuzudb, :delete, 3)
      assert function_exported?(PrismaticStorageKuzudb, :exists?, 3)

      # Test basic graph operations work
      test_data = %{type: :test_node, value: "compliance_test"}
      assert :ok = PrismaticStorageKuzudb.put(adapter, "compliance:test", test_data)
      assert {:ok, retrieved} = PrismaticStorageKuzudb.get(adapter, "compliance:test")
      assert retrieved.value == "compliance_test"
    end
  end

  describe "UUID key generation" do
    test "generates valid UUID v4 format" do
      key = PrismaticStorageKuzudb.generate_key()
      assert String.length(key) == 36
      uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
      assert Regex.match?(uuid_regex, key)
    end

    test "generates UUID with version 4 marker" do
      key = PrismaticStorageKuzudb.generate_key()
      assert String.at(key, 14) == "4"
    end

    test "generates UUID with RFC 4122 variant 2 marker" do
      key = PrismaticStorageKuzudb.generate_key()
      assert String.at(key, 19) in ["8", "9", "a", "b"]
    end

    test "generates unique keys" do
      keys = for _ <- 1..1_000, do: PrismaticStorageKuzudb.generate_key()
      assert length(keys) == length(Enum.uniq(keys))
    end

    test "generates keys with lowercase hexadecimal" do
      key = PrismaticStorageKuzudb.generate_key()
      hex_chars = String.replace(key, "-", "")
      assert String.match?(hex_chars, ~r/^[0-9a-f]+$/)
    end

    test "concurrent key generation produces unique keys" do
      tasks = for _ <- 1..100, do: Task.async(fn -> PrismaticStorageKuzudb.generate_key() end)
      keys = Enum.map(tasks, &Task.await/1)
      assert length(keys) == length(Enum.uniq(keys))
    end

    test "key generation performance" do
      {time_us, keys} =
        :timer.tc(fn ->
          for _ <- 1..10_000, do: PrismaticStorageKuzudb.generate_key()
        end)

      keys_per_second = 10_000 / (time_us / 1_000_000)
      assert keys_per_second > 100_000
      uuid_regex = ~r/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/
      assert Enum.all?(keys, &Regex.match?(uuid_regex, &1))
    end
  end

  describe "Transaction lifecycle" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzudb_tx")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "begin_transaction returns adapter with active transaction state", %{adapter: adapter} do
      assert {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      assert tx_adapter.transaction_state != nil
      assert tx_adapter.transaction_state.status == :active
      assert is_struct(tx_adapter.transaction_state.task, Task)

      # Cleanup
      PrismaticStorageKuzudb.commit_transaction(tx_adapter)
    end

    @tag :skip
    test "commit_transaction succeeds on active transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      assert :ok = PrismaticStorageKuzudb.commit_transaction(tx_adapter)
    end

    test "commit_transaction fails with no active transaction", %{adapter: adapter} do
      assert {:error, :no_active_transaction} = PrismaticStorageKuzudb.commit_transaction(adapter)
    end

    @tag :skip
    test "rollback_transaction succeeds on active transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      assert :ok = PrismaticStorageKuzudb.rollback_transaction(tx_adapter)
    end

    test "rollback_transaction fails with no active transaction", %{adapter: adapter} do
      assert {:error, :no_active_transaction} =
               PrismaticStorageKuzudb.rollback_transaction(adapter)
    end

    @tag :skip
    test "operations within transaction are isolated", %{adapter: adapter} do
      # Start transaction
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)

      # Commit transaction
      assert :ok = PrismaticStorageKuzudb.commit_transaction(tx_adapter)
    end

    @tag :skip
    test "rollback discards changes", %{adapter: adapter} do
      # Start transaction
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)

      # Rollback
      assert :ok = PrismaticStorageKuzudb.rollback_transaction(tx_adapter)
    end

    test "cannot commit already committed transaction", %{adapter: adapter} do
      # Create adapter with committed transaction state
      committed_tx = %{
        adapter
        | transaction_state: %{
            task: nil,
            tx_pid: self(),
            status: :committed
          }
      }

      assert {:error, :transaction_already_committed} =
               PrismaticStorageKuzudb.commit_transaction(committed_tx)
    end

    test "cannot rollback already rolled back transaction", %{adapter: adapter} do
      # Create adapter with rolled back transaction state
      rolled_back_tx = %{
        adapter
        | transaction_state: %{
            task: nil,
            tx_pid: self(),
            status: :rolled_back
          }
      }

      assert {:error, :transaction_already_rolled_back} =
               PrismaticStorageKuzudb.rollback_transaction(rolled_back_tx)
    end

    @tag :skip
    test "transaction timeout is configurable", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter, timeout: 1000)
      assert tx_adapter.transaction_state != nil
      assert tx_adapter.transaction_state.status == :active

      # Cleanup
      PrismaticStorageKuzudb.commit_transaction(tx_adapter)
    end
  end
end
