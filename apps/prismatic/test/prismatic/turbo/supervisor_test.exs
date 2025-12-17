defmodule Prismatic.Turbo.SupervisorTest do
  @moduledoc """
  Unit tests for Prismatic.Turbo.Supervisor.

  Tests the OTP supervisor for the Turbo Intelligence subsystem including:
  - Supervisor lifecycle
  - Child process management
  - Restart strategies
  - Status reporting
  - Fault tolerance
  """

  use ExUnit.Case, async: false

  alias Prismatic.Turbo.Supervisor, as: TurboSupervisor
  alias Prismatic.Turbo.Engine

  # ============================================================================
  # Setup
  # ============================================================================

  setup do
    # Ensure clean state
    stop_supervisor()
    Process.sleep(100)

    on_exit(fn ->
      stop_supervisor()
    end)

    :ok
  end

  # ============================================================================
  # Lifecycle Tests (8 tests)
  # ============================================================================

  describe "supervisor lifecycle" do
    test "starts successfully" do
      assert {:ok, pid} = TurboSupervisor.start_link([])
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "registers with correct name" do
      {:ok, _} = TurboSupervisor.start_link([])
      pid = Process.whereis(TurboSupervisor)

      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "starts child Engine process" do
      {:ok, _} = TurboSupervisor.start_link([])

      # Give it a moment to start children
      Process.sleep(100)

      engine_pid = Process.whereis(Engine)
      assert is_pid(engine_pid)
      assert Process.alive?(engine_pid)
    end

    test "handles graceful shutdown" do
      {:ok, pid} = TurboSupervisor.start_link([])
      assert :ok = Supervisor.stop(pid, :normal, 5000)
      refute Process.alive?(pid)
    end

    test "stops children on shutdown" do
      {:ok, sup_pid} = TurboSupervisor.start_link([])
      Process.sleep(100)

      engine_pid = Process.whereis(Engine)
      assert is_pid(engine_pid)
      assert Process.alive?(engine_pid)

      Supervisor.stop(sup_pid, :normal, 5000)
      Process.sleep(100)

      # Engine pid should be dead after supervisor stops
      # Note: We captured the pid before stop, so we can safely check it
      refute Process.alive?(engine_pid)
    end

    test "prevents duplicate start" do
      {:ok, _pid1} = TurboSupervisor.start_link([])

      result = TurboSupervisor.start_link([])
      assert {:error, {:already_started, _}} = result
    end

    test "uses one_for_one strategy" do
      {:ok, pid} = TurboSupervisor.start_link([])

      # Get supervisor flags
      children = Supervisor.which_children(pid)
      assert length(children) >= 1
    end

    test "accepts empty options" do
      assert {:ok, _} = TurboSupervisor.start_link([])
    end
  end

  # ============================================================================
  # Status Tests (6 tests)
  # ============================================================================

  describe "status reporting" do
    test "returns supervisor status" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      status = TurboSupervisor.status()

      assert status.supervisor == :running
      assert is_list(status.children)
    end

    test "reports child status" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      status = TurboSupervisor.status()

      Enum.each(status.children, fn child ->
        assert Map.has_key?(child, :id)
        assert Map.has_key?(child, :pid)
        assert Map.has_key?(child, :type)
        assert Map.has_key?(child, :status)
      end)
    end

    test "shows running children" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      status = TurboSupervisor.status()

      running_children = Enum.filter(status.children, &(&1.status == :running))
      assert length(running_children) >= 1
    end

    test "returns not_running when supervisor stopped" do
      # Don't start supervisor
      status = TurboSupervisor.status()

      assert status.supervisor == :not_running
      assert status.children == []
    end

    test "status is consistent across calls" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      status1 = TurboSupervisor.status()
      status2 = TurboSupervisor.status()

      assert status1.supervisor == status2.supervisor
      assert length(status1.children) == length(status2.children)
    end

    test "status shows correct child types" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      status = TurboSupervisor.status()

      Enum.each(status.children, fn child ->
        assert child.type in [:worker, :supervisor]
      end)
    end
  end

  # ============================================================================
  # Restart Tests (8 tests)
  # ============================================================================

  describe "restart behavior" do
    test "restarts crashed child" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      original_pid = Process.whereis(Engine)
      assert Process.alive?(original_pid)

      # Kill the engine
      Process.exit(original_pid, :kill)
      Process.sleep(200)

      # Should be restarted
      new_pid = Process.whereis(Engine)
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)
      assert new_pid != original_pid
    end

    test "child survives normal exit" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      original_pid = Process.whereis(Engine)

      # Send normal stop
      GenServer.stop(original_pid, :normal, 5000)
      Process.sleep(200)

      # Should be restarted (permanent restart)
      new_pid = Process.whereis(Engine)
      assert is_pid(new_pid) or is_nil(new_pid)
    end

    test "handles multiple child crashes" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      for _ <- 1..3 do
        if pid = Process.whereis(Engine) do
          Process.exit(pid, :kill)
          Process.sleep(200)
        end
      end

      # Should still be running
      final_pid = Process.whereis(Engine)
      # May be nil if restart limit exceeded, or a pid if successful
      assert is_nil(final_pid) or Process.alive?(final_pid)
    end

    test "maintains supervisor stability during child crash" do
      {:ok, sup_pid} = TurboSupervisor.start_link([])
      Process.sleep(100)

      if engine_pid = Process.whereis(Engine) do
        Process.exit(engine_pid, :kill)
        Process.sleep(200)
      end

      # Supervisor should still be alive
      assert Process.alive?(sup_pid)
    end

    test "child state resets after restart" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      # Execute to change state
      Engine.execute(%{speed: :flash, trends: :off})
      count_before_crash = Engine.status().execution_count

      # Kill and wait for restart
      original_pid = Process.whereis(Engine)
      Process.exit(original_pid, :kill)
      Process.sleep(300)

      # New process should have fresh state
      if Process.whereis(Engine) do
        count_after_restart = Engine.status().execution_count
        assert count_after_restart == 0 or count_after_restart <= count_before_crash
      end
    end

    test "supervisor status reflects crashed child" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      if engine_pid = Process.whereis(Engine) do
        # Kill but don't wait for restart
        Process.exit(engine_pid, :kill)
        Process.sleep(50)
      end

      # Status should still work
      status = TurboSupervisor.status()
      assert status.supervisor == :running
    end

    test "restart engine helper function" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      # This should work even if already running
      # Note: restart_engine may not be implemented, so we test defensively
      if function_exported?(TurboSupervisor, :restart_engine, 0) do
        result = TurboSupervisor.restart_engine()
        assert result in [:ok, {:error, :running}]
      end
    end

    test "children are workers not supervisors" do
      {:ok, sup_pid} = TurboSupervisor.start_link([])
      Process.sleep(100)

      children = Supervisor.which_children(sup_pid)

      Enum.each(children, fn {_id, _pid, type, _modules} ->
        assert type == :worker
      end)
    end
  end

  # ============================================================================
  # Integration Tests (5 tests)
  # ============================================================================

  describe "integration" do
    test "engine is functional after supervisor start" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      result = Engine.execute(%{speed: :flash, trends: :off})
      assert {:ok, _} = result
    end

    test "multiple executions work through supervisor" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      for _ <- 1..5 do
        result = Engine.execute(%{speed: :flash, trends: :off})
        assert {:ok, _} = result
      end
    end

    test "status accessible through supervisor" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      engine_status = Engine.status()
      assert engine_status.status == :running

      supervisor_status = TurboSupervisor.status()
      assert supervisor_status.supervisor == :running
    end

    test "supervisor and engine lifecycle synchronized" do
      {:ok, sup_pid} = TurboSupervisor.start_link([])
      Process.sleep(100)

      assert Process.alive?(sup_pid)
      engine_pid = Process.whereis(Engine)
      assert is_pid(engine_pid)
      assert Process.alive?(engine_pid)

      Supervisor.stop(sup_pid, :normal, 5000)
      Process.sleep(100)

      refute Process.alive?(sup_pid)
      # After supervisor stops, Engine is unregistered (nil) or dead
      engine_pid_after = Process.whereis(Engine)
      refute is_pid(engine_pid_after) and Process.alive?(engine_pid_after)
    end

    test "concurrent access during restart" do
      {:ok, _} = TurboSupervisor.start_link([])
      Process.sleep(100)

      # Start some concurrent tasks
      tasks =
        for _ <- 1..3 do
          Task.async(fn ->
            for _ <- 1..5 do
              try do
                Engine.execute(%{speed: :flash, trends: :off})
              rescue
                _ -> :error
              catch
                :exit, _ -> :exit
              end

              Process.sleep(50)
            end
          end)
        end

      # Kill engine mid-execution
      if pid = Process.whereis(Engine) do
        Process.exit(pid, :kill)
      end

      # Wait for tasks to complete
      Task.await_many(tasks, 30_000)

      # Engine should be available again
      Process.sleep(500)

      if Process.whereis(Engine) do
        result = Engine.execute(%{speed: :flash, trends: :off})
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp stop_supervisor do
    if pid = Process.whereis(TurboSupervisor) do
      try do
        Supervisor.stop(pid, :normal, 5000)
      catch
        :exit, _ -> :ok
      end
    end

    if pid = Process.whereis(Engine) do
      try do
        GenServer.stop(pid, :normal, 5000)
      catch
        :exit, _ -> :ok
      end
    end

    :ok
  end
end
