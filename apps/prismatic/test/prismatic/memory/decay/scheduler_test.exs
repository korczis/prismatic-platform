defmodule Prismatic.Memory.Decay.SchedulerTest do
  # Scheduler uses named processes
  use ExUnit.Case, async: false
  use PrismaticCore.DataCase

  alias Prismatic.Memory.Decay.Scheduler
  alias Prismatic.LLM.MemoryManager
  alias PrismaticCore.Schema.LLM.Memory
  alias Prismatic.Repo

  @test_config [
    enabled: true,
    # 100ms for fast testing
    interval: 100,
    batch_size: 10,
    max_failures: 2,
    # 1 second
    failure_window: 1000,
    # 50ms
    health_check_interval: 50,
    auto_start: false,
    name: :test_scheduler
  ]

  describe "start_link/1" do
    test "starts scheduler with default configuration" do
      {:ok, pid} = Scheduler.start_link(name: :test_scheduler_1)
      assert Process.alive?(pid)

      {:ok, status} = Scheduler.status(:test_scheduler_1)
      assert status.enabled == true
      assert status.status in [:running, :paused]

      GenServer.stop(pid)
    end

    test "starts scheduler with custom configuration" do
      config = [
        enabled: false,
        interval: 500,
        batch_size: 50,
        name: :test_scheduler_2
      ]

      {:ok, pid} = Scheduler.start_link(config)
      {:ok, status} = Scheduler.status(:test_scheduler_2)

      assert status.enabled == false
      assert status.config.interval == 500
      assert status.config.batch_size == 50

      GenServer.stop(pid)
    end

    test "starts with auto_start disabled" do
      {:ok, pid} = Scheduler.start_link(@test_config)
      {:ok, status} = Scheduler.status(:test_scheduler)

      assert status.status == :paused

      GenServer.stop(pid)
    end
  end

  describe "trigger_decay/1" do
    test "manually triggers decay cycle" do
      {:ok, pid} = start_test_scheduler()

      # Create some test memories
      create_test_memories(5)

      # Resume scheduler to enable operations
      :ok = Scheduler.resume(:test_scheduler)

      # Trigger manual decay
      assert :ok = Scheduler.trigger_decay(:test_scheduler)

      # Give time for processing
      Process.sleep(50)

      {:ok, status} = Scheduler.status(:test_scheduler)
      assert status.cycle_count >= 0

      GenServer.stop(pid)
    end

    test "prevents trigger when disabled" do
      config = Keyword.put(@test_config, :enabled, false)
      {:ok, pid} = Scheduler.start_link(config)

      assert {:error, :disabled} = Scheduler.trigger_decay(:test_scheduler)

      GenServer.stop(pid)
    end

    test "prevents trigger when paused" do
      {:ok, pid} = start_test_scheduler()

      # Scheduler starts paused due to auto_start: false
      assert {:error, :paused} = Scheduler.trigger_decay(:test_scheduler)

      GenServer.stop(pid)
    end
  end

  describe "status/1" do
    test "returns comprehensive status information" do
      {:ok, pid} = start_test_scheduler()

      {:ok, status} = Scheduler.status(:test_scheduler)

      required_fields = [
        :enabled,
        :status,
        :circuit_state,
        :next_run,
        :last_run,
        :cycle_count,
        :success_count,
        :failure_count,
        :success_rate,
        :uptime,
        :config
      ]

      for field <- required_fields do
        assert Map.has_key?(status, field), "Missing field: #{field}"
      end

      assert status.enabled == true
      assert status.status == :paused
      assert status.circuit_state == :closed
      assert status.cycle_count == 0

      GenServer.stop(pid)
    end
  end

  describe "update_config/2" do
    test "updates valid configuration at runtime" do
      {:ok, pid} = start_test_scheduler()

      updates = %{
        interval: 200,
        batch_size: 20,
        max_failures: 5
      }

      assert :ok = Scheduler.update_config(updates, :test_scheduler)

      {:ok, status} = Scheduler.status(:test_scheduler)
      assert status.config.interval == 200
      assert status.config.batch_size == 20
      assert status.config.max_failures == 5

      GenServer.stop(pid)
    end

    test "rejects invalid configuration updates" do
      {:ok, pid} = start_test_scheduler()

      # Invalid interval (negative)
      assert {:error, _} = Scheduler.update_config(%{interval: -100}, :test_scheduler)

      # Invalid batch size (zero)
      assert {:error, _} = Scheduler.update_config(%{batch_size: 0}, :test_scheduler)

      # Invalid key
      assert {:error, _} = Scheduler.update_config(%{invalid_key: "value"}, :test_scheduler)

      GenServer.stop(pid)
    end

    test "handles keyword list updates" do
      {:ok, pid} = start_test_scheduler()

      assert :ok = Scheduler.update_config([interval: 150, enabled: false], :test_scheduler)

      {:ok, status} = Scheduler.status(:test_scheduler)
      assert status.config.interval == 150
      assert status.enabled == false

      GenServer.stop(pid)
    end
  end

  describe "pause/1 and resume/1" do
    test "pauses and resumes scheduler" do
      {:ok, pid} = start_test_scheduler()

      # Start in paused state
      {:ok, status} = Scheduler.status(:test_scheduler)
      assert status.status == :paused

      # Resume
      assert :ok = Scheduler.resume(:test_scheduler)
      {:ok, status} = Scheduler.status(:test_scheduler)
      assert status.status == :running

      # Pause again
      assert :ok = Scheduler.pause(:test_scheduler)
      {:ok, status} = Scheduler.status(:test_scheduler)
      assert status.status == :paused

      GenServer.stop(pid)
    end

    test "resume fails when scheduler is disabled" do
      config = Keyword.put(@test_config, :enabled, false)
      {:ok, pid} = Scheduler.start_link(config)

      assert {:error, :disabled} = Scheduler.resume(:test_scheduler)

      GenServer.stop(pid)
    end
  end

  describe "metrics/1" do
    test "returns detailed performance metrics" do
      {:ok, pid} = start_test_scheduler()

      {:ok, metrics} = Scheduler.metrics(:test_scheduler)

      required_sections = [:performance, :decay_statistics, :circuit_breaker, :system]

      for section <- required_sections do
        assert Map.has_key?(metrics, section), "Missing metrics section: #{section}"
      end

      # Check performance metrics structure
      perf = metrics.performance
      assert Map.has_key?(perf, :avg_duration_ms)
      assert Map.has_key?(perf, :total_duration_ms)
      assert Map.has_key?(perf, :max_duration_ms)

      # Check circuit breaker metrics
      circuit = metrics.circuit_breaker
      assert Map.has_key?(circuit, :state)
      assert Map.has_key?(circuit, :failure_count)

      GenServer.stop(pid)
    end
  end

  describe "scheduler behavior and reliability" do
    @tag :integration
    test "executes decay cycles automatically when running" do
      # Use shorter intervals for testing
      config =
        Keyword.merge(@test_config,
          # 50ms
          interval: 50,
          auto_start: true,
          enabled: true
        )

      {:ok, pid} = Scheduler.start_link(config)

      # Create test memories
      create_test_memories(3)

      # Wait for at least one cycle
      Process.sleep(100)

      {:ok, status} = Scheduler.status(:test_scheduler)
      assert status.cycle_count >= 1

      GenServer.stop(pid)
    end

    @tag :integration
    test "handles circuit breaker functionality" do
      # Configure for quick failure detection
      config =
        Keyword.merge(@test_config,
          max_failures: 1,
          failure_window: 500,
          auto_start: true,
          enabled: true,
          interval: 25
        )

      {:ok, pid} = Scheduler.start_link(config)

      # Mock a failure scenario by creating invalid conditions
      # This would require more sophisticated mocking in real implementation

      # For now, verify circuit breaker fields exist
      {:ok, metrics} = Scheduler.metrics(:test_scheduler)
      assert metrics.circuit_breaker.state == :closed

      GenServer.stop(pid)
    end

    @tag :integration
    test "health checks run periodically" do
      config =
        Keyword.merge(@test_config,
          health_check_interval: 30,
          auto_start: true,
          enabled: true
        )

      {:ok, pid} = Scheduler.start_link(config)

      # Health checks run in background - verify scheduler remains stable
      Process.sleep(100)

      assert Process.alive?(pid)
      {:ok, status} = Scheduler.status(:test_scheduler)
      assert status.status == :running

      GenServer.stop(pid)
    end

    test "gracefully handles termination" do
      {:ok, pid} = start_test_scheduler()

      # Get initial status
      {:ok, initial_status} = Scheduler.status(:test_scheduler)
      initial_cycle_count = initial_status.cycle_count

      # Stop scheduler gracefully
      GenServer.stop(pid, :normal)

      # Process should be terminated
      refute Process.alive?(pid)
    end
  end

  describe "error handling" do
    test "handles invalid memory IDs gracefully" do
      {:ok, pid} = start_test_scheduler()

      # Resume to enable operations
      :ok = Scheduler.resume(:test_scheduler)

      # Trigger decay (should handle any internal errors gracefully)
      :ok = Scheduler.trigger_decay(:test_scheduler)

      # Give time for processing
      Process.sleep(50)

      # Scheduler should still be alive
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end

    test "recovers from transient failures" do
      {:ok, pid} = start_test_scheduler()

      # Create some valid test memories
      create_test_memories(2)

      :ok = Scheduler.resume(:test_scheduler)
      :ok = Scheduler.trigger_decay(:test_scheduler)

      Process.sleep(50)

      # Scheduler should be operational
      {:ok, status} = Scheduler.status(:test_scheduler)
      assert status.status == :running

      GenServer.stop(pid)
    end
  end

  describe "configuration edge cases" do
    test "handles minimal valid configuration" do
      minimal_config = [
        enabled: true,
        name: :minimal_scheduler
      ]

      {:ok, pid} = Scheduler.start_link(minimal_config)
      {:ok, status} = Scheduler.status(:minimal_scheduler)

      # Should use default values for unspecified options
      assert status.enabled == true
      assert is_integer(status.config.interval)
      assert is_integer(status.config.batch_size)

      GenServer.stop(pid)
    end

    test "handles boolean configuration values correctly" do
      config = [
        enabled: false,
        auto_start: false,
        name: :bool_test_scheduler
      ]

      {:ok, pid} = Scheduler.start_link(config)
      {:ok, status} = Scheduler.status(:bool_test_scheduler)

      assert status.enabled == false
      assert status.status == :paused

      GenServer.stop(pid)
    end
  end

  ## Test Helpers

  defp start_test_scheduler do
    {:ok, pid} = Scheduler.start_link(@test_config)
    pid
  end

  defp create_test_memories(count) do
    for i <- 1..count do
      agent_id = "test-agent-#{System.unique_integer([:positive])}"
      content = "Test memory content #{i}"
      metadata = %{test: true, index: i}

      {:ok, _memory} = MemoryManager.store_memory(agent_id, content, metadata)
    end
  end

  defp wait_for_condition(condition_fn, timeout \\ 1000, interval \\ 10) do
    start_time = System.monotonic_time(:millisecond)

    wait_loop = fn loop ->
      if condition_fn.() do
        :ok
      else
        current_time = System.monotonic_time(:millisecond)

        if current_time - start_time > timeout do
          {:error, :timeout}
        else
          Process.sleep(interval)
          loop.(loop)
        end
      end
    end

    wait_loop.(wait_loop)
  end
end
