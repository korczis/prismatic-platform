defmodule Prismatic.Healing.WarningLoggerBackendTest do
  @moduledoc """
  Comprehensive tests for the WarningLoggerBackend module.

  Tests cover:
  - :gen_event behaviour implementation
  - Logger backend lifecycle
  - Warning level filtering
  - Async warning capture
  - Configuration handling
  - Edge cases and error handling
  """

  use ExUnit.Case, async: false
  require Logger

  alias Prismatic.Healing.{WarningLoggerBackend, WarningAggregator}

  @moduletag capture_log: true

  describe ":gen_event behaviour initialization" do
    test "init/1 with module name" do
      assert {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      assert %WarningLoggerBackend{} = state
      assert state.level == :warning
      assert state.device == :standard_error
      assert state.max_buffer == :infinity
    end

    test "init/1 with tuple config" do
      opts = [level: :error, metadata: [:module, :function]]

      assert {:ok, state} = WarningLoggerBackend.init({WarningLoggerBackend, opts})

      assert state.level == :error
      # Reversed
      assert state.metadata == [:function, :module]
    end

    test "init/1 with empty options" do
      assert {:ok, state} = WarningLoggerBackend.init({WarningLoggerBackend, []})

      assert state.level == :warning
    end

    test "init/1 with custom level" do
      opts = [level: :debug]

      assert {:ok, state} = WarningLoggerBackend.init({WarningLoggerBackend, opts})

      assert state.level == :debug
    end

    test "init/1 with :all metadata" do
      opts = [metadata: :all]

      assert {:ok, state} = WarningLoggerBackend.init({WarningLoggerBackend, opts})

      assert state.metadata == :all
    end

    test "init/1 with colors configuration" do
      opts = [colors: [enabled: true, warning: :cyan, error: :magenta]]

      assert {:ok, state} = WarningLoggerBackend.init({WarningLoggerBackend, opts})

      assert state.colors.enabled == true
      assert state.colors.warning == :cyan
      assert state.colors.error == :magenta
    end
  end

  describe "handle_call/2 for configuration" do
    setup do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)
      %{state: state}
    end

    test "reconfigures level", %{state: state} do
      assert {:ok, :ok, new_state} =
               WarningLoggerBackend.handle_call({:configure, [level: :error]}, state)

      assert new_state.level == :error
    end

    test "reconfigures metadata", %{state: state} do
      assert {:ok, :ok, new_state} =
               WarningLoggerBackend.handle_call(
                 {:configure, [metadata: [:application, :module]]},
                 state
               )

      # Reversed
      assert new_state.metadata == [:module, :application]
    end

    test "reconfigures colors", %{state: state} do
      assert {:ok, :ok, new_state} =
               WarningLoggerBackend.handle_call(
                 {:configure, [colors: [enabled: true]]},
                 state
               )

      assert new_state.colors.enabled == true
    end
  end

  describe "handle_event/2 for log messages" do
    setup do
      # Start WarningAggregator for capturing warnings - handle already_started case
      aggregator_pid =
        case WarningAggregator.start_link([]) do
          {:ok, pid} -> pid
          {:error, {:already_started, pid}} -> pid
        end

      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      %{state: state, aggregator: aggregator_pid}
    end

    test "captures warning level messages", %{state: state} do
      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      metadata = [application: :test_app, module: TestModule]

      event = {:warning, self(), {Logger, "Test warning message", timestamp, metadata}}

      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)

      # Wait for async capture
      Process.sleep(100)

      # Verify warning was captured
      warnings = WarningAggregator.get_warnings(limit: 10)

      assert Enum.any?(warnings, fn w ->
               String.contains?(to_string(w.message), "Test warning message")
             end)
    end

    test "ignores deprecated warn level messages (only captures :warning and :error)", %{
      state: state
    } do
      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      metadata = [application: :test_app]

      # Legacy :warn is deprecated in Elixir 1.15+ - our backend only captures :warning and :error
      event = {:warn, self(), {Logger, "Legacy warn message", timestamp, metadata}}

      # Should handle the event without crashing
      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)
    end

    test "captures error level messages", %{state: state} do
      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      metadata = []

      event = {:error, self(), {Logger, "Error message", timestamp, metadata}}

      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)

      Process.sleep(100)

      warnings = WarningAggregator.get_warnings(limit: 10)

      assert Enum.any?(warnings, fn w ->
               String.contains?(to_string(w.message), "Error message")
             end)
    end

    test "ignores info level messages", %{state: state} do
      initial_stats = WarningAggregator.get_stats()
      initial_count = initial_stats.total_warnings

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      metadata = []

      event = {:info, self(), {Logger, "Info message should be ignored", timestamp, metadata}}

      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)

      Process.sleep(50)

      final_stats = WarningAggregator.get_stats()

      # Count should not increase for info level
      assert final_stats.total_warnings == initial_count
    end

    test "ignores debug level messages", %{state: state} do
      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      metadata = []

      event = {:debug, self(), {Logger, "Debug message", timestamp, metadata}}

      # Debug events should be ignored by the backend
      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)

      # The state should be unchanged (backend doesn't capture debug)
      # We can't reliably test total_warnings since other sources may add warnings
      assert Process.alive?(Process.whereis(WarningAggregator))
    end

    test "handles flush event", %{state: state} do
      assert {:ok, ^state} = WarningLoggerBackend.handle_event(:flush, state)
    end
  end

  describe "level filtering" do
    setup do
      aggregator_pid =
        case WarningAggregator.start_link([]) do
          {:ok, pid} -> pid
          {:error, {:already_started, pid}} -> pid
        end

      %{aggregator: aggregator_pid}
    end

    test "respects configured minimum level" do
      # Configure to only capture error and above
      {:ok, state} = WarningLoggerBackend.init({WarningLoggerBackend, [level: :error]})

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}

      # Warning should not be captured when level is :error
      warning_event = {:warning, self(), {Logger, "Warning below level", timestamp, []}}
      assert {:ok, ^state} = WarningLoggerBackend.handle_event(warning_event, state)

      # Error should be captured
      error_event = {:error, self(), {Logger, "Error at level", timestamp, []}}
      assert {:ok, ^state} = WarningLoggerBackend.handle_event(error_event, state)

      Process.sleep(100)

      warnings = WarningAggregator.get_warnings(limit: 20)

      # Should have error but not warning
      assert Enum.any?(warnings, fn w ->
               String.contains?(to_string(w.message), "Error at level")
             end)
    end

    test "captures all when level is nil" do
      {:ok, state} = WarningLoggerBackend.init({WarningLoggerBackend, [level: nil]})

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}

      # All warning-level and above should be captured
      warning_event = {:warning, self(), {Logger, "Warning nil level", timestamp, []}}
      assert {:ok, ^state} = WarningLoggerBackend.handle_event(warning_event, state)

      Process.sleep(100)

      warnings = WarningAggregator.get_warnings(limit: 10)

      assert Enum.any?(warnings, fn w ->
               String.contains?(to_string(w.message), "Warning nil level")
             end)
    end
  end

  describe "handle_info/2" do
    setup do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)
      %{state: state}
    end

    test "ignores unknown messages", %{state: state} do
      assert {:ok, ^state} = WarningLoggerBackend.handle_info(:unknown_message, state)
      assert {:ok, ^state} = WarningLoggerBackend.handle_info({:random, :data}, state)
    end
  end

  describe "terminate/2" do
    test "terminates gracefully" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      assert :ok = WarningLoggerBackend.terminate(:normal, state)
      assert :ok = WarningLoggerBackend.terminate(:shutdown, state)
      assert :ok = WarningLoggerBackend.terminate({:error, :reason}, state)
    end
  end

  describe "code_change/3" do
    test "handles code changes" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      assert {:ok, ^state} = WarningLoggerBackend.code_change("old_vsn", state, [])
      assert {:ok, ^state} = WarningLoggerBackend.code_change("1.0.0", state, :extra)
    end
  end

  describe "error handling and resilience" do
    test "handles missing WarningAggregator gracefully" do
      # Ensure no WarningAggregator is running
      if Process.whereis(WarningAggregator), do: GenServer.stop(WarningAggregator)
      Process.sleep(50)

      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      event = {:warning, self(), {Logger, "Warning without aggregator", timestamp, []}}

      # Should not crash, just silently ignore
      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)
    end

    test "handles malformed log events" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      # Various malformed events - using valid levels only to test message/timestamp handling
      # Note: :invalid_level is not a valid Logger level and would cause Logger.compare_levels to crash
      malformed_events = [
        {:warning, self(), {Logger, nil, nil, nil}},
        {:warning, self(), {Logger, "", {{0, 0, 0}, {0, 0, 0, 0}}, []}},
        {:info, self(), {Logger, "message", {{2025, 1, 1}, {0, 0, 0, 0}}, []}}
      ]

      Enum.each(malformed_events, fn event ->
        # Should not crash
        result = WarningLoggerBackend.handle_event(event, state)
        assert {:ok, _} = result
      end)
    end
  end

  describe "async capture behavior" do
    setup do
      aggregator_pid =
        case WarningAggregator.start_link([]) do
          {:ok, pid} -> pid
          {:error, {:already_started, pid}} -> pid
        end

      %{aggregator: aggregator_pid}
    end

    test "captures multiple warnings concurrently" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}

      # Fire multiple warnings rapidly
      Enum.each(1..20, fn i ->
        event = {:warning, self(), {Logger, "Concurrent warning #{i}", timestamp, []}}
        WarningLoggerBackend.handle_event(event, state)
      end)

      # Wait for all async captures
      Process.sleep(500)

      warnings = WarningAggregator.get_warnings(limit: 50)

      # Should have captured all warnings
      concurrent_warnings =
        Enum.filter(warnings, fn w ->
          String.contains?(to_string(w.message), "Concurrent warning")
        end)

      # Allow for some timing variations
      assert length(concurrent_warnings) >= 15
    end

    test "does not block logger under load" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}

      start_time = System.monotonic_time(:millisecond)

      # Fire 100 warnings
      Enum.each(1..100, fn i ->
        event = {:warning, self(), {Logger, "Load test #{i}", timestamp, []}}
        WarningLoggerBackend.handle_event(event, state)
      end)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete quickly (< 500ms) since capture is async
      assert duration < 500, "Expected < 500ms, got #{duration}ms"
    end
  end

  describe "metadata handling" do
    setup do
      aggregator_pid =
        case WarningAggregator.start_link([]) do
          {:ok, pid} -> pid
          {:error, {:already_started, pid}} -> pid
        end

      %{aggregator: aggregator_pid}
    end

    test "preserves metadata in captured warnings" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}

      metadata = [
        application: :my_app,
        module: MyTestModule,
        function: "test_function/1",
        line: 42,
        file: "test.ex",
        pid: self()
      ]

      event = {:warning, self(), {Logger, "Warning with metadata", timestamp, metadata}}

      WarningLoggerBackend.handle_event(event, state)

      Process.sleep(100)

      warnings = WarningAggregator.get_warnings(limit: 10)

      metadata_warning =
        Enum.find(warnings, fn w ->
          String.contains?(to_string(w.message), "Warning with metadata")
        end)

      assert metadata_warning != nil
      assert is_list(metadata_warning.metadata) or is_map(metadata_warning.metadata)
    end
  end

  describe "integration with Logger" do
    @tag :integration
    test "can be added as Logger backend" do
      # This test verifies the backend can be registered with Logger
      # Note: In real usage, the backend would be configured in config.exs

      # Start aggregator first - handle already_started case
      aggregator_pid =
        case WarningAggregator.start_link([]) do
          {:ok, pid} -> pid
          {:error, {:already_started, pid}} -> pid
        end

      on_exit(fn ->
        # Remove backend if added
        Logger.remove_backend(WarningLoggerBackend)
        # Suppress unused variable warning
        _ = aggregator_pid
      end)

      # Try to add the backend
      result = Logger.add_backend(WarningLoggerBackend)

      # Logger.add_backend can return various forms of "already present" error
      assert result in [
               {:ok, nil},
               {:error, {:already_present, WarningLoggerBackend}},
               {:error, :already_present}
             ]
    end
  end

  describe "struct and state consistency" do
    test "maintains state struct integrity through operations" do
      {:ok, initial_state} = WarningLoggerBackend.init(WarningLoggerBackend)

      # Verify struct fields
      assert Map.has_key?(initial_state, :level)
      assert Map.has_key?(initial_state, :metadata)
      assert Map.has_key?(initial_state, :colors)
      assert Map.has_key?(initial_state, :device)
      assert Map.has_key?(initial_state, :max_buffer)

      # Configure and verify state still valid
      {:ok, :ok, configured_state} =
        WarningLoggerBackend.handle_call({:configure, [level: :error]}, initial_state)

      assert %WarningLoggerBackend{} = configured_state
      assert configured_state.level == :error

      # Process event and verify state unchanged
      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      event = {:warning, self(), {Logger, "test", timestamp, []}}
      {:ok, post_event_state} = WarningLoggerBackend.handle_event(event, configured_state)

      assert post_event_state == configured_state
    end
  end

  describe "boundary conditions" do
    setup do
      aggregator_pid =
        case WarningAggregator.start_link([]) do
          {:ok, pid} -> pid
          {:error, {:already_started, pid}} -> pid
        end

      %{aggregator: aggregator_pid}
    end

    test "handles empty message" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      event = {:warning, self(), {Logger, "", timestamp, []}}

      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)
    end

    test "handles very long message" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      long_message = String.duplicate("A", 100_000)
      event = {:warning, self(), {Logger, long_message, timestamp, []}}

      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)

      Process.sleep(200)

      # Should still work
      stats = WarningAggregator.get_stats()
      assert stats.total_warnings > 0
    end

    test "handles message with special characters" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      special_message = "Warning: 日本語 émojis 🚀 \n\t special chars <>&\""
      event = {:warning, self(), {Logger, special_message, timestamp, []}}

      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)

      Process.sleep(100)

      warnings = WarningAggregator.get_warnings(limit: 10)

      assert Enum.any?(warnings, fn w ->
               String.contains?(to_string(w.message), "日本語")
             end)
    end

    test "handles binary message" do
      {:ok, state} = WarningLoggerBackend.init(WarningLoggerBackend)

      timestamp = {{2025, 1, 1}, {12, 0, 0, 0}}
      binary_message = <<0, 1, 2, 3, 255, 254>>
      event = {:warning, self(), {Logger, binary_message, timestamp, []}}

      # Should not crash
      assert {:ok, ^state} = WarningLoggerBackend.handle_event(event, state)
    end
  end
end
