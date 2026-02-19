defmodule PrismaticTracking.Storage.ManagerTest do
  @moduledoc """
  Comprehensive tests for PrismaticTracking.Storage.Manager.

  Tests TTL-based storage, secondary indexing, batch operations,
  data retention cleanup, and statistics.
  """

  use ExUnit.Case, async: false

  alias PrismaticTracking.Storage.Manager

  setup do
    # Clean up storage between tests
    Manager.clear_all()
    :ok
  end

  describe "store/3 and retrieve/1" do
    test "stores and retrieves a simple value" do
      assert :ok = Manager.store(:test_key, "test_value")
      assert {:ok, "test_value"} = Manager.retrieve(:test_key)
    end

    test "stores and retrieves complex data structures" do
      data = %{
        session_id: "abc123",
        trackers: ["google", "facebook"],
        score: 85.5,
        nested: %{deep: true}
      }

      assert :ok = Manager.store(:complex_key, data)
      assert {:ok, ^data} = Manager.retrieve(:complex_key)
    end

    test "overwrites existing key with new value" do
      Manager.store(:overwrite_key, "original")
      Manager.store(:overwrite_key, "updated")

      assert {:ok, "updated"} = Manager.retrieve(:overwrite_key)
    end

    test "returns {:error, :not_found} for missing key" do
      assert {:error, :not_found} = Manager.retrieve(:nonexistent_key)
    end

    test "stores with custom TTL" do
      assert :ok = Manager.store(:ttl_key, "value", ttl: 1_000_000)
      assert {:ok, "value"} = Manager.retrieve(:ttl_key)
    end

    test "stores with type tag" do
      assert :ok = Manager.store(:typed_key, "value", type: :session)
      assert {:ok, "value"} = Manager.retrieve(:typed_key)
    end

    test "stores with metadata" do
      assert :ok = Manager.store(:meta_key, "value", metadata: %{source: "test"})
      assert {:ok, "value"} = Manager.retrieve(:meta_key)
    end

    test "supports tuple keys" do
      Manager.store({:session, "abc"}, %{data: 1})
      assert {:ok, %{data: 1}} = Manager.retrieve({:session, "abc"})
    end
  end

  describe "delete/1" do
    test "deletes an existing key" do
      Manager.store(:delete_me, "value")
      assert {:ok, "value"} = Manager.retrieve(:delete_me)

      assert :ok = Manager.delete(:delete_me)
      assert {:error, :not_found} = Manager.retrieve(:delete_me)
    end

    test "deleting non-existent key succeeds silently" do
      assert :ok = Manager.delete(:never_existed)
    end
  end

  describe "exists?/1" do
    test "returns true for existing key" do
      Manager.store(:exists_key, "value")
      assert Manager.exists?(:exists_key) == true
    end

    test "returns false for non-existing key" do
      assert Manager.exists?(:not_here) == false
    end
  end

  describe "update/2" do
    test "updates existing key value" do
      Manager.store(:update_key, "original")
      assert :ok = Manager.update(:update_key, "updated")
      assert {:ok, "updated"} = Manager.retrieve(:update_key)
    end

    test "returns error for non-existing key" do
      assert {:error, :not_found} = Manager.update(:no_key, "value")
    end
  end

  describe "query_by_type/1" do
    test "returns records matching type" do
      Manager.store(:s1, %{id: 1}, type: :session)
      Manager.store(:s2, %{id: 2}, type: :session)
      Manager.store(:a1, %{id: 3}, type: :analytics)

      {:ok, results} = Manager.query_by_type(:session)
      assert length(results) == 2

      ids = Enum.map(results, fn {_key, val} -> val.id end) |> Enum.sort()
      assert ids == [1, 2]
    end

    test "returns empty list for non-existing type" do
      {:ok, results} = Manager.query_by_type(:nonexistent_type)
      assert results == []
    end
  end

  describe "store_batch/1 and retrieve_batch/1" do
    test "stores multiple entries at once" do
      entries = [
        {:b1, "value1"},
        {:b2, "value2"},
        {:b3, "value3", [type: :batch]}
      ]

      assert :ok = Manager.store_batch(entries)

      assert {:ok, "value1"} = Manager.retrieve(:b1)
      assert {:ok, "value2"} = Manager.retrieve(:b2)
      assert {:ok, "value3"} = Manager.retrieve(:b3)
    end

    test "retrieves multiple keys at once" do
      Manager.store(:rb1, "val1")
      Manager.store(:rb2, "val2")

      {:ok, results} = Manager.retrieve_batch([:rb1, :rb2, :rb_missing])

      assert Map.get(results, :rb1) == "val1"
      assert Map.get(results, :rb2) == "val2"
      refute Map.has_key?(results, :rb_missing)
    end
  end

  describe "get_stats/0" do
    test "returns storage statistics" do
      Manager.store(:stat1, "a")
      Manager.store(:stat2, "b")

      {:ok, stats} = Manager.get_stats()

      assert stats.records_count >= 2
      assert stats.records_stored_total >= 2
      assert stats.memory_bytes > 0
      assert stats.uptime_seconds >= 0
      assert stats.started_at != nil
    end
  end

  describe "force_cleanup/0" do
    test "removes expired records" do
      # Store with very short TTL
      Manager.store(:expires_soon, "value", ttl: 1)
      # Wait for expiration
      Process.sleep(10)

      {:ok, cleaned} = Manager.force_cleanup()

      assert cleaned >= 1
      assert {:error, _} = Manager.retrieve(:expires_soon)
    end
  end

  describe "clear_all/0" do
    test "removes all stored data" do
      Manager.store(:clear1, "a")
      Manager.store(:clear2, "b")

      assert :ok = Manager.clear_all()

      assert {:error, :not_found} = Manager.retrieve(:clear1)
      assert {:error, :not_found} = Manager.retrieve(:clear2)
    end
  end

  describe "TTL expiration" do
    test "expired records return :expired on retrieve" do
      Manager.store(:ttl_test, "value", ttl: 1)
      Process.sleep(10)

      # GenServer retrieve handles expiration
      result = Manager.retrieve(:ttl_test)
      assert result in [{:error, :expired}, {:error, :not_found}]
    end
  end

  describe "max_records/0" do
    test "returns the configured maximum records limit" do
      assert Manager.max_records() == 100_000
    end
  end

  describe "export/0 and import_records/1" do
    test "exports all non-expired records" do
      Manager.store(:exp1, "val1", type: :session, metadata: %{source: "test"})
      Manager.store(:exp2, "val2", type: :analytics)

      {:ok, exported} = Manager.export()
      assert length(exported) == 2

      keys = Enum.map(exported, & &1.key) |> Enum.sort()
      assert keys == [:exp1, :exp2]
    end

    test "round-trips through export and import" do
      Manager.store(:rt1, "round_trip_1", type: :session)
      Manager.store(:rt2, "round_trip_2", type: :analytics)

      {:ok, exported} = Manager.export()
      Manager.clear_all()

      assert {:error, :not_found} = Manager.retrieve(:rt1)

      {:ok, count} = Manager.import_records(exported)
      assert count == 2

      assert {:ok, "round_trip_1"} = Manager.retrieve(:rt1)
      assert {:ok, "round_trip_2"} = Manager.retrieve(:rt2)
    end
  end

  describe "flush/0" do
    test "forces persistence without error" do
      Manager.store(:flush_key, "value")
      assert :ok = Manager.flush()
    end
  end

  describe "type index consistency" do
    test "overwriting key with different type updates index" do
      Manager.store(:typed, "v1", type: :session)
      {:ok, sessions} = Manager.query_by_type(:session)
      assert length(sessions) == 1

      # Overwrite with different type
      Manager.store(:typed, "v2", type: :analytics)

      {:ok, sessions} = Manager.query_by_type(:session)
      assert sessions == []

      {:ok, analytics} = Manager.query_by_type(:analytics)
      assert length(analytics) == 1
    end

    test "deleting typed record removes from index" do
      Manager.store(:del_typed, "v", type: :session)
      {:ok, results} = Manager.query_by_type(:session)
      assert length(results) == 1

      Manager.delete(:del_typed)
      {:ok, results} = Manager.query_by_type(:session)
      assert results == []
    end
  end

  describe "update with expired record" do
    test "returns not_found for expired key on update" do
      Manager.store(:exp_update, "value", ttl: 1)
      Process.sleep(10)

      assert {:error, :not_found} = Manager.update(:exp_update, "new")
    end
  end

  describe "concurrent access" do
    test "handles concurrent stores without crashes" do
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            key = :"concurrent_#{i}"
            Manager.store(key, "value_#{i}", type: :concurrent)
          end)
        end

      results = Task.await_many(tasks, 5_000)
      assert Enum.all?(results, &(&1 == :ok))

      {:ok, concurrent} = Manager.query_by_type(:concurrent)
      assert length(concurrent) == 50
    end
  end

  describe "persistence recovery" do
    test "stats report persistence status" do
      {:ok, stats} = Manager.get_stats()
      # Persistence may or may not be enabled depending on test environment
      assert is_boolean(stats.persistence_enabled)
    end
  end
end
