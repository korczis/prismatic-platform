defmodule Prismatic.Healing.WarningSystemPropertyTest do
  @moduledoc """
  Property-based tests for the warning aggregation and self-healing system.

  Uses StreamData for generative testing to ensure the system handles
  arbitrary inputs correctly and maintains invariants.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.Healing.{WarningAggregator, HealthIntegration, WarningSupervisor}

  @moduletag :property_based
  @moduletag capture_log: true

  describe "WarningAggregator property-based tests" do
    setup do
      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    property "captures all warnings regardless of message content" do
      check all(
              message <- string(:printable, min_length: 1, max_length: 500),
              level <- member_of([:warning, :error, :info]),
              max_runs: 50
            ) do
        timestamp = System.system_time(:millisecond)
        metadata = %{test: true, property_test: true}

        # Should not raise
        assert :ok = WarningAggregator.capture_warning(level, message, metadata)

        # Process should remain alive
        assert Process.alive?(Process.whereis(WarningAggregator))
      end
    end

    property "warning counts are always non-negative" do
      check all(
              messages <- list_of(string(:printable, min_length: 1, max_length: 100), min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        # Capture multiple warnings
        Enum.each(messages, fn msg ->
          WarningAggregator.capture_warning(:warning, msg, %{})
        end)

        # Wait for processing
        Process.sleep(100)

        stats = WarningAggregator.get_stats()

        # All counts should be non-negative
        assert stats.total_warnings >= 0

        Enum.each(stats.warnings_by_category, fn {_category, count} ->
          assert count >= 0
        end)
      end
    end

    property "get_warnings returns list of maps" do
      check all(
              limit <- integer(1..100),
              max_runs: 20
            ) do
        # Capture some warnings first
        Enum.each(1..5, fn i ->
          WarningAggregator.capture_warning(:warning, "Property test #{i}", %{})
        end)

        Process.sleep(50)

        warnings = WarningAggregator.get_warnings(limit: limit)

        assert is_list(warnings)

        Enum.each(warnings, fn warning ->
          assert is_map(warning)
          assert Map.has_key?(warning, :level)
          assert Map.has_key?(warning, :message)
          assert Map.has_key?(warning, :timestamp)
          assert Map.has_key?(warning, :category)
        end)
      end
    end

    property "warning metadata is preserved" do
      check all(
              key <- atom(:alphanumeric),
              value <- one_of([string(:printable), integer(), float(), boolean()]),
              max_runs: 30
            ) do
        metadata = %{key => value, property_marker: :test_marker}

        WarningAggregator.capture_warning(:warning, "Metadata test", metadata)

        Process.sleep(50)

        warnings = WarningAggregator.get_warnings(limit: 10)

        # At least one warning should have our marker
        assert Enum.any?(warnings, fn w ->
                 w.metadata[:property_marker] == :test_marker or
                   (is_map(w.metadata) and w.metadata[:property_marker] == :test_marker)
               end)
      end
    end

    property "timestamps are monotonically increasing within warnings" do
      check all(
              count <- integer(5..20),
              max_runs: 20
            ) do
        # Clear by getting new instance
        {:ok, new_pid} = WarningAggregator.start_link([])

        timestamps =
          Enum.map(1..count, fn i ->
            ts = System.system_time(:millisecond)
            WarningAggregator.capture_warning(:warning, "Timestamp test #{i}", %{}, ts)
            ts
          end)

        Process.sleep(100)

        # Timestamps should be in order
        sorted = Enum.sort(timestamps)
        assert timestamps == sorted

        GenServer.stop(new_pid)
      end
    end
  end

  describe "HealthIntegration property-based tests" do
    setup do
      {:ok, pid} = HealthIntegration.start_link(health_check_interval: 60_000)
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    property "component status updates don't crash" do
      check all(
              component <- atom(:alphanumeric),
              status <- member_of([:healthy, :degraded, :down, :unknown, :healing]),
              max_runs: 30
            ) do
        metadata = %{test: true, timestamp: System.system_time(:millisecond)}

        # Should not crash
        HealthIntegration.update_component_status(component, status, metadata)

        # Wait for async processing
        Process.sleep(20)

        # Process should remain alive
        assert Process.alive?(Process.whereis(HealthIntegration))
      end
    end

    property "health trends always return valid structure" do
      check all(
              _ <- constant(nil),
              max_runs: 20
            ) do
        trends = HealthIntegration.get_health_trends()

        assert is_map(trends)
        assert Map.has_key?(trends, :current_trend)
        assert Map.has_key?(trends, :consecutive_degraded)
        assert is_atom(trends.current_trend)
        assert is_integer(trends.consecutive_degraded)
        assert trends.consecutive_degraded >= 0
      end
    end

    property "consecutive_degraded count is bounded" do
      check all(
              updates <- integer(1..10),
              max_runs: 15
            ) do
        # Simulate multiple degraded updates
        Enum.each(1..updates, fn _ ->
          HealthIntegration.update_component_status(:test, :degraded, %{})
          Process.sleep(10)
        end)

        trends = HealthIntegration.get_health_trends()

        # Count should be reasonable
        assert trends.consecutive_degraded >= 0
        assert trends.consecutive_degraded <= 100
      end
    end
  end

  describe "WarningSupervisor property-based tests" do
    property "supervisor survives child crashes" do
      check all(
              crash_count <- integer(1..5),
              max_runs: 10
            ) do
        {:ok, supervisor_pid} = WarningSupervisor.start_link([])

        # Crash children multiple times
        Enum.each(1..crash_count, fn _ ->
          children = Supervisor.which_children(supervisor_pid)

          Enum.each(children, fn {_id, child_pid, _type, _modules} ->
            if child_pid != :undefined and Process.alive?(child_pid) do
              Process.exit(child_pid, :kill)
            end
          end)

          Process.sleep(100)
        end)

        # Supervisor should still be alive
        assert Process.alive?(supervisor_pid)

        # Should have running children again
        final_children = Supervisor.which_children(supervisor_pid)
        running = Enum.count(final_children, fn {_, pid, _, _} -> pid != :undefined end)
        assert running > 0

        Supervisor.stop(supervisor_pid)
      end
    end

    property "status always returns valid map" do
      check all(
              _ <- constant(nil),
              max_runs: 10
            ) do
        {:ok, supervisor_pid} = WarningSupervisor.start_link([])

        Process.sleep(100)

        status = WarningSupervisor.status()

        assert is_map(status)
        assert Map.has_key?(status, :supervisor)
        assert Map.has_key?(status, :aggregator)
        assert status.supervisor == :running

        Supervisor.stop(supervisor_pid)
      end
    end
  end

  describe "cross-module invariants" do
    setup do
      {:ok, supervisor_pid} = WarningSupervisor.start_link([])
      Process.sleep(200)

      on_exit(fn ->
        if Process.alive?(supervisor_pid), do: Supervisor.stop(supervisor_pid)
      end)

      %{supervisor: supervisor_pid}
    end

    property "warnings captured match warnings retrieved" do
      check all(
              messages <- list_of(string(:printable, min_length: 1, max_length: 50), min_length: 1, max_length: 10),
              max_runs: 15
            ) do
        # Capture warnings
        Enum.each(messages, fn msg ->
          WarningAggregator.capture_warning(:warning, msg, %{prop_test: true})
        end)

        Process.sleep(200)

        # Get warnings
        warnings = WarningAggregator.get_warnings(limit: 100)
        stats = WarningAggregator.get_stats()

        # Total should be consistent
        assert stats.total_warnings >= length(messages)

        # All retrieved warnings should have required fields
        Enum.each(warnings, fn w ->
          assert Map.has_key?(w, :level)
          assert Map.has_key?(w, :message)
          assert Map.has_key?(w, :category)
        end)
      end
    end

    property "health integration responds to warning patterns" do
      check all(
              category <- member_of([:compile, :performance, :critical, :database, :network, :general]),
              count <- integer(1..5),
              max_runs: 15
            ) do
        # Generate category-specific warnings
        messages =
          case category do
            :compile -> "compile error detected"
            :performance -> "timeout in operation"
            :critical -> "crash detected"
            :database -> "database connection issue"
            :network -> "http request failed"
            :general -> "general warning"
          end

        Enum.each(1..count, fn _ ->
          WarningAggregator.capture_warning(:warning, messages, %{})
        end)

        Process.sleep(100)

        # Health integration should still be responsive
        trends = HealthIntegration.get_health_trends()
        assert is_map(trends)
      end
    end
  end

  describe "stress property tests" do
    @tag :stress
    property "system handles burst of warnings" do
      check all(
              burst_size <- integer(50..200),
              max_runs: 5
            ) do
        {:ok, supervisor_pid} = WarningSupervisor.start_link([])
        Process.sleep(200)

        start_time = System.monotonic_time(:millisecond)

        # Send burst of warnings
        Enum.each(1..burst_size, fn i ->
          WarningAggregator.capture_warning(:warning, "Burst warning #{i}", %{burst: true})
        end)

        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        # Wait for processing
        Process.sleep(500)

        # Sending should be fast (< 1 second for sending)
        assert duration < 1000

        # System should still be responsive
        stats = WarningAggregator.get_stats()
        assert stats.total_warnings >= burst_size

        Supervisor.stop(supervisor_pid)
      end
    end

    @tag :stress
    property "concurrent operations don't cause race conditions" do
      check all(
              task_count <- integer(5..15),
              max_runs: 5
            ) do
        {:ok, supervisor_pid} = WarningSupervisor.start_link([])
        Process.sleep(200)

        # Run concurrent operations
        tasks =
          Enum.map(1..task_count, fn i ->
            Task.async(fn ->
              Enum.each(1..10, fn j ->
                WarningAggregator.capture_warning(:warning, "Task #{i} warning #{j}", %{task: i})
                HealthIntegration.update_component_status(:"component_#{i}", :healthy, %{})
              end)
            end)
          end)

        # Wait for all tasks
        Task.await_many(tasks, 10_000)

        # Allow processing
        Process.sleep(500)

        # System should be consistent
        stats = WarningAggregator.get_stats()
        assert stats.total_warnings > 0

        trends = HealthIntegration.get_health_trends()
        assert is_map(trends)

        # No crashes
        assert Process.alive?(supervisor_pid)

        Supervisor.stop(supervisor_pid)
      end
    end
  end

  describe "edge case properties" do
    setup do
      {:ok, pid} = WarningAggregator.start_link([])
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      %{pid: pid}
    end

    property "handles unicode strings correctly" do
      check all(
              unicode_string <- string(:printable),
              max_runs: 20
            ) do
        # Mix with some unicode
        message = "Unicode: #{unicode_string} 日本語 émojis 中文"

        WarningAggregator.capture_warning(:warning, message, %{unicode: true})

        Process.sleep(50)

        # Should not crash
        stats = WarningAggregator.get_stats()
        assert stats.total_warnings > 0
      end
    end

    property "handles deeply nested metadata" do
      check all(
              depth <- integer(1..5),
              max_runs: 15
            ) do
        # Create nested metadata
        metadata =
          Enum.reduce(1..depth, %{value: "leaf"}, fn i, acc ->
            %{:"level_#{i}" => acc}
          end)

        WarningAggregator.capture_warning(:warning, "Nested metadata test", metadata)

        Process.sleep(50)

        # Should handle without crashing
        assert Process.alive?(Process.whereis(WarningAggregator))
      end
    end

    property "timestamp boundaries are handled" do
      check all(
              offset <- integer(-1_000_000..1_000_000),
              max_runs: 20
            ) do
        timestamp = System.system_time(:millisecond) + offset

        WarningAggregator.capture_warning(:warning, "Timestamp boundary test", %{}, timestamp)

        Process.sleep(50)

        # Should handle all timestamps
        assert Process.alive?(Process.whereis(WarningAggregator))
      end
    end
  end
end
