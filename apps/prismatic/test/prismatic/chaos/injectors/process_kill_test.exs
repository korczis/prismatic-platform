defmodule Prismatic.Chaos.Injectors.ProcessKillTest do
  @moduledoc """
  Comprehensive tests for ProcessKill chaos injector.

  Tests supervised process termination with recovery monitoring,
  MTTD/MTTR tracking, and various perturbation strategies.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Chaos.Injectors.ProcessKill
  alias Prismatic.Blackboard

  @moduletag :chaos
  @moduletag :integration

  setup do
    # Start test blackboard
    {:ok, blackboard} = Blackboard.start_link()

    # Create test process under supervision
    {:ok, supervisor} =
      Supervisor.start_link(
        [
          {Agent, fn -> %{count: 0, alive: true} end}
        ],
        strategy: :one_for_one,
        name: TestSupervisor
      )

    on_exit(fn ->
      if Process.alive?(blackboard), do: GenServer.stop(blackboard)
      if Process.alive?(supervisor), do: Supervisor.stop(supervisor)
    end)

    {:ok, %{blackboard: blackboard, supervisor: supervisor}}
  end

  describe "inject/2" do
    test "graceful_shutdown terminates process cleanly", %{blackboard: blackboard} do
      # Arrange
      {:ok, target_pid} = start_test_process()

      request = %{
        target: target_pid,
        severity: :low,
        strategy: :graceful_shutdown
      }

      # Act
      {:ok, result} = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      refute Process.alive?(target_pid)
      assert result.success
      assert result.method == :graceful_shutdown
      assert result.signal == :shutdown
      assert is_integer(result.mttd_ms)
      assert is_integer(result.mttr_ms)
      assert result.recovered
    end

    test "kill_9 force terminates process", %{blackboard: blackboard} do
      # Arrange
      {:ok, target_pid} = start_test_process()

      request = %{
        target: target_pid,
        severity: :high,
        strategy: :kill_9
      }

      # Act
      {:ok, result} = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      refute Process.alive?(target_pid)
      assert result.success
      assert result.method == :kill_9
      assert result.signal == :kill
    end

    test "supervised_restart triggers automatic recovery", %{blackboard: blackboard} do
      # Arrange
      children = Supervisor.which_children(TestSupervisor)
      [{Agent, target_pid, :worker, [Agent]}] = children

      request = %{
        target: target_pid,
        severity: :medium,
        strategy: :supervised_restart
      }

      # Act
      {:ok, result} = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      refute Process.alive?(target_pid)
      assert result.success
      assert result.recovered

      # Verify new process started
      Process.sleep(50)
      new_children = Supervisor.which_children(TestSupervisor)
      assert length(new_children) == 1
      [{Agent, new_pid, :worker, [Agent]}] = new_children
      assert new_pid != target_pid
      assert Process.alive?(new_pid)
    end

    test "calculates MTTD (Mean Time To Detect)", %{blackboard: blackboard} do
      # Arrange
      {:ok, target_pid} = start_test_process()

      request = %{
        target: target_pid,
        severity: :low,
        strategy: :graceful_shutdown
      }

      start_time = System.monotonic_time(:millisecond)

      # Act
      {:ok, result} = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      assert result.mttd_ms > 0
      # Should detect within 1 second
      assert result.mttd_ms < 1000

      # Verify detection time is reasonable
      actual_time = System.monotonic_time(:millisecond) - start_time
      assert result.mttd_ms <= actual_time
    end

    test "calculates MTTR (Mean Time To Recover)", %{blackboard: blackboard} do
      # Arrange
      children = Supervisor.which_children(TestSupervisor)
      [{Agent, target_pid, :worker, [Agent]}] = children

      request = %{
        target: target_pid,
        severity: :medium,
        strategy: :supervised_restart
      }

      # Act
      {:ok, result} = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      assert result.mttr_ms > 0
      # Should recover within 5 seconds
      assert result.mttr_ms < 5000
      assert result.recovered
    end

    test "records injection in blackboard", %{blackboard: blackboard} do
      # Arrange
      {:ok, target_pid} = start_test_process()

      request = %{
        target: target_pid,
        severity: :low,
        strategy: :graceful_shutdown
      }

      # Act
      {:ok, _result} = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      frames = Blackboard.query(blackboard, %{type: :chaos_injection})
      assert length(frames) > 0

      frame = hd(frames)
      assert frame.injector == :process_kill
      assert frame.strategy == :graceful_shutdown
      assert frame.severity == :low
    end

    test "respects severity levels", %{blackboard: blackboard} do
      # Arrange
      {:ok, target_pid} = start_test_process()

      # Act & Assert - Low severity (graceful)
      {:ok, low_result} =
        ProcessKill.inject(
          %{target: target_pid, severity: :low, strategy: :graceful_shutdown},
          blackboard: blackboard
        )

      assert low_result.method == :graceful_shutdown

      # High severity (forceful)
      {:ok, new_target} = start_test_process()

      {:ok, high_result} =
        ProcessKill.inject(
          %{target: new_target, severity: :high, strategy: :kill_9},
          blackboard: blackboard
        )

      assert high_result.method == :kill_9
    end

    test "handles already-dead process gracefully", %{blackboard: blackboard} do
      # Arrange
      {:ok, target_pid} = start_test_process()
      Process.exit(target_pid, :kill)
      Process.sleep(10)

      request = %{
        target: target_pid,
        severity: :low,
        strategy: :graceful_shutdown
      }

      # Act
      result = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      assert {:error, :process_already_dead} = result
    end

    test "validates target is a PID", %{blackboard: blackboard} do
      # Arrange
      request = %{
        target: "not_a_pid",
        severity: :low,
        strategy: :graceful_shutdown
      }

      # Act
      result = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      assert {:error, :invalid_target} = result
    end

    test "validates severity is valid", %{blackboard: blackboard} do
      # Arrange
      {:ok, target_pid} = start_test_process()

      request = %{
        target: target_pid,
        severity: :invalid_severity,
        strategy: :graceful_shutdown
      }

      # Act
      result = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      assert {:error, :invalid_severity} = result
    end
  end

  describe "cascading_failure strategy" do
    test "terminates multiple related processes", %{blackboard: blackboard} do
      # Arrange
      {:ok, parent_pid} = start_test_process()
      {:ok, child1_pid} = start_linked_process(parent_pid)
      {:ok, child2_pid} = start_linked_process(parent_pid)

      request = %{
        target: parent_pid,
        severity: :high,
        strategy: :cascading_failure
      }

      # Act
      {:ok, result} = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      Process.sleep(50)
      refute Process.alive?(parent_pid)
      refute Process.alive?(child1_pid)
      refute Process.alive?(child2_pid)

      assert result.cascaded_count >= 2
    end
  end

  describe "resource_exhaustion strategy" do
    test "gradually consumes process resources before termination", %{blackboard: blackboard} do
      # Arrange
      {:ok, target_pid} = start_test_process()

      request = %{
        target: target_pid,
        severity: :medium,
        strategy: :resource_exhaustion
      }

      # Act
      {:ok, result} = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      refute Process.alive?(target_pid)
      assert result.exhaustion_method in [:memory, :message_queue, :reductions]
      assert result.exhaustion_duration_ms > 0
    end
  end

  describe "safety checks" do
    test "refuses to kill system processes", %{blackboard: blackboard} do
      # Arrange - Try to kill the BEAM supervisor
      init_pid = Process.whereis(:init)

      request = %{
        target: init_pid,
        severity: :high,
        strategy: :kill_9
      }

      # Act
      result = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      assert {:error, :protected_process} = result
      assert Process.alive?(init_pid)
    end

    test "refuses to kill blackboard process", %{blackboard: blackboard} do
      # Arrange
      request = %{
        target: blackboard,
        severity: :high,
        strategy: :kill_9
      }

      # Act
      result = ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      assert {:error, :protected_process} = result
      assert Process.alive?(blackboard)
    end
  end

  describe "telemetry" do
    test "emits injection events", %{blackboard: blackboard} do
      # Arrange
      {:ok, target_pid} = start_test_process()

      test_pid = self()

      :telemetry.attach(
        "test-process-kill",
        [:prismatic, :chaos, :process_kill, :inject],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      request = %{
        target: target_pid,
        severity: :low,
        strategy: :graceful_shutdown
      }

      # Act
      ProcessKill.inject(request, blackboard: blackboard)

      # Assert
      assert_receive {:telemetry, _event, measurements, metadata}, 1000
      assert is_integer(measurements.duration)
      assert metadata.strategy == :graceful_shutdown
      assert metadata.severity == :low

      :telemetry.detach("test-process-kill")
    end
  end

  # Test Helpers

  defp start_test_process do
    Agent.start_link(fn -> %{test: true, alive: true} end)
  end

  defp start_linked_process(parent_pid) do
    Agent.start_link(fn ->
      Process.link(parent_pid)
      %{linked_to: parent_pid}
    end)
  end
end
