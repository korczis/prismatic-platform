defmodule PrismaticPerimeterWeb.Sandbox.AuditLoggerTest do
  use ExUnit.Case, async: false

  alias PrismaticPerimeterWeb.Sandbox.AuditLogger

  describe "AuditLogger" do
    setup do
      # Stop existing AuditLogger if running
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()
      :ok
    end

    test "start_link/1 starts the GenServer" do
      # Already started in setup
      assert Process.whereis(AuditLogger) != nil
    end

    test "start_link/1 accepts custom options" do
      GenServer.stop(AuditLogger, :normal)
      :timer.sleep(50)

      {:ok, _pid} = AuditLogger.start_link(max_entries: 100, retention_hours: 24)
      stats = AuditLogger.get_stats()

      assert stats.max_entries == 100
      assert stats.retention_hours == 24
    end
  end

  describe "log_network_access/3" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()
      :ok
    end

    test "logs allowed network access" do
      assert :ok = AuditLogger.log_network_access("api.shodan.io", true, %{category: :osint_api})

      # Give the cast time to process
      :timer.sleep(10)

      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 1

      [entry] = entries
      assert entry.type == :network_access
      assert entry.result == :allowed
      assert entry.metadata.host == "api.shodan.io"
      assert entry.metadata.category == :osint_api
    end

    test "logs denied network access" do
      assert :ok = AuditLogger.log_network_access("malicious.com", false, %{reason: :not_whitelisted})
      :timer.sleep(10)

      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 1

      [entry] = entries
      assert entry.type == :network_access
      assert entry.result == :denied
      assert entry.metadata.host == "malicious.com"
    end

    test "increments stats for allowed access" do
      AuditLogger.log_network_access("api.shodan.io", true, %{})
      :timer.sleep(10)

      stats = AuditLogger.get_stats()
      assert stats.counters.network_access_allowed == 1
      assert stats.counters.network_access_denied == 0
    end

    test "increments stats for denied access" do
      AuditLogger.log_network_access("blocked.com", false, %{})
      :timer.sleep(10)

      stats = AuditLogger.get_stats()
      assert stats.counters.network_access_allowed == 0
      assert stats.counters.network_access_denied == 1
    end
  end

  describe "log_resource_check/2" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()
      :ok
    end

    test "logs successful resource check" do
      assert :ok = AuditLogger.log_resource_check(:memory, :ok)
      :timer.sleep(10)

      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 1

      [entry] = entries
      assert entry.type == :resource_check
      assert entry.action == :memory
      assert entry.result == :ok
    end

    test "logs failed resource check" do
      assert :ok = AuditLogger.log_resource_check(:operations, {:error, :max_operations_exceeded})
      :timer.sleep(10)

      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 1

      [entry] = entries
      assert entry.type == :resource_check
      assert entry.action == :operations
      assert entry.result == :error
      assert entry.metadata.reason == :max_operations_exceeded
    end

    test "increments stats for successful checks" do
      AuditLogger.log_resource_check(:cpu, :ok)
      :timer.sleep(10)

      stats = AuditLogger.get_stats()
      assert stats.counters.resource_checks_ok == 1
      assert stats.counters.resource_checks_error == 0
    end

    test "increments stats for failed checks" do
      AuditLogger.log_resource_check(:memory, {:error, :exceeded})
      :timer.sleep(10)

      stats = AuditLogger.get_stats()
      assert stats.counters.resource_checks_ok == 0
      assert stats.counters.resource_checks_error == 1
    end
  end

  describe "log_isolation_event/2" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()
      :ok
    end

    test "logs mode change event" do
      assert :ok = AuditLogger.log_isolation_event(:mode_change, %{from: :standard, to: :strict})
      :timer.sleep(10)

      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 1

      [entry] = entries
      assert entry.type == :isolation_event
      assert entry.action == :mode_change
      assert entry.metadata.from == :standard
      assert entry.metadata.to == :strict
    end

    test "logs whitelist update event" do
      assert :ok = AuditLogger.log_isolation_event(:whitelist_update, %{category: :osint_api, host: "new-api.com"})
      :timer.sleep(10)

      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 1

      [entry] = entries
      assert entry.type == :isolation_event
      assert entry.action == :whitelist_update
    end

    test "increments isolation events counter" do
      AuditLogger.log_isolation_event(:initialization, %{})
      :timer.sleep(10)

      stats = AuditLogger.get_stats()
      assert stats.counters.isolation_events == 1
    end
  end

  describe "log_lockdown/1" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()
      :ok
    end

    test "logs lockdown event" do
      assert :ok = AuditLogger.log_lockdown(:memory_exceeded)
      :timer.sleep(10)

      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 1

      [entry] = entries
      assert entry.type == :lockdown
      assert entry.action == :emergency
      assert entry.result == :warning
      assert entry.metadata.reason == :memory_exceeded
    end

    test "increments lockdowns counter" do
      AuditLogger.log_lockdown(:security_breach)
      :timer.sleep(10)

      stats = AuditLogger.get_stats()
      assert stats.counters.lockdowns == 1
    end
  end

  describe "get_audit_trail/1" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()

      # Add some test entries
      AuditLogger.log_network_access("host1.com", true, %{})
      AuditLogger.log_network_access("host2.com", false, %{})
      AuditLogger.log_resource_check(:memory, :ok)
      AuditLogger.log_isolation_event(:mode_change, %{})
      AuditLogger.log_lockdown(:test)
      :timer.sleep(50)

      :ok
    end

    test "returns all entries without filters" do
      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 5
    end

    test "filters by type" do
      {:ok, entries} = AuditLogger.get_audit_trail(type: :network_access)
      assert length(entries) == 2
      assert Enum.all?(entries, &(&1.type == :network_access))
    end

    test "filters by result" do
      {:ok, entries} = AuditLogger.get_audit_trail(result: :denied)
      assert length(entries) == 1
      assert hd(entries).result == :denied
    end

    test "filters by result :allowed" do
      {:ok, entries} = AuditLogger.get_audit_trail(result: :allowed)
      assert length(entries) == 1
      assert hd(entries).result == :allowed
    end

    test "applies limit" do
      {:ok, entries} = AuditLogger.get_audit_trail(limit: 2)
      assert length(entries) == 2
    end

    test "filters by since timestamp" do
      # All entries should be recent
      past = DateTime.add(DateTime.utc_now(), -1, :hour)
      {:ok, entries} = AuditLogger.get_audit_trail(since: past)
      assert length(entries) == 5

      # No entries from the future
      future = DateTime.add(DateTime.utc_now(), 1, :hour)
      {:ok, entries} = AuditLogger.get_audit_trail(since: future)
      assert Enum.empty?(entries)
    end

    test "filters by until timestamp" do
      # All entries should be before future
      future = DateTime.add(DateTime.utc_now(), 1, :hour)
      {:ok, entries} = AuditLogger.get_audit_trail(until: future)
      assert length(entries) == 5

      # No entries from before past
      past = DateTime.add(DateTime.utc_now(), -1, :hour)
      {:ok, entries} = AuditLogger.get_audit_trail(until: past)
      assert Enum.empty?(entries)
    end

    test "combines multiple filters" do
      {:ok, entries} = AuditLogger.get_audit_trail(type: :network_access, result: :allowed)
      assert length(entries) == 1
    end
  end

  describe "export_audit_trail/2" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()

      AuditLogger.log_network_access("api.shodan.io", true, %{category: :osint_api})
      AuditLogger.log_lockdown(:test)
      :timer.sleep(50)

      :ok
    end

    test "exports to JSON format" do
      {:ok, json} = AuditLogger.export_audit_trail(:json)

      assert is_binary(json)
      {:ok, parsed} = Jason.decode(json)
      assert is_list(parsed)
      assert length(parsed) == 2
    end

    test "exports to CSV format" do
      {:ok, csv} = AuditLogger.export_audit_trail(:csv)

      assert is_binary(csv)
      lines = String.split(csv, "\n")
      # Header + 2 entries
      assert length(lines) == 3
      assert String.starts_with?(hd(lines), "id,timestamp,type")
    end

    test "applies filters to export" do
      {:ok, json} = AuditLogger.export_audit_trail(:json, type: :lockdown)

      {:ok, parsed} = Jason.decode(json)
      assert length(parsed) == 1
      assert hd(parsed)["type"] == "lockdown"
    end
  end

  describe "clear_old_entries/1" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()

      AuditLogger.log_network_access("host.com", true, %{})
      :timer.sleep(10)

      :ok
    end

    test "clears entries older than DateTime" do
      future = DateTime.add(DateTime.utc_now(), 1, :hour)
      {:ok, removed} = AuditLogger.clear_old_entries(future)

      assert removed == 1

      {:ok, entries} = AuditLogger.get_audit_trail()
      assert Enum.empty?(entries)
    end

    test "clears entries older than hours" do
      # 0 hours should clear nothing since entries are new
      {:ok, removed} = AuditLogger.clear_old_entries(24)
      assert removed == 0

      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 1
    end
  end

  describe "get_stats/0" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link(max_entries: 500, retention_hours: 48)
      :ok
    end

    test "returns comprehensive statistics" do
      stats = AuditLogger.get_stats()

      assert Map.has_key?(stats, :entry_count)
      assert Map.has_key?(stats, :max_entries)
      assert Map.has_key?(stats, :retention_hours)
      assert Map.has_key?(stats, :uptime_seconds)
      assert Map.has_key?(stats, :started_at)
      assert Map.has_key?(stats, :counters)

      assert stats.max_entries == 500
      assert stats.retention_hours == 48
      assert stats.entry_count == 0
    end

    test "counters reflect logged entries" do
      AuditLogger.log_network_access("a.com", true, %{})
      AuditLogger.log_network_access("b.com", false, %{})
      AuditLogger.log_resource_check(:cpu, :ok)
      AuditLogger.log_resource_check(:mem, {:error, :exceeded})
      AuditLogger.log_isolation_event(:test, %{})
      AuditLogger.log_lockdown(:test)
      :timer.sleep(50)

      stats = AuditLogger.get_stats()

      assert stats.entry_count == 6
      assert stats.counters.network_access_allowed == 1
      assert stats.counters.network_access_denied == 1
      assert stats.counters.resource_checks_ok == 1
      assert stats.counters.resource_checks_error == 1
      assert stats.counters.isolation_events == 1
      assert stats.counters.lockdowns == 1
    end
  end

  describe "reset/0" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()

      # Add some entries
      AuditLogger.log_network_access("host.com", true, %{})
      AuditLogger.log_lockdown(:test)
      :timer.sleep(10)

      :ok
    end

    test "clears all entries and stats" do
      # Verify we have entries
      {:ok, entries} = AuditLogger.get_audit_trail()
      assert length(entries) == 2

      # Reset
      assert :ok = AuditLogger.reset()

      # Verify everything is cleared
      {:ok, entries} = AuditLogger.get_audit_trail()
      assert Enum.empty?(entries)

      stats = AuditLogger.get_stats()
      assert stats.entry_count == 0
      assert stats.counters.network_access_allowed == 0
      assert stats.counters.lockdowns == 0
    end
  end

  describe "max entries enforcement" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link(max_entries: 5)
      :ok
    end

    test "trims old entries when max is exceeded" do
      # Add 7 entries
      for i <- 1..7 do
        AuditLogger.log_network_access("host#{i}.com", true, %{order: i})
        :timer.sleep(5)
      end

      :timer.sleep(50)

      {:ok, entries} = AuditLogger.get_audit_trail()
      # Should only have 5 entries (max)
      assert length(entries) == 5

      stats = AuditLogger.get_stats()
      assert stats.entry_count == 5
    end
  end

  describe "telemetry integration" do
    setup do
      if Process.whereis(AuditLogger) do
        GenServer.stop(AuditLogger, :normal)
      end

      :timer.sleep(50)
      {:ok, _pid} = AuditLogger.start_link()

      # Attach telemetry handler
      :telemetry.attach(
        "test-handler",
        [:prismatic_perimeter, :sandbox, :audit, :network_access],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-handler")
      end)

      :ok
    end

    test "emits telemetry events for network access" do
      AuditLogger.log_network_access("api.shodan.io", true, %{})

      assert_receive {:telemetry, [:prismatic_perimeter, :sandbox, :audit, :network_access], %{count: 1}, metadata}
      assert metadata.type == :network_access
      assert metadata.result == :allowed
    end
  end
end
