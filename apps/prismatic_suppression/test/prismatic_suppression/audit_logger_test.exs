defmodule PrismaticSuppression.AuditLoggerTest do
  use ExUnit.Case, async: false

  alias PrismaticSuppression.AuditLogger

  # This module tests the GenServer-based AuditLogger.
  # Since it uses a named ETS table and named GenServer, we run async: false.

  setup do
    # Ensure the GenServer is running (start if needed)
    case GenServer.whereis(AuditLogger) do
      nil ->
        {:ok, pid} = AuditLogger.start_link()
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
        # Clear table
        clear_audit_table()
        {:ok, pid: pid}

      pid ->
        clear_audit_table()
        {:ok, pid: pid}
    end
  end

  defp clear_audit_table do
    if :ets.whereis(:suppression_audit_log) != :undefined do
      :ets.delete_all_objects(:suppression_audit_log)
    end
  end

  # ---------------------------------------------------------------------------
  # log/3
  # ---------------------------------------------------------------------------

  describe "log/3" do
    test "returns :ok" do
      assert :ok = AuditLogger.log(:test_event, %{key: "value"})
    end

    test "stores an entry retrievable via get_recent" do
      AuditLogger.log(:detection, %{pattern: "erasure", confidence: 0.85})
      # cast is async, give it a moment
      Process.sleep(20)

      entries = AuditLogger.get_recent(10)
      assert length(entries) >= 1
      entry = hd(entries)
      assert entry.event_type == :detection
      assert entry.details.pattern == "erasure"
    end

    test "stores entries with incrementing IDs" do
      AuditLogger.log(:a, %{})
      AuditLogger.log(:b, %{})
      Process.sleep(20)

      entries = AuditLogger.get_recent(10)
      ids = Enum.map(entries, & &1.id) |> Enum.sort()
      assert ids == Enum.uniq(ids)
    end

    test "includes timestamp" do
      AuditLogger.log(:ts_test, %{})
      Process.sleep(20)

      [entry | _] = AuditLogger.get_recent(1)
      assert %DateTime{} = entry.timestamp
    end

    test "stores optional context" do
      AuditLogger.log(:ctx, %{data: 1}, %{source: "test"})
      Process.sleep(20)

      [entry | _] = AuditLogger.get_recent(1)
      assert entry.context.source == "test"
    end
  end

  # ---------------------------------------------------------------------------
  # get_recent/1
  # ---------------------------------------------------------------------------

  describe "get_recent/1" do
    test "returns empty list when no entries" do
      assert [] = AuditLogger.get_recent(10)
    end

    test "returns entries sorted by ID descending (most recent first)" do
      for i <- 1..5, do: AuditLogger.log(:order, %{i: i})
      Process.sleep(30)

      entries = AuditLogger.get_recent(5)
      ids = Enum.map(entries, & &1.id)
      assert ids == Enum.sort(ids, :desc)
    end

    test "respects limit parameter" do
      for i <- 1..10, do: AuditLogger.log(:limit, %{i: i})
      Process.sleep(30)

      entries = AuditLogger.get_recent(3)
      assert length(entries) == 3
    end
  end

  # ---------------------------------------------------------------------------
  # get_by_type/1
  # ---------------------------------------------------------------------------

  describe "get_by_type/1" do
    test "returns only entries of the specified type" do
      AuditLogger.log(:alpha, %{})
      AuditLogger.log(:beta, %{})
      AuditLogger.log(:alpha, %{})
      Process.sleep(30)

      alpha = AuditLogger.get_by_type(:alpha)
      assert length(alpha) == 2
      assert Enum.all?(alpha, fn e -> e.event_type == :alpha end)
    end

    test "returns empty list for non-existent type" do
      AuditLogger.log(:exists, %{})
      Process.sleep(20)

      assert [] = AuditLogger.get_by_type(:nonexistent)
    end
  end

  # ---------------------------------------------------------------------------
  # summary/0
  # ---------------------------------------------------------------------------

  describe "summary/0" do
    test "returns expected keys" do
      summary = AuditLogger.summary()
      assert Map.has_key?(summary, :total_entries)
      assert Map.has_key?(summary, :by_type)
      assert Map.has_key?(summary, :oldest)
      assert Map.has_key?(summary, :newest)
    end

    test "total_entries matches number of logged events" do
      AuditLogger.log(:s1, %{})
      AuditLogger.log(:s2, %{})
      Process.sleep(20)

      summary = AuditLogger.summary()
      assert summary.total_entries >= 2
    end

    test "by_type groups entries correctly" do
      AuditLogger.log(:x, %{})
      AuditLogger.log(:x, %{})
      AuditLogger.log(:y, %{})
      Process.sleep(20)

      summary = AuditLogger.summary()
      assert summary.by_type[:x] == 2
      assert summary.by_type[:y] == 1
    end

    test "oldest and newest are nil when no entries" do
      summary = AuditLogger.summary()
      assert summary.oldest == nil
      assert summary.newest == nil
    end

    test "oldest and newest are set when entries exist" do
      AuditLogger.log(:t, %{})
      Process.sleep(20)

      summary = AuditLogger.summary()
      assert summary.oldest != nil
      assert summary.newest != nil
    end
  end
end
