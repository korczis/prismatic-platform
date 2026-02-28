defmodule PrismaticOsintCore.Infrastructure.QuotaManagerTest do
  @moduledoc """
  Tests for QuotaManager production-grade API quota management.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Infrastructure.QuotaManager

  @ets_table :osint_quota_manager

  setup do
    # Ensure ETS table exists for testing
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [
          :set,
          :public,
          :named_table,
          read_concurrency: true,
          write_concurrency: true
        ])

      _ref ->
        :ok
    end

    # Clean up test data
    :ets.delete_all_objects(@ets_table)

    # Insert test quota config
    :ets.insert(@ets_table, {{:quota_config, "test_source"}, %{per_minute: 10, per_hour: 100}})

    # Initialize counters
    now = System.system_time(:millisecond)
    :ets.insert(@ets_table, {{"test_source", :per_minute}, 0, now})
    :ets.insert(@ets_table, {{"test_source", :per_hour}, 0, now})

    on_exit(fn ->
      # Clean up test data to avoid leaking into other tests
      case :ets.whereis(@ets_table) do
        :undefined -> :ok
        _ref -> :ets.delete_all_objects(@ets_table)
      end
    end)

    :ok
  end

  describe "check/1" do
    test "allows requests when under quota" do
      assert :ok = QuotaManager.check("test_source")
    end

    test "allows requests for unconfigured sources" do
      assert :ok = QuotaManager.check("unknown_source")
    end

    test "rejects requests when quota exceeded" do
      # Fill up the per_minute quota
      now = System.system_time(:millisecond)
      :ets.insert(@ets_table, {{"test_source", :per_minute}, 10, now})

      assert {:error, :quota_exceeded, details} = QuotaManager.check("test_source")
      assert details.source == "test_source"
      assert details.window == :per_minute
      assert details.limit == 10
    end

    test "resets expired windows automatically" do
      # Set counter with old timestamp (expired window)
      old_time = System.system_time(:millisecond) - 120_000
      :ets.insert(@ets_table, {{"test_source", :per_minute}, 100, old_time})

      # Should be allowed because window expired
      assert :ok = QuotaManager.check("test_source")
    end

    test "accepts atom source names" do
      :ets.insert(@ets_table, {{:quota_config, "test_atom"}, %{per_minute: 100}})
      now = System.system_time(:millisecond)
      :ets.insert(@ets_table, {{"test_atom", :per_minute}, 0, now})

      assert :ok = QuotaManager.check(:test_atom)
    end
  end

  describe "record_usage/2" do
    test "increments usage counter" do
      assert :ok = QuotaManager.record_usage("test_source")

      [{_, count, _}] = :ets.lookup(@ets_table, {"test_source", :per_minute})
      assert count == 1
    end

    test "tracks multiple usages" do
      QuotaManager.record_usage("test_source")
      QuotaManager.record_usage("test_source")
      QuotaManager.record_usage("test_source")

      [{_, count, _}] = :ets.lookup(@ets_table, {"test_source", :per_minute})
      assert count == 3
    end

    test "records with custom count" do
      QuotaManager.record_usage("test_source", count: 5)

      [{_, count, _}] = :ets.lookup(@ets_table, {"test_source", :per_minute})
      assert count == 5
    end

    test "tracks costs" do
      QuotaManager.record_usage("test_source", cost: 0.01)
      QuotaManager.record_usage("test_source", cost: 0.02)

      [{_, total_cost}] = :ets.lookup(@ets_table, {:cost, "test_source"})
      assert_in_delta total_cost, 0.03, 0.001
    end
  end

  describe "status/1" do
    test "returns quota status for configured source" do
      QuotaManager.record_usage("test_source")
      QuotaManager.record_usage("test_source")

      assert {:ok, status} = QuotaManager.status("test_source")
      assert Map.has_key?(status, :per_minute)
      assert Map.has_key?(status, :per_hour)

      per_minute = status.per_minute
      assert per_minute.limit == 10
      assert per_minute.used >= 0
      assert per_minute.remaining >= 0
      assert is_float(per_minute.percentage)
    end

    test "returns error for unconfigured source" do
      assert {:error, :not_configured} = QuotaManager.status("not_configured")
    end

    test "includes total cost" do
      QuotaManager.record_usage("test_source", cost: 0.05)

      {:ok, status} = QuotaManager.status("test_source")
      assert status.total_cost >= 0.05
    end
  end

  describe "all_statuses/0" do
    test "returns statuses for all configured sources" do
      assert {:ok, statuses} = QuotaManager.all_statuses()
      assert is_map(statuses)
      assert Map.has_key?(statuses, "test_source")
    end
  end

  describe "reset/1" do
    test "resets all counters for a source" do
      QuotaManager.record_usage("test_source", count: 5)
      QuotaManager.reset("test_source")

      [{_, count, _}] = :ets.lookup(@ets_table, {"test_source", :per_minute})
      assert count == 0
    end
  end

  describe "total_costs/0" do
    test "returns costs across all sources" do
      QuotaManager.record_usage("test_source", cost: 0.10)

      assert {:ok, costs} = QuotaManager.total_costs()
      assert is_map(costs)
    end
  end

  describe "integration - check and record flow" do
    test "allows until quota reached then rejects" do
      # Use up quota
      for _ <- 1..9 do
        assert :ok = QuotaManager.check("test_source")
        QuotaManager.record_usage("test_source")
      end

      # One more should still be ok (count is 9, limit is 10)
      assert :ok = QuotaManager.check("test_source")
      QuotaManager.record_usage("test_source")

      # Now at limit - should be rejected
      assert {:error, :quota_exceeded, _} = QuotaManager.check("test_source")
    end
  end
end
