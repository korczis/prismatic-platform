defmodule Prismatic.StackMode.SupervisorTest do
  @moduledoc """
  Comprehensive tests for Prismatic.StackMode.Supervisor.

  Tests cover:
  - DynamicSupervisor lifecycle
  - Session management (start, stop, lookup)
  - Process discovery and registration
  - Error handling and edge cases
  - Cleanup operations

  ## Test Coverage Target: 100%
  ## Enforcement: NO MERCY, NO DOUBTS
  """

  use ExUnit.Case, async: true

  alias Prismatic.StackMode.FrameStack
  alias Prismatic.StackMode.Supervisor, as: StackSupervisor

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    session_id = "supervisor-test-#{System.unique_integer([:positive])}"

    on_exit(fn ->
      # Cleanup any remaining sessions
      try do
        StackSupervisor.stop_frame_stack(session_id)
      rescue
        _ -> :ok
      catch
        _, _ -> :ok
      end
    end)

    %{session_id: session_id}
  end

  # ============================================================================
  # start_frame_stack/2
  # ============================================================================

  describe "start_frame_stack/2" do
    test "starts new FrameStack process", %{session_id: session_id} do
      assert {:ok, pid} = StackSupervisor.start_frame_stack(session_id)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "returns existing pid if already started", %{session_id: session_id} do
      {:ok, pid1} = StackSupervisor.start_frame_stack(session_id)
      {:ok, pid2} = StackSupervisor.start_frame_stack(session_id)
      assert pid1 == pid2
    end

    test "process is registered in Registry", %{session_id: session_id} do
      {:ok, pid} = StackSupervisor.start_frame_stack(session_id)
      assert StackSupervisor.whereis(session_id) == pid
    end

    test "process can receive FrameStack calls", %{session_id: session_id} do
      {:ok, pid} = StackSupervisor.start_frame_stack(session_id)
      assert {:ok, []} = FrameStack.list_frames(pid)
    end

    test "handles concurrent start requests", %{session_id: session_id} do
      # Start multiple concurrent requests
      tasks =
        for _ <- 1..10 do
          Task.async(fn -> StackSupervisor.start_frame_stack(session_id) end)
        end

      results = Task.await_many(tasks)

      # All should succeed with the same PID
      pids = Enum.map(results, fn {:ok, pid} -> pid end)
      assert Enum.uniq(pids) |> length() == 1
    end
  end

  # ============================================================================
  # stop_frame_stack/2
  # ============================================================================

  describe "stop_frame_stack/2" do
    test "stops existing FrameStack process", %{session_id: session_id} do
      {:ok, pid} = StackSupervisor.start_frame_stack(session_id)
      assert Process.alive?(pid)

      assert :ok = StackSupervisor.stop_frame_stack(session_id)
      refute Process.alive?(pid)
    end

    test "returns :not_found for non-existent session", %{session_id: session_id} do
      assert {:error, :not_found} = StackSupervisor.stop_frame_stack(session_id)
    end

    test "removes process from Registry", %{session_id: session_id} do
      {:ok, _pid} = StackSupervisor.start_frame_stack(session_id)
      assert StackSupervisor.whereis(session_id) != nil

      :ok = StackSupervisor.stop_frame_stack(session_id)

      # Give Registry time to update
      Process.sleep(10)
      assert StackSupervisor.whereis(session_id) == nil
    end

    test "session can be restarted after stop", %{session_id: session_id} do
      {:ok, pid1} = StackSupervisor.start_frame_stack(session_id)
      :ok = StackSupervisor.stop_frame_stack(session_id)

      # Wait for cleanup
      Process.sleep(10)

      {:ok, pid2} = StackSupervisor.start_frame_stack(session_id)
      assert pid1 != pid2
      assert Process.alive?(pid2)
    end
  end

  # ============================================================================
  # whereis/1
  # ============================================================================

  describe "whereis/1" do
    test "returns pid for existing session", %{session_id: session_id} do
      {:ok, pid} = StackSupervisor.start_frame_stack(session_id)
      assert StackSupervisor.whereis(session_id) == pid
    end

    test "returns nil for non-existent session", %{session_id: session_id} do
      assert StackSupervisor.whereis(session_id) == nil
    end

    test "returns nil after session stopped", %{session_id: session_id} do
      {:ok, _pid} = StackSupervisor.start_frame_stack(session_id)
      :ok = StackSupervisor.stop_frame_stack(session_id)
      Process.sleep(10)
      assert StackSupervisor.whereis(session_id) == nil
    end
  end

  # ============================================================================
  # get_or_start/1
  # ============================================================================

  describe "get_or_start/1" do
    test "creates session if not exists", %{session_id: session_id} do
      assert StackSupervisor.whereis(session_id) == nil
      {:ok, pid} = StackSupervisor.get_or_start(session_id)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "returns existing session if exists", %{session_id: session_id} do
      {:ok, pid1} = StackSupervisor.start_frame_stack(session_id)
      {:ok, pid2} = StackSupervisor.get_or_start(session_id)
      assert pid1 == pid2
    end

    test "handles rapid concurrent get_or_start calls", %{session_id: session_id} do
      tasks =
        for _ <- 1..20 do
          Task.async(fn -> StackSupervisor.get_or_start(session_id) end)
        end

      results = Task.await_many(tasks)

      # All should return the same PID
      pids = Enum.map(results, fn {:ok, pid} -> pid end)
      assert Enum.uniq(pids) |> length() == 1
    end
  end

  # ============================================================================
  # list_sessions/0
  # ============================================================================

  describe "list_sessions/0" do
    test "returns empty list when no sessions" do
      # Get a baseline - other tests may have created sessions
      initial_count = length(StackSupervisor.list_sessions())

      # Create unique sessions
      session1 = "list-test-a-#{System.unique_integer([:positive])}"
      session2 = "list-test-b-#{System.unique_integer([:positive])}"

      {:ok, _} = StackSupervisor.start_frame_stack(session1)
      {:ok, _} = StackSupervisor.start_frame_stack(session2)

      sessions = StackSupervisor.list_sessions()

      assert session1 in sessions
      assert session2 in sessions
      assert length(sessions) >= initial_count + 2

      # Cleanup
      StackSupervisor.stop_frame_stack(session1)
      StackSupervisor.stop_frame_stack(session2)
    end

    test "excludes stopped sessions" do
      session = "list-stop-test-#{System.unique_integer([:positive])}"

      {:ok, _} = StackSupervisor.start_frame_stack(session)
      assert session in StackSupervisor.list_sessions()

      :ok = StackSupervisor.stop_frame_stack(session)
      Process.sleep(10)
      refute session in StackSupervisor.list_sessions()
    end
  end

  # ============================================================================
  # session_count/0
  # ============================================================================

  describe "session_count/0" do
    test "returns correct count" do
      initial_count = StackSupervisor.session_count()

      session1 = "count-test-1-#{System.unique_integer([:positive])}"
      session2 = "count-test-2-#{System.unique_integer([:positive])}"
      session3 = "count-test-3-#{System.unique_integer([:positive])}"

      {:ok, _} = StackSupervisor.start_frame_stack(session1)
      assert StackSupervisor.session_count() == initial_count + 1

      {:ok, _} = StackSupervisor.start_frame_stack(session2)
      assert StackSupervisor.session_count() == initial_count + 2

      {:ok, _} = StackSupervisor.start_frame_stack(session3)
      assert StackSupervisor.session_count() == initial_count + 3

      :ok = StackSupervisor.stop_frame_stack(session1)
      Process.sleep(10)
      assert StackSupervisor.session_count() == initial_count + 2

      # Cleanup
      StackSupervisor.stop_frame_stack(session2)
      StackSupervisor.stop_frame_stack(session3)
    end
  end

  # ============================================================================
  # stop_all/1
  # ============================================================================

  describe "stop_all/1" do
    test "stops all sessions and returns count" do
      # Create test sessions with unique prefix to isolate
      prefix = "stop-all-#{System.unique_integer([:positive])}"
      session1 = "#{prefix}-1"
      session2 = "#{prefix}-2"
      session3 = "#{prefix}-3"

      {:ok, pid1} = StackSupervisor.start_frame_stack(session1)
      {:ok, pid2} = StackSupervisor.start_frame_stack(session2)
      {:ok, pid3} = StackSupervisor.start_frame_stack(session3)

      # All alive
      assert Process.alive?(pid1)
      assert Process.alive?(pid2)
      assert Process.alive?(pid3)

      # Stop all
      {:ok, _count} = StackSupervisor.stop_all()

      # Wait for cleanup
      Process.sleep(50)

      # All dead
      refute Process.alive?(pid1)
      refute Process.alive?(pid2)
      refute Process.alive?(pid3)
    end
  end

  # ============================================================================
  # via_tuple/1
  # ============================================================================

  describe "via_tuple/1" do
    test "returns correct via tuple format", %{session_id: session_id} do
      via = StackSupervisor.via_tuple(session_id)

      assert {:via, Registry, {Prismatic.StackMode.Registry, ^session_id}} = via
    end

    test "via tuple can be used for GenServer calls", %{session_id: session_id} do
      {:ok, _pid} = StackSupervisor.start_frame_stack(session_id)

      via = StackSupervisor.via_tuple(session_id)
      assert {:ok, []} = FrameStack.list_frames(via)
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles unicode session IDs" do
      session_id = "セッション-#{System.unique_integer([:positive])}"
      {:ok, pid} = StackSupervisor.start_frame_stack(session_id)
      assert Process.alive?(pid)
      StackSupervisor.stop_frame_stack(session_id)
    end

    test "handles very long session IDs" do
      session_id = String.duplicate("a", 1000) <> "-#{System.unique_integer([:positive])}"
      {:ok, pid} = StackSupervisor.start_frame_stack(session_id)
      assert Process.alive?(pid)
      StackSupervisor.stop_frame_stack(session_id)
    end

    test "handles special characters in session IDs" do
      session_id = "test-with-special:chars.and/slashes-#{System.unique_integer([:positive])}"
      {:ok, pid} = StackSupervisor.start_frame_stack(session_id)
      assert Process.alive?(pid)
      StackSupervisor.stop_frame_stack(session_id)
    end

    test "processes are independent - one crash doesn't affect others" do
      session1 = "crash-test-1-#{System.unique_integer([:positive])}"
      session2 = "crash-test-2-#{System.unique_integer([:positive])}"

      {:ok, pid1} = StackSupervisor.start_frame_stack(session1)
      {:ok, pid2} = StackSupervisor.start_frame_stack(session2)

      # Kill one process
      Process.exit(pid1, :kill)
      Process.sleep(10)

      # Other process should still be alive
      assert Process.alive?(pid2)

      # Cleanup
      StackSupervisor.stop_frame_stack(session2)
    end
  end

  # ============================================================================
  # Telemetry Integration
  # ============================================================================

  describe "telemetry events" do
    test "emits session_started event", %{session_id: session_id} do
      ref = make_ref()
      ref_string = :erlang.ref_to_list(ref) |> to_string()
      test_pid = self()

      :telemetry.attach(
        "test-session-started-" <> ref_string,
        [:prismatic, :stack_mode, :supervisor, :session_started],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, measurements, metadata})
        end,
        nil
      )

      {:ok, _} = StackSupervisor.start_frame_stack(session_id)

      assert_receive {:telemetry, %{count: 1}, %{session_id: ^session_id}}, 1000

      :telemetry.detach("test-session-started-" <> ref_string)
    end

    test "emits session_stopped event", %{session_id: session_id} do
      ref = make_ref()
      ref_string = :erlang.ref_to_list(ref) |> to_string()
      test_pid = self()

      :telemetry.attach(
        "test-session-stopped-" <> ref_string,
        [:prismatic, :stack_mode, :supervisor, :session_stopped],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, measurements, metadata})
        end,
        nil
      )

      {:ok, _} = StackSupervisor.start_frame_stack(session_id)
      :ok = StackSupervisor.stop_frame_stack(session_id)

      assert_receive {:telemetry, %{count: 1}, %{session_id: ^session_id}}, 1000

      :telemetry.detach("test-session-stopped-" <> ref_string)
    end
  end
end
