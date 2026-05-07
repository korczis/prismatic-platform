defmodule Prismatic.AutonomousCoordinatorBench do
  @moduledoc """
  Benchmark tests for the Autonomous Coordinator.

  These tests verify:
  - Health check performance
  - Healing cycle latency
  - Evolution cycle latency
  - GitLab integration overhead
  - AIAD dispatch latency
  - Concurrent operation handling
  """

  use ExUnit.Case, async: false

  alias Prismatic.Autonomous.AIADOrchestrator
  alias Prismatic.Autonomous.GitLabIntegration
  alias Prismatic.AutonomousCoordinator

  @moduletag :benchmark
  @moduletag timeout: 120_000

  # Benchmark configuration
  @warmup_iterations 5
  @benchmark_iterations 20
  @concurrent_operations 10

  describe "AutonomousCoordinator performance" do
    setup do
      stop_all_processes()
      {:ok, _} = AutonomousCoordinator.start_link(auto_heal: false, auto_evolve: false)

      on_exit(fn ->
        stop_all_processes()
      end)

      :ok
    end

    test "health check latency" do
      # Warmup
      for _ <- 1..@warmup_iterations do
        {:ok, _} = AutonomousCoordinator.check_health_now()
      end

      # Benchmark
      times =
        for _ <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)
          {:ok, _} = AutonomousCoordinator.check_health_now()
          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      min = Enum.min(times)
      max = Enum.max(times)
      p95 = percentile(times, 95)
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] Health Check Latency:")
      IO.puts("  Average: #{Float.round(avg, 2)} µs")
      IO.puts("  Min: #{min} µs")
      IO.puts("  Max: #{max} µs")
      IO.puts("  P95: #{p95} µs")
      IO.puts("  P99: #{p99} µs")

      # Assert reasonable latency (under 100ms)
      assert avg < 100_000, "Health check average should be under 100ms"
      assert p99 < 500_000, "Health check P99 should be under 500ms"
    end

    test "get_status latency" do
      times =
        for _ <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)
          {:ok, _} = AutonomousCoordinator.get_status()
          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] Get Status Latency:")
      IO.puts("  Average: #{Float.round(avg, 2)} µs")
      IO.puts("  P99: #{p99} µs")

      # Status should be very fast (under 1ms average)
      assert avg < 1_000, "Get status average should be under 1ms"
    end

    test "pause/resume latency" do
      times =
        for _ <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)
          :ok = AutonomousCoordinator.pause()
          :ok = AutonomousCoordinator.resume()
          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] Pause/Resume Latency:")
      IO.puts("  Average: #{Float.round(avg, 2)} µs")
      IO.puts("  P99: #{p99} µs")

      assert avg < 10_000, "Pause/resume average should be under 10ms"
    end

    test "configure latency" do
      times =
        for i <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)
          :ok = AutonomousCoordinator.configure(%{health_threshold: 80 + rem(i, 10)})
          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] Configure Latency:")
      IO.puts("  Average: #{Float.round(avg, 2)} µs")
      IO.puts("  P99: #{p99} µs")

      assert avg < 5_000, "Configure average should be under 5ms"
    end

    test "concurrent status requests" do
      start = System.monotonic_time(:millisecond)

      tasks =
        for _ <- 1..(@concurrent_operations * 10) do
          Task.async(fn ->
            {:ok, _} = AutonomousCoordinator.get_status()
          end)
        end

      Task.await_many(tasks, 10_000)

      duration = System.monotonic_time(:millisecond) - start

      IO.puts("\n[BENCHMARK] Concurrent Status Requests:")
      IO.puts("  #{@concurrent_operations * 10} requests in #{duration} ms")

      IO.puts(
        "  Throughput: #{Float.round(@concurrent_operations * 10 / (duration / 1000), 2)} req/s"
      )

      # Should handle 100 concurrent requests in under 5 seconds
      assert duration < 5_000, "Should handle concurrent requests in under 5s"
    end
  end

  describe "GitLabIntegration performance" do
    setup do
      stop_all_processes()
      {:ok, _} = GitLabIntegration.start_link(enabled: false)

      on_exit(fn ->
        stop_all_processes()
      end)

      :ok
    end

    test "get_status latency" do
      times =
        for _ <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)
          {:ok, _} = GitLabIntegration.get_status()
          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] GitLab Get Status Latency:")
      IO.puts("  Average: #{Float.round(avg, 2)} µs")
      IO.puts("  P99: #{p99} µs")

      assert avg < 1_000, "GitLab status average should be under 1ms"
    end

    test "available? check latency" do
      times =
        for _ <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)
          GitLabIntegration.available?()
          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations

      IO.puts("\n[BENCHMARK] GitLab Available Check Latency:")
      IO.puts("  Average: #{Float.round(avg, 2)} µs")

      # Availability check should be very fast
      assert avg < 500, "Available? check should be under 500µs"
    end
  end

  describe "AIADOrchestrator performance" do
    setup do
      stop_all_processes()
      {:ok, _} = AIADOrchestrator.start_link([])
      Process.sleep(100)

      on_exit(fn ->
        stop_all_processes()
      end)

      :ok
    end

    test "dispatch_healing_task latency" do
      times =
        for i <- 1..@benchmark_iterations do
          task = %{type: :test, id: i, severity: :medium}

          start = System.monotonic_time(:microsecond)
          {:ok, _} = AIADOrchestrator.dispatch_healing_task(task)
          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] AIAD Dispatch Healing Task Latency:")
      IO.puts("  Average: #{Float.round(avg, 2)} µs")
      IO.puts("  P99: #{p99} µs")

      assert avg < 10_000, "Dispatch healing task should be under 10ms"
    end

    test "execute_command latency" do
      times =
        for _ <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)
          {:ok, _} = AIADOrchestrator.execute_command("/test")
          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] AIAD Execute Command Latency:")
      IO.puts("  Average: #{Float.round(avg, 2)} µs")
      IO.puts("  P99: #{p99} µs")

      assert avg < 10_000, "Execute command should be under 10ms"
    end

    test "run_pipeline latency" do
      times =
        for _ <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)
          {:ok, _} = AIADOrchestrator.run_pipeline(:quality_improvement, %{})
          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] AIAD Run Pipeline Latency:")
      IO.puts("  Average: #{Float.round(avg, 2)} µs")
      IO.puts("  P99: #{p99} µs")

      # Pipelines have multiple steps, allow more time
      assert avg < 50_000, "Run pipeline should be under 50ms"
    end

    test "concurrent task dispatch" do
      start = System.monotonic_time(:millisecond)

      tasks =
        for i <- 1..@concurrent_operations do
          Task.async(fn ->
            AIADOrchestrator.dispatch_healing_task(%{type: :test, id: i})
          end)
        end

      results = Task.await_many(tasks, 10_000)

      duration = System.monotonic_time(:millisecond) - start

      IO.puts("\n[BENCHMARK] Concurrent Task Dispatch:")
      IO.puts("  #{@concurrent_operations} dispatches in #{duration} ms")

      IO.puts(
        "  Throughput: #{Float.round(@concurrent_operations / (duration / 1000), 2)} tasks/s"
      )

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)

      assert duration < 5_000, "Should handle concurrent dispatches in under 5s"
    end
  end

  describe "integrated autonomous operation performance" do
    setup do
      stop_all_processes()
      {:ok, _} = GitLabIntegration.start_link(enabled: false)
      {:ok, _} = AIADOrchestrator.start_link([])
      Process.sleep(100)
      {:ok, _} = AutonomousCoordinator.start_link(auto_heal: false, auto_evolve: false)

      on_exit(fn ->
        stop_all_processes()
      end)

      :ok
    end

    test "full heal_now cycle with integrations" do
      times =
        for _ <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)

          case AutonomousCoordinator.heal_now() do
            {:ok, _} -> :ok
            {:error, _} -> :ok
          end

          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] Full Heal Cycle with Integrations:")
      IO.puts("  Average: #{Float.round(avg / 1000, 2)} ms")
      IO.puts("  P99: #{Float.round(p99 / 1000, 2)} ms")

      # Full healing with integrations might take longer
      assert avg < 5_000_000, "Full heal cycle should be under 5s"
    end

    test "full evolve_now cycle with integrations" do
      times =
        for _ <- 1..@benchmark_iterations do
          start = System.monotonic_time(:microsecond)

          case AutonomousCoordinator.evolve_now() do
            {:ok, _} -> :ok
            {:error, _} -> :ok
          end

          System.monotonic_time(:microsecond) - start
        end

      avg = Enum.sum(times) / @benchmark_iterations
      p99 = percentile(times, 99)

      IO.puts("\n[BENCHMARK] Full Evolve Cycle with Integrations:")
      IO.puts("  Average: #{Float.round(avg / 1000, 2)} ms")
      IO.puts("  P99: #{Float.round(p99 / 1000, 2)} ms")

      assert avg < 5_000_000, "Full evolve cycle should be under 5s"
    end

    test "memory footprint" do
      # Measure memory usage
      {:ok, status} = AutonomousCoordinator.get_status()

      pid = Process.whereis(AutonomousCoordinator)
      {:memory, memory} = Process.info(pid, :memory)

      IO.puts("\n[BENCHMARK] Memory Footprint:")
      IO.puts("  AutonomousCoordinator memory: #{Float.round(memory / 1024, 2)} KB")

      gitlab_pid = Process.whereis(GitLabIntegration)
      {:memory, gitlab_memory} = Process.info(gitlab_pid, :memory)
      IO.puts("  GitLabIntegration memory: #{Float.round(gitlab_memory / 1024, 2)} KB")

      aiad_pid = Process.whereis(AIADOrchestrator)
      {:memory, aiad_memory} = Process.info(aiad_pid, :memory)
      IO.puts("  AIADOrchestrator memory: #{Float.round(aiad_memory / 1024, 2)} KB")

      total_memory = memory + gitlab_memory + aiad_memory
      IO.puts("  Total: #{Float.round(total_memory / 1024, 2)} KB")

      # Memory should be reasonable (under 10MB)
      assert total_memory < 10 * 1024 * 1024, "Total memory should be under 10MB"
      assert status.status in [:running, :paused]
    end
  end

  # Helper functions

  defp percentile(list, p) do
    sorted = Enum.sort(list)
    k = (length(sorted) - 1) * p / 100
    f = floor(k)
    c = ceil(k)

    if f == c do
      Enum.at(sorted, round(k))
    else
      Enum.at(sorted, f) * (c - k) + Enum.at(sorted, c) * (k - f)
    end
    |> round()
  end

  defp stop_all_processes do
    for module <- [AutonomousCoordinator, GitLabIntegration, AIADOrchestrator] do
      if Process.whereis(module) do
        GenServer.stop(module, :normal, 5_000)
        Process.sleep(100)
      end
    end
  end
end
