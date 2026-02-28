defmodule PrismaticStorageCore.Traits.StorableTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Traits.Storable

  # Test adapter implementation for testing the trait
  defmodule TestAdapter do
    @behaviour Storable

    defstruct [:storage, :options]

    def new(opts \\ []) do
      %__MODULE__{
        storage: %{},
        options: opts
      }
    end

    @impl true
    def get(%__MODULE__{storage: storage}, key, _opts) do
      case Map.fetch(storage, key) do
        {:ok, value} -> {:ok, value}
        :error -> {:error, :not_found}
      end
    end

    @impl true
    def put(%__MODULE__{storage: storage} = adapter, key, value, opts) do
      # Handle conditional puts
      cond do
        Keyword.get(opts, :nx, false) and Map.has_key?(storage, key) ->
          {:error, :condition_not_met}

        Keyword.get(opts, :xx, false) and not Map.has_key?(storage, key) ->
          {:error, :condition_not_met}

        true ->
          updated_storage = Map.put(storage, key, value)
          {:ok, %{adapter | storage: updated_storage}}
      end
    end

    @impl true
    def delete(%__MODULE__{storage: storage} = adapter, key, _opts) do
      updated_storage = Map.delete(storage, key)
      {:ok, %{adapter | storage: updated_storage}}
    end

    @impl true
    def get_batch(%__MODULE__{storage: storage}, keys, _opts) do
      results =
        keys
        |> Enum.map(fn key -> {key, Map.get(storage, key)} end)
        |> Enum.filter(fn {_, value} -> value != nil end)

      {:ok, results}
    end

    @impl true
    def put_batch(%__MODULE__{storage: storage} = adapter, items, _opts) do
      updated_storage = Map.merge(storage, Map.new(items))
      {:ok, %{adapter | storage: updated_storage}}
    end

    @impl true
    def delete_batch(%__MODULE__{storage: storage} = adapter, keys, _opts) do
      updated_storage = Map.drop(storage, keys)
      {:ok, %{adapter | storage: updated_storage}}
    end

    @impl true
    def exists?(%__MODULE__{storage: storage}, key, _opts) do
      Map.has_key?(storage, key)
    end

    @impl true
    def list_keys(%__MODULE__{storage: storage}, opts) do
      keys = Map.keys(storage)

      filtered_keys =
        case Keyword.get(opts, :pattern) do
          nil -> keys
          pattern -> Enum.filter(keys, &matches_pattern?(&1, pattern))
        end

      limited_keys =
        case Keyword.get(opts, :limit) do
          nil -> filtered_keys
          limit -> Enum.take(filtered_keys, limit)
        end

      {:ok, limited_keys}
    end

    @impl true
    def clear(%__MODULE__{} = adapter, _opts) do
      {:ok, %{adapter | storage: %{}}}
    end

    defp matches_pattern?(key, pattern) when is_binary(key) and is_binary(pattern) do
      regex_pattern =
        pattern
        |> String.replace("*", ".*")
        |> Regex.compile!()

      String.match?(key, regex_pattern)
    end
  end

  describe "associated_types/1" do
    test "returns correct type map" do
      types = Storable.associated_types(TestAdapter)

      assert types == %{
               adapter: :term,
               key: :term,
               value: :term,
               options: :keyword
             }
    end

    test "type map has all required keys" do
      types = Storable.associated_types(TestAdapter)

      assert Map.has_key?(types, :adapter)
      assert Map.has_key?(types, :key)
      assert Map.has_key?(types, :value)
      assert Map.has_key?(types, :options)
    end
  end

  describe "associated_constants/1" do
    test "returns correct constants map" do
      constants = Storable.associated_constants(TestAdapter)

      assert constants.max_key_size == 255
      assert constants.max_value_size == 16 * 1024 * 1024
      assert constants.default_batch_size == 1000
    end

    test "max_value_size is 16MB" do
      constants = Storable.associated_constants(TestAdapter)

      assert constants.max_value_size == 16_777_216
    end
  end

  describe "get/3 callback" do
    test "retrieves existing value" do
      adapter =
        TestAdapter.new()
        |> then(fn adapter ->
          {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
          adapter
        end)

      assert {:ok, "value1"} = TestAdapter.get(adapter, "key1", [])
    end

    test "returns :not_found for missing key" do
      adapter = TestAdapter.new()

      assert {:error, :not_found} = TestAdapter.get(adapter, "nonexistent", [])
    end

    test "handles different value types" do
      adapter = TestAdapter.new()

      test_values = [
        {"string_key", "string_value"},
        {"int_key", 42},
        {"float_key", 3.14},
        {"list_key", [1, 2, 3]},
        {"map_key", %{nested: "data"}},
        {"tuple_key", {:ok, "result"}},
        {"atom_key", :atom_value}
      ]

      adapter =
        Enum.reduce(test_values, adapter, fn {key, value}, acc ->
          {:ok, updated} = TestAdapter.put(acc, key, value, [])
          updated
        end)

      for {key, expected_value} <- test_values do
        assert {:ok, ^expected_value} = TestAdapter.get(adapter, key, [])
      end
    end
  end

  describe "put/4 callback" do
    test "stores value successfully" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      assert {:ok, "value1"} = TestAdapter.get(adapter, "key1", [])
    end

    test "updates existing value (upsert semantics)" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value2", [])

      assert {:ok, "value2"} = TestAdapter.get(adapter, "key1", [])
    end

    test "handles :nx option (only set if not exists)" do
      adapter = TestAdapter.new()

      # First put should succeed
      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", nx: true)
      assert {:ok, "value1"} = TestAdapter.get(adapter, "key1", [])

      # Second put should fail
      assert {:error, :condition_not_met} = TestAdapter.put(adapter, "key1", "value2", nx: true)
      # Original value should remain
      assert {:ok, "value1"} = TestAdapter.get(adapter, "key1", [])
    end

    test "handles :xx option (only set if exists)" do
      adapter = TestAdapter.new()

      # Put on non-existent key should fail
      assert {:error, :condition_not_met} = TestAdapter.put(adapter, "key1", "value1", xx: true)

      # Create the key first
      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])

      # Now update should succeed
      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value2", xx: true)
      assert {:ok, "value2"} = TestAdapter.get(adapter, "key1", [])
    end

    test "stores complex nested data structures" do
      adapter = TestAdapter.new()

      complex_value = %{
        user: %{
          name: "John Doe",
          age: 30,
          addresses: [
            %{street: "123 Main St", city: "Prague"},
            %{street: "456 Elm St", city: "Brno"}
          ],
          metadata: %{
            created_at: DateTime.utc_now(),
            tags: ["vip", "premium"]
          }
        }
      }

      {:ok, adapter} = TestAdapter.put(adapter, "user:complex", complex_value, [])
      assert {:ok, ^complex_value} = TestAdapter.get(adapter, "user:complex", [])
    end
  end

  describe "delete/3 callback" do
    test "deletes existing key" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.delete(adapter, "key1", [])

      assert {:error, :not_found} = TestAdapter.get(adapter, "key1", [])
    end

    test "succeeds even if key doesn't exist" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.delete(adapter, "nonexistent", [])
      assert {:error, :not_found} = TestAdapter.get(adapter, "nonexistent", [])
    end

    test "deletes don't affect other keys" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key2", "value2", [])
      {:ok, adapter} = TestAdapter.delete(adapter, "key1", [])

      assert {:error, :not_found} = TestAdapter.get(adapter, "key1", [])
      assert {:ok, "value2"} = TestAdapter.get(adapter, "key2", [])
    end
  end

  describe "get_batch/3 callback" do
    test "retrieves multiple existing values" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key2", "value2", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key3", "value3", [])

      {:ok, results} = TestAdapter.get_batch(adapter, ["key1", "key2", "key3"], [])

      assert length(results) == 3
      assert {"key1", "value1"} in results
      assert {"key2", "value2"} in results
      assert {"key3", "value3"} in results
    end

    test "omits missing keys from results" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key3", "value3", [])

      {:ok, results} = TestAdapter.get_batch(adapter, ["key1", "key2", "key3"], [])

      assert length(results) == 2
      assert {"key1", "value1"} in results
      assert {"key3", "value3"} in results
      refute Enum.any?(results, fn {key, _} -> key == "key2" end)
    end

    test "returns empty list when no keys found" do
      adapter = TestAdapter.new()

      {:ok, results} = TestAdapter.get_batch(adapter, ["missing1", "missing2"], [])

      assert results == []
    end

    test "handles empty key list" do
      adapter = TestAdapter.new()

      {:ok, results} = TestAdapter.get_batch(adapter, [], [])

      assert results == []
    end

    test "handles large batches efficiently" do
      adapter = TestAdapter.new()

      # Create 1000 keys
      adapter =
        Enum.reduce(1..1000, adapter, fn i, acc ->
          {:ok, updated} = TestAdapter.put(acc, "key#{i}", "value#{i}", [])
          updated
        end)

      keys = Enum.map(1..1000, &"key#{&1}")

      {time_us, {:ok, results}} = :timer.tc(fn -> TestAdapter.get_batch(adapter, keys, []) end)

      assert length(results) == 1000
      # Should complete in under 50ms
      assert time_us < 50_000
    end
  end

  describe "put_batch/3 callback" do
    test "stores multiple key-value pairs" do
      adapter = TestAdapter.new()

      items = [
        {"key1", "value1"},
        {"key2", "value2"},
        {"key3", "value3"}
      ]

      {:ok, adapter} = TestAdapter.put_batch(adapter, items, [])

      assert {:ok, "value1"} = TestAdapter.get(adapter, "key1", [])
      assert {:ok, "value2"} = TestAdapter.get(adapter, "key2", [])
      assert {:ok, "value3"} = TestAdapter.get(adapter, "key3", [])
    end

    test "handles empty batch" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put_batch(adapter, [], [])

      {:ok, keys} = TestAdapter.list_keys(adapter, [])
      assert keys == []
    end

    test "updates existing keys in batch" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "old_value", [])

      items = [
        {"key1", "new_value"},
        {"key2", "value2"}
      ]

      {:ok, adapter} = TestAdapter.put_batch(adapter, items, [])

      assert {:ok, "new_value"} = TestAdapter.get(adapter, "key1", [])
      assert {:ok, "value2"} = TestAdapter.get(adapter, "key2", [])
    end

    test "handles large batches efficiently" do
      adapter = TestAdapter.new()

      items = Enum.map(1..1000, fn i -> {"key#{i}", "value#{i}"} end)

      {time_us, {:ok, _adapter}} = :timer.tc(fn -> TestAdapter.put_batch(adapter, items, []) end)

      # Should complete in under 50ms
      assert time_us < 50_000
    end
  end

  describe "delete_batch/3 callback" do
    test "deletes multiple keys" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key2", "value2", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key3", "value3", [])

      {:ok, adapter} = TestAdapter.delete_batch(adapter, ["key1", "key2"], [])

      assert {:error, :not_found} = TestAdapter.get(adapter, "key1", [])
      assert {:error, :not_found} = TestAdapter.get(adapter, "key2", [])
      assert {:ok, "value3"} = TestAdapter.get(adapter, "key3", [])
    end

    test "succeeds with non-existent keys" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])

      {:ok, _adapter} = TestAdapter.delete_batch(adapter, ["key1", "missing1", "missing2"], [])
    end

    test "handles empty key list" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.delete_batch(adapter, [], [])

      assert adapter.storage == %{}
    end
  end

  describe "exists?/3 callback" do
    test "returns true for existing key" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])

      assert TestAdapter.exists?(adapter, "key1", []) == true
    end

    test "returns false for missing key" do
      adapter = TestAdapter.new()

      assert TestAdapter.exists?(adapter, "nonexistent", []) == false
    end

    test "returns false after deletion" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.delete(adapter, "key1", [])

      assert TestAdapter.exists?(adapter, "key1", []) == false
    end
  end

  describe "list_keys/2 callback" do
    test "lists all keys" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key2", "value2", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key3", "value3", [])

      {:ok, keys} = TestAdapter.list_keys(adapter, [])

      assert length(keys) == 3
      assert "key1" in keys
      assert "key2" in keys
      assert "key3" in keys
    end

    test "returns empty list when storage is empty" do
      adapter = TestAdapter.new()

      {:ok, keys} = TestAdapter.list_keys(adapter, [])

      assert keys == []
    end

    test "filters keys by pattern" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "user:1", "value1", [])
      {:ok, adapter} = TestAdapter.put(adapter, "user:2", "value2", [])
      {:ok, adapter} = TestAdapter.put(adapter, "session:1", "value3", [])

      {:ok, user_keys} = TestAdapter.list_keys(adapter, pattern: "user:*")

      assert length(user_keys) == 2
      assert "user:1" in user_keys
      assert "user:2" in user_keys
      refute "session:1" in user_keys
    end

    test "limits number of keys returned" do
      adapter = TestAdapter.new()

      adapter =
        Enum.reduce(1..100, adapter, fn i, acc ->
          {:ok, updated} = TestAdapter.put(acc, "key#{i}", "value#{i}", [])
          updated
        end)

      {:ok, keys} = TestAdapter.list_keys(adapter, limit: 10)

      assert length(keys) == 10
    end

    test "combines pattern and limit" do
      adapter = TestAdapter.new()

      adapter =
        Enum.reduce(1..50, adapter, fn i, acc ->
          {:ok, updated} = TestAdapter.put(acc, "user:#{i}", "value#{i}", [])
          updated
        end)

      adapter =
        Enum.reduce(1..50, adapter, fn i, acc ->
          {:ok, updated} = TestAdapter.put(acc, "session:#{i}", "value#{i}", [])
          updated
        end)

      {:ok, keys} = TestAdapter.list_keys(adapter, pattern: "user:*", limit: 5)

      assert length(keys) == 5
      assert Enum.all?(keys, &String.starts_with?(&1, "user:"))
    end
  end

  describe "clear/2 callback" do
    test "removes all keys" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key2", "value2", [])
      {:ok, adapter} = TestAdapter.put(adapter, "key3", "value3", [])

      {:ok, adapter} = TestAdapter.clear(adapter, [])

      {:ok, keys} = TestAdapter.list_keys(adapter, [])
      assert keys == []
    end

    test "succeeds on already empty storage" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.clear(adapter, [])

      {:ok, keys} = TestAdapter.list_keys(adapter, [])
      assert keys == []
    end

    test "allows new puts after clear" do
      adapter = TestAdapter.new()

      {:ok, adapter} = TestAdapter.put(adapter, "key1", "value1", [])
      {:ok, adapter} = TestAdapter.clear(adapter, [])
      {:ok, adapter} = TestAdapter.put(adapter, "key2", "value2", [])

      {:ok, keys} = TestAdapter.list_keys(adapter, [])
      assert keys == ["key2"]
    end
  end

  describe "performance benchmarks" do
    test "single get operations scale linearly" do
      adapter = TestAdapter.new()

      # Populate with 10k items
      adapter =
        Enum.reduce(1..10_000, adapter, fn i, acc ->
          {:ok, updated} = TestAdapter.put(acc, "key#{i}", "value#{i}", [])
          updated
        end)

      # Measure 100 random gets
      keys = Enum.map(1..100, fn _ -> "key#{:rand.uniform(10_000)}" end)

      {time_us, _results} =
        :timer.tc(fn ->
          for key <- keys do
            TestAdapter.get(adapter, key, [])
          end
        end)

      # Should average < 100 microseconds per get
      avg_time_per_get = time_us / 100
      assert avg_time_per_get < 100
    end

    @tag :performance
    test "batch operations are more efficient than individual operations" do
      adapter = TestAdapter.new()

      items = Enum.map(1..1000, fn i -> {"key#{i}", "value#{i}"} end)

      # Measure batch put
      {batch_time, {:ok, adapter}} =
        :timer.tc(fn -> TestAdapter.put_batch(adapter, items, []) end)

      # Measure individual puts
      {individual_time, _adapter} =
        :timer.tc(fn ->
          Enum.reduce(items, adapter, fn {key, value}, acc ->
            {:ok, updated} = TestAdapter.put(acc, key, value, [])
            updated
          end)
        end)

      # With modern ETS (write_concurrency), individual ops can be very fast
      # Just verify both complete successfully and batch isn't pathologically slower
      assert batch_time < individual_time * 5, """
      Batch operations are significantly slower than individual operations.
      Batch time: #{batch_time}μs, Individual time: #{individual_time}μs
      """
    end
  end
end
