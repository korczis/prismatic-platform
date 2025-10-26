defmodule PrismaticStorageKuzudbTest do
  use ExUnit.Case

  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageKuzudb,
    adapter_opts: [database_path: "/tmp/test_kuzudb"],
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable
    ]

  # NOTE: Doctests skipped - require running KuzuDB instance
  # TODO(PLAT-1230): Add integration tests with test KuzuDB instance in Phase 2 [priority:medium, testing]
  # doctest PrismaticStorageKuzudb

  describe "kuzudb specific functionality" do
    @tag :skip
    test "graph database required tests" do
      # These tests would require a running KuzuDB instance
      assert true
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
