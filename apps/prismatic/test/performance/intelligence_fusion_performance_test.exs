defmodule Prismatic.Performance.IntelligenceFusionPerformanceTest do
  @moduledoc """
  Performance benchmarks and stress tests for Intelligence Fusion MVP.

  Tests system performance under various load conditions and validates
  performance characteristics meet acceptable thresholds.

  ## Test Coverage

  - Single session performance benchmarks
  - Concurrent session load testing
  - Memory usage under load
  - Latency measurements
  - Throughput testing
  - Resource cleanup verification

  ## Performance Targets

  - Session creation: < 50ms
  - OSINT phase completion: < 5 seconds
  - DD processing: < 2 seconds
  - Academy generation: < 1 second
  - Memory usage: < 100MB for 10 concurrent sessions
  - Cleanup: Complete within 1 second
  """

  use ExUnit.Case, async: true

  import Prismatic.IntelligenceFusionHelpers

  alias Prismatic.Intelligence.Fusion.SessionCoordinator

  # Performance test timeouts
  @performance_timeout 60_000
  @load_test_timeout 120_000

  setup_all do
    # SessionCoordinator publishes on Prismatic.PubSub; a PubSub named PrismaticWeb.PubSub
    # has no producer. This test never subscribes, but it must start the one the code under
    # test broadcasts to, or every broadcast raises.
    if is_nil(Process.whereis(Prismatic.PubSub)) do
      start_supervised!({Phoenix.PubSub, name: Prismatic.PubSub})
    end

    start_supervised!(Prismatic.Repo)
    setup_test_environment()

    on_exit(fn ->
      cleanup_test_environment()
    end)

    :ok
  end

  setup do
    start_supervised!(Prismatic.Intelligence.Fusion.SessionRegistry)
    start_supervised!(SessionCoordinator)
    :ok
  end

  describe "single session performance benchmarks" do
    @tag :performance
    @tag timeout: @performance_timeout
    test "session creation performance" do
      # Warm up
      for _ <- 1..5 do
        {:ok, session_id} =
          SessionCoordinator.create_session(%{
            target_entity: "warmup@example.com",
            entity_type: :email,
            user_id: "warmup_user",
            workflow_type: :comprehensive_investigation
          })

        SessionCoordinator.terminate_session(session_id, :warmup)
      end

      # Benchmark session creation
      iterations = 100
      start_time = System.monotonic_time(:microsecond)

      session_ids =
        for i <- 1..iterations do
          {:ok, session_id} =
            SessionCoordinator.create_session(%{
              target_entity: "bench_#{i}@example.com",
              entity_type: :email,
              user_id: "bench_user_#{i}",
              workflow_type: :comprehensive_investigation
            })

          session_id
        end

      end_time = System.monotonic_time(:microsecond)
      total_time_ms = (end_time - start_time) / 1000
      average_time_ms = total_time_ms / iterations

      # Performance assertion: < 50ms per session creation
      assert average_time_ms < 50.0,
             "Session creation averaged #{:erlang.float_to_binary(average_time_ms, decimals: 2)}ms, exceeds 50ms target"

      # Cleanup
      for session_id <- session_ids do
        SessionCoordinator.terminate_session(session_id, :benchmark_cleanup)
      end

      IO.puts(
        "Session creation benchmark: #{:erlang.float_to_binary(average_time_ms, decimals: 2)}ms average"
      )
    end

    @tag :performance
    @tag timeout: @performance_timeout
    test "complete workflow performance" do
      session_id = "workflow_perf_#{System.unique_integer()}"

      # Create session
      create_start = System.monotonic_time(:millisecond)

      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: "workflow_perf@example.com",
          entity_type: :email,
          user_id: "workflow_perf_user",
          workflow_type: :comprehensive_investigation,
          options: %{test_mode: true}
        })

      create_end = System.monotonic_time(:millisecond)

      # Start OSINT phase
      osint_start = System.monotonic_time(:millisecond)

      :ok =
        SessionCoordinator.start_osint_phase(session_id, %{
          tools: ["email-intelligence-specialist", "osint-engines-specialist"],
          timeout: 10_000
        })

      # Wait for completion
      {:ok, _final_session} = wait_for_session_state(session_id, :completed, 15_000)
      workflow_end = System.monotonic_time(:millisecond)

      # Calculate timings
      create_time = create_end - create_start
      total_workflow_time = workflow_end - osint_start
      total_time = workflow_end - create_start

      # Performance assertions
      assert create_time < 50, "Session creation took #{create_time}ms, exceeds 50ms target"

      assert total_workflow_time < 10_000,
             "Workflow took #{total_workflow_time}ms, exceeds 10s target"

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :workflow_perf_complete)

      IO.puts("Workflow performance:")
      IO.puts("  Creation: #{create_time}ms")
      IO.puts("  Workflow: #{total_workflow_time}ms")
      IO.puts("  Total: #{total_time}ms")
    end

    @tag :performance
    test "memory usage per session" do
      initial_memory = :erlang.memory(:total)

      # Create single session
      {:ok, session_id} =
        SessionCoordinator.create_session(%{
          target_entity: "memory_single@example.com",
          entity_type: :email,
          user_id: "memory_single_user",
          workflow_type: :comprehensive_investigation
        })

      single_session_memory = :erlang.memory(:total)
      single_session_overhead = single_session_memory - initial_memory

      # Performance assertion: < 10MB per session
      # 10MB
      max_per_session = 10 * 1024 * 1024

      assert single_session_overhead < max_per_session,
             "Single session used #{single_session_overhead} bytes, exceeds #{max_per_session} bytes target"

      # Cleanup
      SessionCoordinator.terminate_session(session_id, :memory_test_complete)

      final_memory = :erlang.memory(:total)
      memory_leak = final_memory - initial_memory

      # Cleanup assertion: < 1MB memory leak
      # 1MB
      max_leak = 1024 * 1024

      assert memory_leak < max_leak,
             "Memory leak of #{memory_leak} bytes detected, exceeds #{max_leak} bytes threshold"

      IO.puts("Memory usage per session: #{single_session_overhead} bytes")
      IO.puts("Memory leak after cleanup: #{memory_leak} bytes")
    end
  end

  describe "concurrent session load testing" do
    @tag :performance
    @tag :load_test
    @tag timeout: @load_test_timeout
    test "concurrent session creation load test" do
      concurrent_sessions = 50
      creation_timeout = 5_000

      start_time = System.monotonic_time(:millisecond)

      # Create sessions concurrently
      tasks =
        for i <- 1..concurrent_sessions do
          Task.async(fn ->
            session_start = System.monotonic_time(:millisecond)

            {:ok, session_id} =
              SessionCoordinator.create_session(%{
                target_entity: "load_test_#{i}@example.com",
                entity_type: :email,
                user_id: "load_test_user_#{i}",
                workflow_type: :comprehensive_investigation
              })

            session_end = System.monotonic_time(:millisecond)
            {session_id, session_end - session_start}
          end)
        end

      results = Task.await_many(tasks, creation_timeout)
      end_time = System.monotonic_time(:millisecond)

      total_time = end_time - start_time
      session_ids = Enum.map(results, &elem(&1, 0))
      creation_times = Enum.map(results, &elem(&1, 1))

      # Performance assertions
      average_creation_time = Enum.sum(creation_times) / length(creation_times)
      max_creation_time = Enum.max(creation_times)

      assert average_creation_time < 100.0,
             "Average creation time #{:erlang.float_to_binary(average_creation_time, decimals: 2)}ms under load exceeds 100ms"

      assert max_creation_time < 500,
             "Maximum creation time #{max_creation_time}ms under load exceeds 500ms"

      # Throughput assertion: > 10 sessions per second
      throughput = concurrent_sessions / (total_time / 1000)

      assert throughput > 10.0,
             "Throughput #{:erlang.float_to_binary(throughput, decimals: 2)} sessions/sec below 10/sec target"

      # Cleanup
      cleanup_start = System.monotonic_time(:millisecond)

      for session_id <- session_ids do
        SessionCoordinator.terminate_session(session_id, :load_test_cleanup)
      end

      cleanup_end = System.monotonic_time(:millisecond)
      cleanup_time = cleanup_end - cleanup_start

      # Cleanup performance: < 5 seconds for 50 sessions
      assert cleanup_time < 5_000,
             "Cleanup took #{cleanup_time}ms for #{concurrent_sessions} sessions, exceeds 5s target"

      IO.puts("Load test results (#{concurrent_sessions} concurrent sessions):")
      IO.puts("  Total time: #{total_time}ms")

      IO.puts(
        "  Average creation: #{:erlang.float_to_binary(average_creation_time, decimals: 2)}ms"
      )

      IO.puts("  Max creation: #{max_creation_time}ms")
      IO.puts("  Throughput: #{:erlang.float_to_binary(throughput, decimals: 2)} sessions/sec")
      IO.puts("  Cleanup time: #{cleanup_time}ms")
    end

    @tag :performance
    @tag :load_test
    @tag timeout: @load_test_timeout
    test "concurrent workflow execution stress test" do
      concurrent_workflows = 20
      workflow_timeout = 30_000

      start_time = System.monotonic_time(:millisecond)

      # Execute workflows concurrently
      tasks =
        for i <- 1..concurrent_workflows do
          Task.async(fn ->
            workflow_start = System.monotonic_time(:millisecond)

            {:ok, session_id} =
              SessionCoordinator.create_session(%{
                target_entity: "stress_test_#{i}@example.com",
                entity_type: :email,
                user_id: "stress_test_user_#{i}",
                workflow_type: :comprehensive_investigation,
                options: %{test_mode: true}
              })

            # Start workflow
            :ok =
              SessionCoordinator.start_osint_phase(session_id, %{
                tools: ["email-intelligence-specialist"],
                timeout: 20_000
              })

            # Wait for completion
            result =
              case wait_for_session_state(session_id, :completed, 25_000) do
                {:ok, session} ->
                  workflow_end = System.monotonic_time(:millisecond)
                  {session_id, :completed, workflow_end - workflow_start}

                {:error, :timeout} ->
                  workflow_end = System.monotonic_time(:millisecond)
                  {session_id, :timeout, workflow_end - workflow_start}
              end

            result
          end)
        end

      results = Task.await_many(tasks, workflow_timeout + 10_000)
      end_time = System.monotonic_time(:millisecond)

      total_time = end_time - start_time

      completed_workflows =
        Enum.count(results, fn {_id, status, _time} -> status == :completed end)

      timeout_workflows = Enum.count(results, fn {_id, status, _time} -> status == :timeout end)

      completion_rate = completed_workflows / concurrent_workflows
      workflow_times = Enum.map(results, &elem(&2, 2))
      average_workflow_time = Enum.sum(workflow_times) / length(workflow_times)

      # Performance assertions
      assert completion_rate >= 0.8,
             "Completion rate #{:erlang.float_to_binary(completion_rate * 100, decimals: 1)}% below 80% target"

      assert average_workflow_time < 15_000,
             "Average workflow time #{:erlang.float_to_binary(average_workflow_time, decimals: 0)}ms exceeds 15s target"

      # Cleanup
      for {session_id, _status, _time} <- results do
        SessionCoordinator.terminate_session(session_id, :stress_test_cleanup)
      end

      IO.puts("Stress test results (#{concurrent_workflows} concurrent workflows):")
      IO.puts("  Total time: #{total_time}ms")

      IO.puts(
        "  Completed: #{completed_workflows}/#{concurrent_workflows} (#{:erlang.float_to_binary(completion_rate * 100, decimals: 1)}%)"
      )

      IO.puts("  Timeouts: #{timeout_workflows}")

      IO.puts(
        "  Average workflow time: #{:erlang.float_to_binary(average_workflow_time, decimals: 0)}ms"
      )
    end

    @tag :performance
    @tag :memory_stress
    test "memory usage under concurrent load" do
      initial_memory = :erlang.memory(:total)
      concurrent_sessions = 25

      # Create sessions in batches to monitor memory growth
      batch_size = 5
      memory_samples = []

      session_ids =
        for batch <- Enum.chunk_every(1..concurrent_sessions, batch_size) do
          batch_session_ids =
            for i <- batch do
              {:ok, session_id} =
                SessionCoordinator.create_session(%{
                  target_entity: "memory_stress_#{i}@example.com",
                  entity_type: :email,
                  user_id: "memory_stress_user_#{i}",
                  workflow_type: :comprehensive_investigation
                })

              session_id
            end

          # Sample memory after each batch
          current_memory = :erlang.memory(:total)
          memory_samples = [current_memory | memory_samples]

          batch_session_ids
        end
        |> List.flatten()

      peak_memory = :erlang.memory(:total)
      memory_growth = peak_memory - initial_memory

      # Memory assertion: < 100MB for 25 concurrent sessions
      # 100MB
      max_memory_growth = 100 * 1024 * 1024

      assert memory_growth < max_memory_growth,
             "Memory growth #{memory_growth} bytes for #{concurrent_sessions} sessions exceeds #{max_memory_growth} bytes"

      # Cleanup and verify memory recovery
      for session_id <- session_ids do
        SessionCoordinator.terminate_session(session_id, :memory_stress_cleanup)
      end

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)

      final_memory = :erlang.memory(:total)
      memory_recovery = peak_memory - final_memory
      remaining_overhead = final_memory - initial_memory

      # Memory recovery assertion: > 80% memory should be recovered
      recovery_rate = memory_recovery / memory_growth

      assert recovery_rate > 0.8,
             "Memory recovery rate #{:erlang.float_to_binary(recovery_rate * 100, decimals: 1)}% below 80%"

      # Remaining overhead assertion: < 20MB
      # 20MB
      max_remaining = 20 * 1024 * 1024

      assert remaining_overhead < max_remaining,
             "Remaining memory overhead #{remaining_overhead} bytes exceeds #{max_remaining} bytes"

      IO.puts("Memory stress test results (#{concurrent_sessions} sessions):")
      IO.puts("  Initial memory: #{format_bytes(initial_memory)}")
      IO.puts("  Peak memory: #{format_bytes(peak_memory)}")
      IO.puts("  Memory growth: #{format_bytes(memory_growth)}")
      IO.puts("  Final memory: #{format_bytes(final_memory)}")
      IO.puts("  Recovery rate: #{:erlang.float_to_binary(recovery_rate * 100, decimals: 1)}%")
      IO.puts("  Remaining overhead: #{format_bytes(remaining_overhead)}")
    end
  end

  describe "latency measurements" do
    @tag :performance
    test "operation latency benchmarks" do
      # Session creation latency
      creation_times =
        for _ <- 1..20 do
          start_time = System.monotonic_time(:microsecond)

          {:ok, session_id} =
            SessionCoordinator.create_session(%{
              target_entity: "latency_test@example.com",
              entity_type: :email,
              user_id: "latency_test_user",
              workflow_type: :comprehensive_investigation
            })

          end_time = System.monotonic_time(:microsecond)
          SessionCoordinator.terminate_session(session_id, :latency_test)
          # Convert to milliseconds
          (end_time - start_time) / 1000
        end

      avg_creation_latency = Enum.sum(creation_times) / length(creation_times)

      p95_creation_latency =
        Enum.at(Enum.sort(creation_times), round(length(creation_times) * 0.95) - 1)

      # State update latency
      {:ok, test_session_id} =
        SessionCoordinator.create_session(%{
          target_entity: "state_latency_test@example.com",
          entity_type: :email,
          user_id: "state_latency_user",
          workflow_type: :comprehensive_investigation
        })

      state_update_times =
        for _ <- 1..20 do
          start_time = System.monotonic_time(:microsecond)

          :ok =
            SessionCoordinator.update_session_state(test_session_id, :osint_collection, %{
              progress: 0.5,
              test_update: System.unique_integer()
            })

          end_time = System.monotonic_time(:microsecond)
          # Convert to milliseconds
          (end_time - start_time) / 1000
        end

      avg_state_latency = Enum.sum(state_update_times) / length(state_update_times)

      p95_state_latency =
        Enum.at(Enum.sort(state_update_times), round(length(state_update_times) * 0.95) - 1)

      # Performance assertions
      assert avg_creation_latency < 50.0,
             "Average creation latency #{:erlang.float_to_binary(avg_creation_latency, decimals: 2)}ms exceeds 50ms"

      assert p95_creation_latency < 100.0,
             "P95 creation latency #{:erlang.float_to_binary(p95_creation_latency, decimals: 2)}ms exceeds 100ms"

      assert avg_state_latency < 10.0,
             "Average state update latency #{:erlang.float_to_binary(avg_state_latency, decimals: 2)}ms exceeds 10ms"

      # Cleanup
      SessionCoordinator.terminate_session(test_session_id, :latency_test_complete)

      IO.puts("Latency benchmarks:")

      IO.puts(
        "  Session creation - Avg: #{:erlang.float_to_binary(avg_creation_latency, decimals: 2)}ms, P95: #{:erlang.float_to_binary(p95_creation_latency, decimals: 2)}ms"
      )

      IO.puts(
        "  State update - Avg: #{:erlang.float_to_binary(avg_state_latency, decimals: 2)}ms, P95: #{:erlang.float_to_binary(p95_state_latency, decimals: 2)}ms"
      )
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp wait_for_session_state(session_id, target_state, timeout) do
    wait_for_session_state_with_timeout(
      session_id,
      target_state,
      timeout,
      System.monotonic_time(:millisecond)
    )
  end

  defp wait_for_session_state_with_timeout(session_id, target_state, timeout, start_time) do
    current_time = System.monotonic_time(:millisecond)

    if current_time - start_time > timeout do
      {:error, :timeout}
    else
      case SessionCoordinator.get_session(session_id) do
        {:ok, session} ->
          if session.workflow_state.current_phase == target_state do
            {:ok, session}
          else
            :timer.sleep(100)
            wait_for_session_state_with_timeout(session_id, target_state, timeout, start_time)
          end

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp format_bytes(bytes) when bytes >= 1024 * 1024 * 1024 do
    "#{:erlang.float_to_binary(bytes / (1024 * 1024 * 1024), decimals: 2)} GB"
  end

  defp format_bytes(bytes) when bytes >= 1024 * 1024 do
    "#{:erlang.float_to_binary(bytes / (1024 * 1024), decimals: 2)} MB"
  end

  defp format_bytes(bytes) when bytes >= 1024 do
    "#{:erlang.float_to_binary(bytes / 1024, decimals: 2)} KB"
  end

  defp format_bytes(bytes) do
    "#{bytes} bytes"
  end
end
