defmodule PrismaticTracking.TelemetryTest do
  @moduledoc """
  Regression tests for PrismaticTracking.Telemetry handler.

  Root Cause: FunctionClauseError in :telemetry.attach_many/4 - handler was using
  {Module, :handle_event, []} tuple format instead of function capture &handle_event/4.

  Fix: Use function capture &handle_event/4 and detach before attach to handle restarts.
  """

  use ExUnit.Case, async: false

  alias PrismaticTracking.Telemetry

  # Test events
  @session_started [:prismatic, :tracking, :session, :started]
  @session_completed [:prismatic, :tracking, :session, :completed]
  @fingerprint_collected [:prismatic, :tracking, :fingerprint, :collected]
  @trackers_detected [:prismatic, :tracking, :trackers, :detected]

  setup do
    # Detach existing handler if present
    _ = :telemetry.detach("prismatic-tracking-handler")

    on_exit(fn ->
      _ = :telemetry.detach("prismatic-tracking-handler")
    end)

    :ok
  end

  describe "attach_handlers/0" do
    test "attaches handlers without FunctionClauseError" do
      # This is the core regression test - the original bug caused this to fail
      assert :ok = Telemetry.attach_handlers()
    end

    test "handlers are attached for all expected events" do
      :ok = Telemetry.attach_handlers()

      expected_events = [
        @session_started,
        @session_completed,
        @fingerprint_collected,
        @trackers_detected,
        [:prismatic, :tracking, :privacy, :assessed],
        [:prismatic, :tracking, :osint_risk, :calculated],
        [:prismatic, :tracking, :detection_engine, :session_started],
        [:prismatic, :tracking, :detection_engine, :session_stopped],
        [:prismatic, :tracking, :detection_engine, :trackers_detected],
        [:prismatic, :tracking, :detection_engine, :comprehensive_analysis_completed]
      ]

      for event <- expected_events do
        handlers = :telemetry.list_handlers(event)
        tracking_handler = Enum.find(handlers, fn h -> h.id == "prismatic-tracking-handler" end)
        assert tracking_handler != nil, "Expected handler for event #{inspect(event)}"
      end
    end

    test "handler function is a proper function capture, not MFA tuple" do
      :ok = Telemetry.attach_handlers()

      handlers = :telemetry.list_handlers(@session_started)
      tracking_handler = Enum.find(handlers, fn h -> h.id == "prismatic-tracking-handler" end)

      assert tracking_handler != nil
      # Handler should be a function with arity 4
      assert is_function(tracking_handler.function, 4)
    end

    test "can be called multiple times without errors (idempotent)" do
      # First attach
      assert :ok = Telemetry.attach_handlers()

      # Second attach should detach first and reattach
      assert :ok = Telemetry.attach_handlers()

      # Only one handler should be attached per event
      handlers = :telemetry.list_handlers(@session_started)
      tracking_handlers = Enum.filter(handlers, fn h -> h.id == "prismatic-tracking-handler" end)
      assert length(tracking_handlers) == 1
    end
  end

  describe "detach_handlers/0" do
    test "detaches the handler" do
      :ok = Telemetry.attach_handlers()

      # Verify handler is attached
      handlers_before = :telemetry.list_handlers(@session_started)
      assert Enum.any?(handlers_before, fn h -> h.id == "prismatic-tracking-handler" end)

      # Detach
      :ok = Telemetry.detach_handlers()

      # Verify handler is detached
      handlers_after = :telemetry.list_handlers(@session_started)
      refute Enum.any?(handlers_after, fn h -> h.id == "prismatic-tracking-handler" end)
    end

    test "can be called when no handler is attached (idempotent)" do
      # First ensure handler is detached
      _ = :telemetry.detach("prismatic-tracking-handler")

      # Should not raise even if handler doesn't exist - returns {:error, :not_found} which is fine
      result = Telemetry.detach_handlers()
      assert result in [:ok, {:error, :not_found}]
    end
  end

  describe "handle_event/4" do
    test "handles session started event without error" do
      assert :ok = Telemetry.handle_event(@session_started, %{count: 1}, %{session_id: "test"}, nil)
    end

    test "handles session completed event without error" do
      assert :ok = Telemetry.handle_event(@session_completed, %{duration: 1000}, %{session_id: "test"}, nil)
    end

    test "handles fingerprint collected event without error" do
      assert :ok = Telemetry.handle_event(@fingerprint_collected, %{count: 1}, %{fingerprint: "abc123"}, nil)
    end

    test "handles trackers detected event without error" do
      assert :ok = Telemetry.handle_event(@trackers_detected, %{count: 5}, %{trackers: ["google", "facebook"]}, nil)
    end
  end

  describe "Supervisor lifecycle" do
    @tag :skip_when_app_running
    test "supervisor starts successfully without telemetry errors" do
      # This test requires the application NOT be running
      # Skip if already started by the application supervisor
      case Process.whereis(Telemetry) do
        nil ->
          # Detach handlers left from previous test
          _ = :telemetry.detach("prismatic-tracking-handler")

          # Start should succeed
          assert {:ok, pid} = Telemetry.start_link([])
          assert is_pid(pid)
          assert Process.alive?(pid)

          # Clean up
          Supervisor.stop(pid, :normal)

        _pid ->
          # Already running from application - verify it's alive
          assert Process.alive?(Process.whereis(Telemetry))
      end
    end

    @tag :skip_when_app_running
    test "can restart after stop without handler duplication" do
      # This test requires manual control over the supervisor
      # Skip if application is managing the process
      case Process.whereis(Telemetry) do
        nil ->
          # Detach handlers
          _ = :telemetry.detach("prismatic-tracking-handler")

          # First start
          {:ok, pid1} = Telemetry.start_link([])
          Supervisor.stop(pid1, :normal)
          Process.sleep(100)

          # Second start should work
          {:ok, pid2} = Telemetry.start_link([])
          assert Process.alive?(pid2)

          # Only one handler should exist
          handlers = :telemetry.list_handlers(@session_started)
          tracking_handlers = Enum.filter(handlers, fn h -> h.id == "prismatic-tracking-handler" end)
          assert length(tracking_handlers) == 1

          Supervisor.stop(pid2, :normal)

        _pid ->
          # Already running - re-attach handlers if detached by previous tests
          :ok = Telemetry.attach_handlers()

          handlers = :telemetry.list_handlers(@session_started)
          tracking_handlers = Enum.filter(handlers, fn h -> h.id == "prismatic-tracking-handler" end)
          assert length(tracking_handlers) >= 1
      end
    end
  end

  describe "telemetry event emission" do
    setup do
      :ok = Telemetry.attach_handlers()
      :ok
    end

    test "emitted events are handled without error" do
      # These should not raise
      :telemetry.execute(@session_started, %{count: 1}, %{session_id: "test-123"})
      :telemetry.execute(@session_completed, %{duration: 5000}, %{session_id: "test-123"})
      :telemetry.execute(@fingerprint_collected, %{count: 1}, %{fingerprint: "fp-xyz"})
      :telemetry.execute(@trackers_detected, %{count: 3}, %{trackers: ["google", "meta", "twitter"]})
    end
  end
end
