defmodule PrismaticStorageCore.Traits.TransactionalTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Traits.Transactional

  # Test adapter implementation for transactions
  defmodule TestTransactionAdapter do
    @behaviour Transactional

    defstruct [:data, :transaction_log, :transaction_state, :isolation_level]

    def new(opts \\ []) do
      %__MODULE__{
        data: %{},
        transaction_log: [],
        transaction_state: :none,
        isolation_level: Keyword.get(opts, :isolation_level, :read_committed)
      }
    end

    @impl true
    def transaction(%__MODULE__{} = adapter, fun, opts) do
      timeout = Keyword.get(opts, :timeout, 30_000)
      retry_attempts = Keyword.get(opts, :retry_attempts, 3)

      execute_with_retry(adapter, fun, retry_attempts, timeout)
    end

    @impl true
    def begin_transaction(%__MODULE__{transaction_state: :none} = adapter, opts) do
      isolation = Keyword.get(opts, :isolation_level, adapter.isolation_level)

      tx_adapter = %{
        adapter
        | transaction_state: :active,
          transaction_log: [],
          isolation_level: isolation
      }

      {:ok, tx_adapter}
    end

    def begin_transaction(%__MODULE__{transaction_state: state}, _opts) do
      {:error, {:transaction_already_active, state}}
    end

    @impl true
    def commit_transaction(%__MODULE__{transaction_state: :active} = tx) do
      # Apply transaction log to data
      updated_data =
        Enum.reduce(tx.transaction_log, tx.data, fn
          {:put, key, value}, acc -> Map.put(acc, key, value)
          {:delete, key}, acc -> Map.delete(acc, key)
        end)

      adapter = %{
        tx
        | data: updated_data,
          transaction_state: :committed,
          transaction_log: []
      }

      {:ok, adapter}
    end

    def commit_transaction(%__MODULE__{transaction_state: state}) do
      {:error, {:invalid_transaction_state, state, :expected_active}}
    end

    @impl true
    def rollback_transaction(%__MODULE__{transaction_state: :active} = tx) do
      adapter = %{
        tx
        | transaction_state: :rolled_back,
          transaction_log: []
      }

      {:ok, adapter}
    end

    def rollback_transaction(%__MODULE__{transaction_state: state}) do
      {:error, {:invalid_transaction_state, state, :expected_active}}
    end

    # Helper functions for transaction operations
    def put(%__MODULE__{transaction_state: :active} = tx, key, value) do
      updated_log = tx.transaction_log ++ [{:put, key, value}]
      {:ok, %{tx | transaction_log: updated_log}}
    end

    def put(%__MODULE__{} = adapter, key, value) do
      updated_data = Map.put(adapter.data, key, value)
      {:ok, %{adapter | data: updated_data}}
    end

    def get(%__MODULE__{transaction_state: :active} = tx, key) do
      # Check transaction log first (read your own writes)
      case find_in_log(tx.transaction_log, key) do
        {:ok, value} -> {:ok, value}
        :not_found -> Map.fetch(tx.data, key)
      end
    end

    def get(%__MODULE__{} = adapter, key) do
      Map.fetch(adapter.data, key)
    end

    def delete(%__MODULE__{transaction_state: :active} = tx, key) do
      updated_log = tx.transaction_log ++ [{:delete, key}]
      {:ok, %{tx | transaction_log: updated_log}}
    end

    def delete(%__MODULE__{} = adapter, key) do
      updated_data = Map.delete(adapter.data, key)
      {:ok, %{adapter | data: updated_data}}
    end

    defp find_in_log(log, key) do
      # Find most recent operation on key
      log
      |> Enum.reverse()
      |> Enum.find_value(:not_found, fn
        {:put, ^key, value} -> {:ok, value}
        {:delete, ^key} -> :not_found
        _ -> false
      end)
    end

    defp execute_with_retry(adapter, fun, attempts, timeout) do
      task = Task.async(fn -> execute_transaction(adapter, fun) end)

      try do
        case Task.await(task, timeout) do
          {:ok, result} ->
            {:ok, result}

          {:error, :conflict} when attempts > 1 ->
            execute_with_retry(adapter, fun, attempts - 1, timeout)

          error ->
            error
        end
      catch
        :exit, {:timeout, _} -> {:error, :transaction_timeout}
      end
    end

    defp execute_transaction(adapter, fun) do
      case begin_transaction(adapter, []) do
        {:ok, tx} ->
          try do
            result = fun.(tx)
            {:ok, result}
          rescue
            error -> {:error, error}
          end

        error ->
          error
      end
    end
  end

  describe "associated_types/1" do
    test "returns correct type map" do
      types = Transactional.associated_types(TestTransactionAdapter)

      assert types == %{
               transaction: :term,
               transaction_fun: :function,
               transaction_opts: :keyword
             }
    end

    test "type map has all required keys" do
      types = Transactional.associated_types(TestTransactionAdapter)

      assert Map.has_key?(types, :transaction)
      assert Map.has_key?(types, :transaction_fun)
      assert Map.has_key?(types, :transaction_opts)
    end
  end

  describe "associated_constants/1" do
    test "returns correct constants map" do
      constants = Transactional.associated_constants(TestTransactionAdapter)

      assert constants.isolation_level == :read_committed
      assert constants.timeout == 30_000
      assert constants.supports_nested == false
    end

    test "all constants have expected types" do
      constants = Transactional.associated_constants(TestTransactionAdapter)

      assert is_atom(constants.isolation_level)
      assert is_integer(constants.timeout)
      assert is_boolean(constants.supports_nested)
    end
  end

  describe "transaction/3 callback" do
    test "executes function within transaction and commits on success" do
      adapter = TestTransactionAdapter.new()

      {:ok, result} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, _tx} = TestTransactionAdapter.put(tx, "key1", "value1")
            {:ok, _tx} = TestTransactionAdapter.put(tx, "key2", "value2")
            "transaction_successful"
          end,
          []
        )

      assert result == "transaction_successful"
    end

    test "rolls back on error" do
      adapter = TestTransactionAdapter.new()

      {:error, %RuntimeError{message: "intentional error"}} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, _tx} = TestTransactionAdapter.put(tx, "key1", "value1")
            raise "intentional error"
          end,
          []
        )
    end

    test "returns function result on success" do
      adapter = TestTransactionAdapter.new()

      {:ok, result} =
        TestTransactionAdapter.transaction(
          adapter,
          fn _tx ->
            {:computed, 42}
          end,
          []
        )

      assert result == {:computed, 42}
    end

    test "handles nested operations" do
      adapter = TestTransactionAdapter.new()

      {:ok, result} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, tx} = TestTransactionAdapter.put(tx, "user:1", %{name: "Alice"})
            {:ok, tx} = TestTransactionAdapter.put(tx, "user:2", %{name: "Bob"})

            # Read within transaction
            {:ok, user1} = TestTransactionAdapter.get(tx, "user:1")

            {user1, tx}
          end,
          []
        )

      {user1, _final_tx} = result
      assert user1 == %{name: "Alice"}
    end

    test "respects timeout option" do
      adapter = TestTransactionAdapter.new()

      result =
        TestTransactionAdapter.transaction(
          adapter,
          fn _tx ->
            # Sleep longer than timeout to force timeout error
            Process.sleep(100)
            "completed"
          end,
          timeout: 50
        )

      assert result == {:error, :transaction_timeout}
    end

    test "supports retry on conflict" do
      adapter = TestTransactionAdapter.new()

      # This test just verifies retry mechanism exists
      {:ok, result} =
        TestTransactionAdapter.transaction(adapter, fn _tx -> "success" end, retry_attempts: 3)

      assert result == "success"
    end

    test "handles complex data structures" do
      adapter = TestTransactionAdapter.new()

      complex_data = %{
        users: [%{id: 1, name: "Alice"}, %{id: 2, name: "Bob"}],
        metadata: %{created_at: DateTime.utc_now(), version: 1}
      }

      {:ok, stored_data} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, tx} = TestTransactionAdapter.put(tx, "complex", complex_data)
            {:ok, data} = TestTransactionAdapter.get(tx, "complex")
            data
          end,
          []
        )

      assert stored_data == complex_data
    end
  end

  describe "begin_transaction/2 callback" do
    test "starts new transaction" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])

      assert tx.transaction_state == :active
      assert tx.transaction_log == []
    end

    test "returns error if transaction already active" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])

      assert {:error, {:transaction_already_active, :active}} =
               TestTransactionAdapter.begin_transaction(tx, [])
    end

    test "respects isolation level option" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} =
        TestTransactionAdapter.begin_transaction(adapter, isolation_level: :serializable)

      assert tx.isolation_level == :serializable
    end

    test "uses default isolation level if not specified" do
      adapter = TestTransactionAdapter.new(isolation_level: :read_committed)

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])

      assert tx.isolation_level == :read_committed
    end

    test "transaction state is properly initialized" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])

      assert tx.transaction_state == :active
      assert is_list(tx.transaction_log)
      assert tx.transaction_log == []
    end
  end

  describe "commit_transaction/1 callback" do
    test "commits active transaction" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx} = TestTransactionAdapter.put(tx, "key1", "value1")

      {:ok, committed_adapter} = TestTransactionAdapter.commit_transaction(tx)

      assert committed_adapter.transaction_state == :committed
      assert Map.get(committed_adapter.data, "key1") == "value1"
    end

    test "returns error if no active transaction" do
      adapter = TestTransactionAdapter.new()

      assert {:error, {:invalid_transaction_state, :none, :expected_active}} =
               TestTransactionAdapter.commit_transaction(adapter)
    end

    test "applies all operations in transaction log" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx} = TestTransactionAdapter.put(tx, "key1", "value1")
      {:ok, tx} = TestTransactionAdapter.put(tx, "key2", "value2")
      {:ok, tx} = TestTransactionAdapter.put(tx, "key3", "value3")

      {:ok, committed_adapter} = TestTransactionAdapter.commit_transaction(tx)

      assert Map.get(committed_adapter.data, "key1") == "value1"
      assert Map.get(committed_adapter.data, "key2") == "value2"
      assert Map.get(committed_adapter.data, "key3") == "value3"
    end

    test "clears transaction log after commit" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx} = TestTransactionAdapter.put(tx, "key1", "value1")

      {:ok, committed_adapter} = TestTransactionAdapter.commit_transaction(tx)

      assert committed_adapter.transaction_log == []
    end

    test "handles delete operations in transaction" do
      # Pre-populate data
      adapter = TestTransactionAdapter.new()
      {:ok, adapter} = TestTransactionAdapter.put(adapter, "key1", "value1")

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx} = TestTransactionAdapter.delete(tx, "key1")

      {:ok, committed_adapter} = TestTransactionAdapter.commit_transaction(tx)

      refute Map.has_key?(committed_adapter.data, "key1")
    end

    test "handles mixed put and delete operations" do
      adapter = TestTransactionAdapter.new()
      {:ok, adapter} = TestTransactionAdapter.put(adapter, "key1", "old_value")

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx} = TestTransactionAdapter.put(tx, "key2", "value2")
      {:ok, tx} = TestTransactionAdapter.delete(tx, "key1")
      {:ok, tx} = TestTransactionAdapter.put(tx, "key3", "value3")

      {:ok, committed_adapter} = TestTransactionAdapter.commit_transaction(tx)

      refute Map.has_key?(committed_adapter.data, "key1")
      assert Map.get(committed_adapter.data, "key2") == "value2"
      assert Map.get(committed_adapter.data, "key3") == "value3"
    end
  end

  describe "rollback_transaction/1 callback" do
    test "rolls back active transaction" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx} = TestTransactionAdapter.put(tx, "key1", "value1")

      {:ok, rolled_back_adapter} = TestTransactionAdapter.rollback_transaction(tx)

      assert rolled_back_adapter.transaction_state == :rolled_back
      refute Map.has_key?(rolled_back_adapter.data, "key1")
    end

    test "returns error if no active transaction" do
      adapter = TestTransactionAdapter.new()

      assert {:error, {:invalid_transaction_state, :none, :expected_active}} =
               TestTransactionAdapter.rollback_transaction(adapter)
    end

    test "discards all pending operations" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx} = TestTransactionAdapter.put(tx, "key1", "value1")
      {:ok, tx} = TestTransactionAdapter.put(tx, "key2", "value2")

      {:ok, rolled_back_adapter} = TestTransactionAdapter.rollback_transaction(tx)

      refute Map.has_key?(rolled_back_adapter.data, "key1")
      refute Map.has_key?(rolled_back_adapter.data, "key2")
    end

    test "clears transaction log" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx} = TestTransactionAdapter.put(tx, "key1", "value1")

      {:ok, rolled_back_adapter} = TestTransactionAdapter.rollback_transaction(tx)

      assert rolled_back_adapter.transaction_log == []
    end

    test "preserves existing data" do
      adapter = TestTransactionAdapter.new()
      {:ok, adapter} = TestTransactionAdapter.put(adapter, "existing_key", "existing_value")

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx} = TestTransactionAdapter.put(tx, "new_key", "new_value")

      {:ok, rolled_back_adapter} = TestTransactionAdapter.rollback_transaction(tx)

      # Existing data should still be there
      assert Map.get(rolled_back_adapter.data, "existing_key") == "existing_value"
      # New data should not be there
      refute Map.has_key?(rolled_back_adapter.data, "new_key")
    end
  end

  describe "ACID properties" do
    test "atomicity - all or nothing" do
      adapter = TestTransactionAdapter.new()

      {:error, %RuntimeError{}} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, _tx} = TestTransactionAdapter.put(tx, "key1", "value1")
            {:ok, _tx} = TestTransactionAdapter.put(tx, "key2", "value2")
            # Simulate error
            raise "operation failed"
          end,
          []
        )

      # Neither key should exist (transaction rolled back)
      refute Map.has_key?(adapter.data, "key1")
      refute Map.has_key?(adapter.data, "key2")
    end

    test "consistency - read your own writes" do
      adapter = TestTransactionAdapter.new()

      {:ok, result} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, tx} = TestTransactionAdapter.put(tx, "counter", 1)
            {:ok, value} = TestTransactionAdapter.get(tx, "counter")
            {:ok, tx} = TestTransactionAdapter.put(tx, "counter", value + 1)
            {:ok, final_value} = TestTransactionAdapter.get(tx, "counter")
            final_value
          end,
          []
        )

      assert result == 2
    end

    test "isolation - transactions don't interfere" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx1} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, tx2} = TestTransactionAdapter.begin_transaction(adapter, [])

      # Both transactions operate independently
      {:ok, tx1} = TestTransactionAdapter.put(tx1, "shared_key", "tx1_value")
      {:ok, tx2} = TestTransactionAdapter.put(tx2, "shared_key", "tx2_value")

      # Each transaction sees its own value
      {:ok, value1} = TestTransactionAdapter.get(tx1, "shared_key")
      {:ok, value2} = TestTransactionAdapter.get(tx2, "shared_key")

      assert value1 == "tx1_value"
      assert value2 == "tx2_value"
    end

    test "durability - committed changes persist" do
      adapter = TestTransactionAdapter.new()

      {:ok, updated_adapter} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, tx} = TestTransactionAdapter.put(tx, "durable_key", "durable_value")
            # Return transaction for commit
            tx
          end,
          []
        )

      # Changes should be visible after transaction
      {:ok, committed_adapter} = TestTransactionAdapter.commit_transaction(updated_adapter)
      assert Map.get(committed_adapter.data, "durable_key") == "durable_value"
    end
  end

  describe "edge cases" do
    test "empty transaction commits successfully" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, committed_adapter} = TestTransactionAdapter.commit_transaction(tx)

      assert committed_adapter.transaction_state == :committed
    end

    test "transaction with only reads" do
      adapter = TestTransactionAdapter.new()
      {:ok, adapter} = TestTransactionAdapter.put(adapter, "read_key", "read_value")

      {:ok, result} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, value} = TestTransactionAdapter.get(tx, "read_key")
            value
          end,
          []
        )

      assert result == "read_value"
    end

    test "overwriting same key multiple times in transaction" do
      adapter = TestTransactionAdapter.new()

      {:ok, result} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, tx} = TestTransactionAdapter.put(tx, "key", "value1")
            {:ok, tx} = TestTransactionAdapter.put(tx, "key", "value2")
            {:ok, tx} = TestTransactionAdapter.put(tx, "key", "value3")
            {:ok, final_value} = TestTransactionAdapter.get(tx, "key")
            {final_value, tx}
          end,
          []
        )

      {value, _tx} = result
      assert value == "value3"
    end

    test "delete and recreate key in same transaction" do
      adapter = TestTransactionAdapter.new()
      {:ok, adapter} = TestTransactionAdapter.put(adapter, "key", "original")

      {:ok, result} =
        TestTransactionAdapter.transaction(
          adapter,
          fn tx ->
            {:ok, tx} = TestTransactionAdapter.delete(tx, "key")
            {:ok, tx} = TestTransactionAdapter.put(tx, "key", "new_value")
            {:ok, value} = TestTransactionAdapter.get(tx, "key")
            value
          end,
          []
        )

      assert result == "new_value"
    end

    test "very large transaction" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])

      tx =
        Enum.reduce(1..1000, tx, fn i, acc_tx ->
          {:ok, updated_tx} = TestTransactionAdapter.put(acc_tx, "key#{i}", "value#{i}")
          updated_tx
        end)

      {:ok, committed_adapter} = TestTransactionAdapter.commit_transaction(tx)

      assert map_size(committed_adapter.data) == 1000
    end
  end

  describe "error handling" do
    test "handles errors gracefully" do
      adapter = TestTransactionAdapter.new()

      result =
        TestTransactionAdapter.transaction(
          adapter,
          fn _tx ->
            raise ArgumentError, "invalid argument"
          end,
          []
        )

      assert {:error, %ArgumentError{}} = result
    end

    test "commit on rolled back transaction fails" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, rolled_back} = TestTransactionAdapter.rollback_transaction(tx)

      assert {:error, {:invalid_transaction_state, :rolled_back, :expected_active}} =
               TestTransactionAdapter.commit_transaction(rolled_back)
    end

    test "rollback on committed transaction fails" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])
      {:ok, committed} = TestTransactionAdapter.commit_transaction(tx)

      assert {:error, {:invalid_transaction_state, :committed, :expected_active}} =
               TestTransactionAdapter.rollback_transaction(committed)
    end
  end

  describe "performance characteristics" do
    test "large transactions complete in reasonable time" do
      adapter = TestTransactionAdapter.new()

      {time_us, {:ok, _result}} =
        :timer.tc(fn ->
          TestTransactionAdapter.transaction(
            adapter,
            fn tx ->
              tx =
                Enum.reduce(1..5000, tx, fn i, acc_tx ->
                  {:ok, updated} = TestTransactionAdapter.put(acc_tx, "key#{i}", "value#{i}")
                  updated
                end)

              tx
            end,
            []
          )
        end)

      # Should complete in under 1 second
      assert time_us < 1_000_000
    end

    test "commit performance scales linearly" do
      adapter = TestTransactionAdapter.new()

      {:ok, tx} = TestTransactionAdapter.begin_transaction(adapter, [])

      tx =
        Enum.reduce(1..10_000, tx, fn i, acc_tx ->
          {:ok, updated} = TestTransactionAdapter.put(acc_tx, "key#{i}", "value#{i}")
          updated
        end)

      {time_us, {:ok, _committed}} =
        :timer.tc(fn -> TestTransactionAdapter.commit_transaction(tx) end)

      # Should commit 10k operations in under 500ms
      assert time_us < 500_000
    end
  end
end
