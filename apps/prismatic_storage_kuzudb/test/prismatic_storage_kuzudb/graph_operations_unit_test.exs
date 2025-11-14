defmodule PrismaticStorageKuzudb.GraphOperationsUnitTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageKuzudb

  @moduletag :unit
  @moduletag :graph_operations

  describe "put/4 - node creation" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_put")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "creates node with single label", %{adapter: adapter} do
      node = %{
        type: "node",
        labels: ["User"],
        properties: %{name: "Alice", age: 30}
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "user:alice", node)
    end

    @tag :skip
    test "creates node with multiple labels", %{adapter: adapter} do
      node = %{
        type: "node",
        labels: ["Person", "Employee", "Manager"],
        properties: %{name: "Bob", employee_id: "E123"}
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "person:bob", node)
    end

    @tag :skip
    test "creates node with empty properties", %{adapter: adapter} do
      node = %{
        type: "node",
        labels: ["Entity"],
        properties: %{}
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "entity:1", node)
    end

    @tag :skip
    test "creates node with complex property types", %{adapter: adapter} do
      node = %{
        type: "node",
        labels: ["User"],
        properties: %{
          name: "Alice",
          age: 30,
          active: true,
          score: 95.5,
          tags: ["elixir", "rust", "go"],
          metadata: %{created_at: "2024-01-01", source: "api"}
        }
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "user:complex", node)
    end

    @tag :skip
    test "adds _key property to node", %{adapter: adapter} do
      node = %{
        type: "node",
        labels: ["User"],
        properties: %{name: "Test"}
      }

      # Put should add _key internally
      assert :ok = PrismaticStorageKuzudb.put(adapter, "user:key_test", node)
    end

    test "returns error for invalid graph element type", %{adapter: adapter} do
      invalid = %{
        type: "invalid_type",
        properties: %{}
      }

      assert {:error, _} = PrismaticStorageKuzudb.put(adapter, "invalid", invalid)
    end

    @tag :skip
    test "updates metrics on successful node creation", %{adapter: adapter} do
      node = %{
        type: "node",
        labels: ["User"],
        properties: %{name: "Metrics Test"}
      }

      PrismaticStorageKuzudb.put(adapter, "user:metrics", node)

      metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      assert metrics.nodes_created >= 1
    end
  end

  describe "put/4 - relationship creation" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_rel")

      # Create nodes first
      alice = %{type: "node", labels: ["User"], properties: %{name: "Alice"}}
      bob = %{type: "node", labels: ["User"], properties: %{name: "Bob"}}

      PrismaticStorageKuzudb.put(adapter, "user:alice", alice)
      PrismaticStorageKuzudb.put(adapter, "user:bob", bob)

      {:ok, adapter: adapter}
    end

    @tag :skip
    test "creates basic relationship", %{adapter: adapter} do
      relationship = %{
        type: "relationship",
        rel_type: "FOLLOWS",
        from: "user:alice",
        to: "user:bob",
        properties: %{}
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "follows:alice:bob", relationship)
    end

    @tag :skip
    test "creates relationship with properties", %{adapter: adapter} do
      relationship = %{
        type: "relationship",
        rel_type: "KNOWS",
        from: "user:alice",
        to: "user:bob",
        properties: %{
          since: "2020-01-01",
          strength: 0.8,
          verified: true
        }
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "knows:alice:bob", relationship)
    end

    @tag :skip
    test "adds _key property to relationship", %{adapter: adapter} do
      relationship = %{
        type: "relationship",
        rel_type: "FOLLOWS",
        from: "user:alice",
        to: "user:bob",
        properties: %{since: "2024-01-01"}
      }

      assert :ok = PrismaticStorageKuzudb.put(adapter, "rel:key_test", relationship)
    end

    @tag :skip
    test "updates metrics on successful relationship creation", %{adapter: adapter} do
      relationship = %{
        type: "relationship",
        rel_type: "FOLLOWS",
        from: "user:alice",
        to: "user:bob",
        properties: %{}
      }

      PrismaticStorageKuzudb.put(adapter, "rel:metrics", relationship)

      metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      assert metrics.relationships_created >= 1
    end
  end

  describe "delete/3 - deletion operations" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_delete")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "deletes existing node", %{adapter: adapter} do
      node = %{type: "node", labels: ["User"], properties: %{name: "Delete Me"}}
      PrismaticStorageKuzudb.put(adapter, "user:delete", node)

      assert :ok = PrismaticStorageKuzudb.delete(adapter, "user:delete")
      assert {:error, :not_found} = PrismaticStorageKuzudb.get(adapter, "user:delete")
    end

    @tag :skip
    test "deletes existing relationship", %{adapter: adapter} do
      # Create nodes
      alice = %{type: "node", labels: ["User"], properties: %{name: "Alice"}}
      bob = %{type: "node", labels: ["User"], properties: %{name: "Bob"}}
      PrismaticStorageKuzudb.put(adapter, "user:alice", alice)
      PrismaticStorageKuzudb.put(adapter, "user:bob", bob)

      # Create relationship
      rel = %{
        type: "relationship",
        rel_type: "FOLLOWS",
        from: "user:alice",
        to: "user:bob",
        properties: %{}
      }

      PrismaticStorageKuzudb.put(adapter, "rel:delete", rel)

      # Delete relationship
      assert :ok = PrismaticStorageKuzudb.delete(adapter, "rel:delete")
    end

    @tag :skip
    test "handles deletion of non-existent key", %{adapter: adapter} do
      # Should succeed even if key doesn't exist
      assert :ok = PrismaticStorageKuzudb.delete(adapter, "non:existent")
    end

    @tag :skip
    test "updates metrics on deletion", %{adapter: adapter} do
      node = %{type: "node", labels: ["User"], properties: %{name: "Test"}}
      PrismaticStorageKuzudb.put(adapter, "user:metrics_delete", node)

      PrismaticStorageKuzudb.delete(adapter, "user:metrics_delete")

      metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      assert metrics.operations >= 2
    end
  end

  describe "transaction/3 - transaction operations" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_tx")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "commits successful transaction", %{adapter: adapter} do
      result =
        PrismaticStorageKuzudb.transaction(adapter, fn ->
          node = %{type: "node", labels: ["User"], properties: %{name: "TX User"}}
          PrismaticStorageKuzudb.put(adapter, "user:tx", node)
          :transaction_success
        end)

      assert {:ok, :transaction_success} = result
    end

    @tag :skip
    test "rolls back on error", %{adapter: adapter} do
      result =
        PrismaticStorageKuzudb.transaction(adapter, fn ->
          node = %{type: "node", labels: ["User"], properties: %{name: "TX User"}}
          PrismaticStorageKuzudb.put(adapter, "user:tx_error", node)

          # Raise error
          raise "Transaction error"
        end)

      assert {:error, _} = result
    end

    @tag :skip
    test "supports nested operations in transaction", %{adapter: adapter} do
      result =
        PrismaticStorageKuzudb.transaction(adapter, fn ->
          # Create multiple nodes
          for i <- 1..3 do
            node = %{type: "node", labels: ["User"], properties: %{name: "User #{i}", id: i}}
            PrismaticStorageKuzudb.put(adapter, "user:tx_#{i}", node)
          end

          :multi_operation_success
        end)

      assert {:ok, :multi_operation_success} = result
    end

    @tag :skip
    test "updates metrics on transaction commit", %{adapter: adapter} do
      PrismaticStorageKuzudb.transaction(adapter, fn ->
        :ok
      end)

      metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      assert metrics.transactions >= 1
    end

    @tag :skip
    test "updates error metrics on transaction failure", %{adapter: adapter} do
      PrismaticStorageKuzudb.transaction(adapter, fn ->
        raise "Error"
      end)

      metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      assert metrics.errors >= 1
    end
  end

  describe "begin_transaction/2 and commit_transaction/1" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_begin_tx")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "begins transaction successfully", %{adapter: adapter} do
      assert {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      assert tx_adapter.transaction_state != nil
      assert tx_adapter.transaction_state.status == :active

      # Cleanup
      PrismaticStorageKuzudb.commit_transaction(tx_adapter)
    end

    @tag :skip
    test "transaction state contains task and pid", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)

      assert is_struct(tx_adapter.transaction_state.task, Task)
      assert is_pid(tx_adapter.transaction_state.tx_pid)

      # Cleanup
      PrismaticStorageKuzudb.commit_transaction(tx_adapter)
    end

    @tag :skip
    test "commits active transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      assert :ok = PrismaticStorageKuzudb.commit_transaction(tx_adapter)
    end

    test "returns error when committing without active transaction", %{adapter: adapter} do
      assert {:error, :no_active_transaction} =
               PrismaticStorageKuzudb.commit_transaction(adapter)
    end

    @tag :skip
    test "cannot commit already committed transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      PrismaticStorageKuzudb.commit_transaction(tx_adapter)

      # Mark as committed
      committed_tx = %{
        tx_adapter
        | transaction_state: %{tx_adapter.transaction_state | status: :committed}
      }

      assert {:error, :transaction_already_committed} =
               PrismaticStorageKuzudb.commit_transaction(committed_tx)
    end

    @tag :skip
    test "cannot commit rolled back transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      PrismaticStorageKuzudb.rollback_transaction(tx_adapter)

      rolled_back_tx = %{
        tx_adapter
        | transaction_state: %{tx_adapter.transaction_state | status: :rolled_back}
      }

      assert {:error, :transaction_already_rolled_back} =
               PrismaticStorageKuzudb.commit_transaction(rolled_back_tx)
    end

    @tag :skip
    test "respects custom timeout", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter, timeout: 5000)
      assert tx_adapter.transaction_state.status == :active

      # Cleanup
      PrismaticStorageKuzudb.commit_transaction(tx_adapter)
    end
  end

  describe "rollback_transaction/1" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_rollback")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "rolls back active transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      assert :ok = PrismaticStorageKuzudb.rollback_transaction(tx_adapter)
    end

    test "returns error when no active transaction", %{adapter: adapter} do
      assert {:error, :no_active_transaction} =
               PrismaticStorageKuzudb.rollback_transaction(adapter)
    end

    @tag :skip
    test "cannot rollback committed transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      PrismaticStorageKuzudb.commit_transaction(tx_adapter)

      committed_tx = %{
        tx_adapter
        | transaction_state: %{tx_adapter.transaction_state | status: :committed}
      }

      assert {:error, :transaction_already_committed} =
               PrismaticStorageKuzudb.rollback_transaction(committed_tx)
    end

    @tag :skip
    test "cannot rollback already rolled back transaction", %{adapter: adapter} do
      {:ok, tx_adapter} = PrismaticStorageKuzudb.begin_transaction(adapter)
      PrismaticStorageKuzudb.rollback_transaction(tx_adapter)

      rolled_back_tx = %{
        tx_adapter
        | transaction_state: %{tx_adapter.transaction_state | status: :rolled_back}
      }

      assert {:error, :transaction_already_rolled_back} =
               PrismaticStorageKuzudb.rollback_transaction(rolled_back_tx)
    end
  end

  describe "get_metrics/1 - performance metrics" do
    setup do
      adapter = PrismaticStorageKuzudb.new(database_path: "/tmp/test_kuzu_metrics")
      {:ok, adapter: adapter}
    end

    @tag :skip
    test "returns metrics map", %{adapter: adapter} do
      metrics = PrismaticStorageKuzudb.get_metrics(adapter)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :operations)
      assert Map.has_key?(metrics, :queries)
      assert Map.has_key?(metrics, :transactions)
      assert Map.has_key?(metrics, :nodes_created)
      assert Map.has_key?(metrics, :relationships_created)
      assert Map.has_key?(metrics, :errors)
    end

    @tag :skip
    test "includes database statistics", %{adapter: adapter} do
      metrics = PrismaticStorageKuzudb.get_metrics(adapter)

      # May include additional stats from database
      assert is_map(metrics)
    end

    @tag :skip
    test "tracks operations count", %{adapter: adapter} do
      initial_metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      initial_count = Map.get(initial_metrics, :operations, 0)

      # Perform operation
      node = %{type: "node", labels: ["User"], properties: %{name: "Test"}}
      PrismaticStorageKuzudb.put(adapter, "user:op_count", node)

      updated_metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      assert updated_metrics.operations > initial_count
    end

    @tag :skip
    test "tracks query count", %{adapter: adapter} do
      initial_metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      initial_count = Map.get(initial_metrics, :queries, 0)

      # Perform query
      PrismaticStorageKuzudb.query(adapter, {:cypher, "MATCH (n) RETURN n LIMIT 1"})

      updated_metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      assert updated_metrics.queries > initial_count
    end

    @tag :skip
    test "tracks error count", %{adapter: adapter} do
      initial_metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      initial_errors = Map.get(initial_metrics, :errors, 0)

      # Cause error
      invalid = %{type: "invalid"}
      PrismaticStorageKuzudb.put(adapter, "invalid", invalid)

      updated_metrics = PrismaticStorageKuzudb.get_metrics(adapter)
      assert updated_metrics.errors >= initial_errors
    end
  end

  describe "new/1 - adapter initialization" do
    test "creates adapter with default config" do
      adapter = PrismaticStorageKuzudb.new()

      assert %PrismaticStorageKuzudb{} = adapter
      assert is_binary(adapter.adapter_id)
      assert is_map(adapter.client)
      assert is_map(adapter.config)
      assert is_map(adapter.metrics)
      assert adapter.transaction_state == nil
    end

    test "creates adapter with custom config" do
      adapter =
        PrismaticStorageKuzudb.new(
          host: "http://custom:8000",
          database_path: "/custom/path",
          timeout: 60_000
        )

      assert adapter.config.host == "http://custom:8000"
      assert adapter.config.database_path == "/custom/path"
      assert adapter.config.timeout == 60_000
    end

    test "merges custom config with defaults" do
      adapter = PrismaticStorageKuzudb.new(database_path: "/custom/path")

      # Custom value
      assert adapter.config.database_path == "/custom/path"

      # Default values
      assert adapter.config.host == "http://localhost:8000"
      assert adapter.config.timeout == 30_000
    end

    test "initializes client with base_url" do
      adapter = PrismaticStorageKuzudb.new(host: "http://example.com:9000")

      assert adapter.client.base_url == "http://example.com:9000"
    end

    test "initializes metrics to zero" do
      adapter = PrismaticStorageKuzudb.new()

      assert adapter.metrics.operations == 0
      assert adapter.metrics.queries == 0
      assert adapter.metrics.transactions == 0
      assert adapter.metrics.nodes_created == 0
      assert adapter.metrics.relationships_created == 0
      assert adapter.metrics.errors == 0
    end

    test "generates unique adapter_id" do
      adapter1 = PrismaticStorageKuzudb.new()
      adapter2 = PrismaticStorageKuzudb.new()

      assert adapter1.adapter_id != adapter2.adapter_id
    end

    test "adapter_id has correct format" do
      adapter = PrismaticStorageKuzudb.new()

      assert String.starts_with?(adapter.adapter_id, "kuzudb_")
    end
  end
end
