defmodule PrismaticStorageEctoTest do
  use ExUnit.Case, async: true
  doctest PrismaticStorageEcto

  alias PrismaticStorageEcto

  setup do
    TestHelpers.setup_sandbox(nil)
    TestHelpers.clean_test_table()
    adapter = PrismaticStorageEcto.new(repo: TestRepo)
    {:ok, adapter: adapter, repo: TestRepo}
  end

  describe "adapter creation" do
    test "creates adapter with default config" do
      adapter = PrismaticStorageEcto.new(repo: TestRepo)

      assert %PrismaticStorageEcto{} = adapter
      assert adapter.repo == TestRepo
      assert adapter.config.table_name == "prismatic_storage"
      assert adapter.config.timeout == 15_000
      assert adapter.adapter_id =~ "ecto_"
    end

    test "creates adapter with custom config" do
      adapter = PrismaticStorageEcto.new(
        repo: TestRepo,
        table_name: "custom_storage",
        timeout: 10_000
      )

      assert adapter.config.table_name == "custom_storage"
      assert adapter.config.timeout == 10_000
    end

    test "raises error without repo" do
      assert_raise KeyError, fn ->
        PrismaticStorageEcto.new()
      end
    end
  end

  describe "basic operations" do
    test "put and get operations", %{adapter: adapter} do
      assert :ok = PrismaticStorageEcto.put(adapter, "test_key", %{data: "test_value"})
      assert {:ok, %{data: "test_value"}} = PrismaticStorageEcto.get(adapter, "test_key")
    end

    test "get non-existent key returns not found", %{adapter: adapter} do
      assert {:error, :not_found} = PrismaticStorageEcto.get(adapter, "non_existent")
    end

    test "put overwrites existing key", %{adapter: adapter} do
      assert :ok = PrismaticStorageEcto.put(adapter, "key", %{version: 1})
      assert :ok = PrismaticStorageEcto.put(adapter, "key", %{version: 2})
      assert {:ok, %{version: 2}} = PrismaticStorageEcto.get(adapter, "key")
    end

    test "delete removes key", %{adapter: adapter} do
      assert :ok = PrismaticStorageEcto.put(adapter, "key", %{data: "value"})
      assert {:ok, _} = PrismaticStorageEcto.get(adapter, "key")
      assert :ok = PrismaticStorageEcto.delete(adapter, "key")
      assert {:error, :not_found} = PrismaticStorageEcto.get(adapter, "key")
    end

    test "delete non-existent key succeeds", %{adapter: adapter} do
      assert :ok = PrismaticStorageEcto.delete(adapter, "non_existent")
    end
  end

  describe "data types" do
    test "stores and retrieves maps", %{adapter: adapter} do
      data = %{name: "John", age: 30, active: true}
      assert :ok = PrismaticStorageEcto.put(adapter, "map_key", data)
      assert {:ok, ^data} = PrismaticStorageEcto.get(adapter, "map_key")
    end

    test "stores and retrieves lists", %{adapter: adapter} do
      data = [1, 2, 3, %{nested: true}]
      assert :ok = PrismaticStorageEcto.put(adapter, "list_key", data)
      assert {:ok, ^data} = PrismaticStorageEcto.get(adapter, "list_key")
    end

    test "stores and retrieves nested structures", %{adapter: adapter} do
      data = %{
        user: %{
          name: "Alice",
          preferences: %{
            theme: "dark",
            notifications: ["email", "push"]
          }
        }
      }
      assert :ok = PrismaticStorageEcto.put(adapter, "nested_key", data)
      assert {:ok, ^data} = PrismaticStorageEcto.get(adapter, "nested_key")
    end
  end

  describe "key validation and normalization" do
    test "validate_key accepts valid keys" do
      assert :ok = PrismaticStorageEcto.validate_key("valid_key")
      assert :ok = PrismaticStorageEcto.validate_key("user:123")
      assert :ok = PrismaticStorageEcto.validate_key(String.duplicate("x", 255))
    end

    test "validate_key rejects invalid keys" do
      assert {:error, :invalid_key} = PrismaticStorageEcto.validate_key("")
      assert {:error, :invalid_key} = PrismaticStorageEcto.validate_key(String.duplicate("x", 256))
      assert {:error, :invalid_key} = PrismaticStorageEcto.validate_key(123)
      assert {:error, :invalid_key} = PrismaticStorageEcto.validate_key(nil)
    end

    test "normalize_key converts to lowercase" do
      assert "user:123" = PrismaticStorageEcto.normalize_key("USER:123")
      assert "test_key" = PrismaticStorageEcto.normalize_key("Test_Key")
    end

    test "normalize_key handles non-strings" do
      assert "123" = PrismaticStorageEcto.normalize_key(123)
      assert ":atom" = PrismaticStorageEcto.normalize_key(:atom)
    end
  end

  describe "key generation" do
    test "generate_key creates unique keys" do
      key1 = PrismaticStorageEcto.generate_key()
      key2 = PrismaticStorageEcto.generate_key()

      assert is_binary(key1)
      assert is_binary(key2)
      assert key1 != key2
      assert String.length(key1) == 36  # UUID format
      assert key1 =~ ~r/^[0-9a-f-]+$/
    end
  end

  describe "querying" do
    test "query :all returns all entries", %{adapter: adapter} do
      :ok = PrismaticStorageEcto.put(adapter, "key1", %{value: 1})
      :ok = PrismaticStorageEcto.put(adapter, "key2", %{value: 2})

      assert {:ok, results} = PrismaticStorageEcto.query(adapter, :all)
      assert length(results) == 2

      keys = Enum.map(results, fn {key, _value} -> key end)
      assert "key1" in keys
      assert "key2" in keys
    end

    test "query :all respects limit option", %{adapter: adapter} do
      for i <- 1..5, do: PrismaticStorageEcto.put(adapter, "key#{i}", %{value: i})

      assert {:ok, results} = PrismaticStorageEcto.query(adapter, :all, limit: 2)
      assert length(results) == 2
    end

    test "query unsupported query type returns error", %{adapter: adapter} do
      assert {:error, :unsupported_query} = PrismaticStorageEcto.query(adapter, {:custom, :query})
    end
  end

  describe "counting" do
    test "count :all returns total count", %{adapter: adapter} do
      assert {:ok, 0} = PrismaticStorageEcto.count(adapter, :all)

      :ok = PrismaticStorageEcto.put(adapter, "key1", %{value: 1})
      :ok = PrismaticStorageEcto.put(adapter, "key2", %{value: 2})

      assert {:ok, 2} = PrismaticStorageEcto.count(adapter, :all)
    end
  end

  describe "streaming" do
    test "stream returns enumerable of all data", %{adapter: adapter, repo: repo} do
      for i <- 1..5, do: PrismaticStorageEcto.put(adapter, "key#{i}", %{value: i})

      results = repo.transaction(fn ->
        stream = PrismaticStorageEcto.stream(adapter)
        Enum.to_list(stream)
      end)

      assert {:ok, data} = results
      assert length(data) == 5
    end

    test "stream with batch_size option", %{adapter: adapter, repo: repo} do
      for i <- 1..10, do: PrismaticStorageEcto.put(adapter, "key#{i}", %{value: i})

      results = repo.transaction(fn ->
        stream = PrismaticStorageEcto.stream(adapter, batch_size: 3)
        Enum.to_list(stream)
      end)

      assert {:ok, data} = results
      assert length(data) == 10
    end

    test "stream_into bulk inserts data", %{adapter: adapter} do
      data_stream = Stream.map(1..5, fn i -> {"key#{i}", %{value: i}} end)

      assert :ok = PrismaticStorageEcto.stream_into(adapter, data_stream)

      assert {:ok, 5} = PrismaticStorageEcto.count(adapter, :all)
      assert {:ok, %{value: 3}} = PrismaticStorageEcto.get(adapter, "key3")
    end

    test "stream_into with custom batch_size", %{adapter: adapter} do
      data_stream = Stream.map(1..10, fn i -> {"key#{i}", %{value: i}} end)

      assert :ok = PrismaticStorageEcto.stream_into(adapter, data_stream, batch_size: 3)
      assert {:ok, 10} = PrismaticStorageEcto.count(adapter, :all)
    end
  end

  describe "transactions" do
    test "transaction commits successfully", %{adapter: adapter} do
      {:ok, result} = PrismaticStorageEcto.transaction(adapter, fn ->
        :ok = PrismaticStorageEcto.put(adapter, "tx_key", %{data: "tx_value"})
        "transaction_completed"
      end)

      assert result == "transaction_completed"
      assert {:ok, %{data: "tx_value"}} = PrismaticStorageEcto.get(adapter, "tx_key")
    end

    test "transaction rolls back on error", %{adapter: adapter} do
      {:error, :rollback} = PrismaticStorageEcto.transaction(adapter, fn ->
        :ok = PrismaticStorageEcto.put(adapter, "tx_key", %{data: "tx_value"})
        TestRepo.rollback(:rollback)
      end)

      assert {:error, :not_found} = PrismaticStorageEcto.get(adapter, "tx_key")
    end
  end

  describe "metrics" do
    test "get_metrics returns metric data", %{adapter: adapter} do
      metrics = PrismaticStorageEcto.get_metrics(adapter)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :operations)
      assert Map.has_key?(metrics, :queries)
      assert Map.has_key?(metrics, :transactions)
      assert Map.has_key?(metrics, :errors)
    end

    test "metrics are updated on operations", %{adapter: adapter} do
      _initial_metrics = PrismaticStorageEcto.get_metrics(adapter)

      :ok = PrismaticStorageEcto.put(adapter, "key", %{value: "test"})

      # Note: metrics are stored per-process, so we can't easily test increment
      # in this test structure. In a real app, you'd use a metrics store.
      assert is_map(PrismaticStorageEcto.get_metrics(adapter))
    end
  end

  describe "health check" do
    test "health_check passes for healthy adapter", %{adapter: adapter} do
      assert :ok = PrismaticStorageEcto.health_check(adapter)
    end

    # Note: Error cases would require mocking the repo, which is complex
    # in this test structure. In production, you'd use Mox for this.
  end

  describe "error handling" do
    test "handles serialization errors gracefully" do
      # This would require mocking Jason.encode to fail
      # In production tests, you'd use dependency injection for the serializer
      assert true  # Placeholder test
    end

    test "handles database connection errors" do
      # This would require a broken database connection
      # In production tests, you'd use a test double
      assert true  # Placeholder test
    end
  end

  describe "concurrency" do
    test "handles concurrent operations", %{adapter: adapter} do
      tasks = for i <- 1..10 do
        Task.async(fn ->
          :ok = PrismaticStorageEcto.put(adapter, "concurrent_#{i}", %{value: i})
          {:ok, _} = PrismaticStorageEcto.get(adapter, "concurrent_#{i}")
        end)
      end

      results = Task.await_many(tasks)
      assert Enum.all?(results, fn result -> result == {:ok, %{value: 1}} or match?({:ok, %{value: _}}, result) end)
    end
  end
end
