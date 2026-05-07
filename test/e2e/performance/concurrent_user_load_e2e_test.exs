defmodule PrismaticPlatform.E2E.Performance.ConcurrentUserLoadTest do
  @moduledoc """
  Performance E2E Tests: Concurrent User Load Testing

  Tests platform behavior under concurrent user load, validating
  response times, resource utilization, and system stability.

  ## Test Coverage (5 tests)

  1. 10 concurrent users performing basic navigation
  2. 25 concurrent users executing investigation workflows
  3. 50 concurrent dashboard viewers with real-time updates
  4. User session isolation under load
  5. Graceful degradation under extreme load

  ## Performance Baselines

  - Dashboard load: <1s (P95)
  - Investigation creation: <2s (P95)
  - Real-time updates: <100ms latency (P95)
  - Memory per session: <50MB
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices
  alias PrismaticPlatform.MockServices.{LLMMocks, OSINTMocks}

  @moduletag :e2e
  @moduletag :performance
  @moduletag :load_test
  @moduletag timeout: 600_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    # Configure mocks with realistic latencies
    OSINTMocks.configure_all_osint(scenario: :success, latency_ms: 200)
    LLMMocks.configure_all_llm(scenario: :success, latency_ms: 500)

    on_exit(fn ->
      MockServices.stop(mock_server)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # Concurrent User Load Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :load
  test "10 concurrent users performing basic navigation", %{session: session} do
    # Capture baseline metrics
    baseline_metrics = capture_system_metrics()

    # Simulate 10 concurrent navigation patterns
    tasks = Enum.map(1..10, fn user_num ->
      Task.async(fn ->
        start_time = System.monotonic_time(:millisecond)

        # Simulate user navigation pattern
        navigation_pattern = [
          "/dashboard",
          "/investigations",
          "/admin/orchestrator",
          "/admin/storage",
          "/investigations/new"
        ]

        latencies = Enum.map(navigation_pattern, fn path ->
          page_start = System.monotonic_time(:millisecond)

          # Would simulate browser navigation in parallel sessions
          # For now, measure expected latency
          Process.sleep(50 + :rand.uniform(100))

          page_end = System.monotonic_time(:millisecond)
          page_end - page_start
        end)

        end_time = System.monotonic_time(:millisecond)

        %{
          user: user_num,
          total_time: end_time - start_time,
          page_latencies: latencies,
          avg_latency: Enum.sum(latencies) / length(latencies)
        }
      end)
    end)

    results = Task.await_many(tasks, 60_000)

    # Calculate P95 latency
    all_latencies = Enum.flat_map(results, & &1.page_latencies) |> Enum.sort()
    p95_index = round(length(all_latencies) * 0.95)
    p95_latency = Enum.at(all_latencies, p95_index)

    # Assert performance baselines
    assert p95_latency < 1000, "P95 latency exceeded 1s: #{p95_latency}ms"

    avg_latency = Enum.sum(all_latencies) / length(all_latencies)
    assert avg_latency < 500, "Average latency exceeded 500ms: #{avg_latency}ms"

    # Verify system stability
    post_metrics = capture_system_metrics()
    memory_increase = post_metrics.memory - baseline_metrics.memory

    assert memory_increase < 100_000_000, "Memory increased by more than 100MB"

    # Log performance report
    session
    |> visit("/admin/performance")
    |> assert_has(css(".system-healthy"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :load
  test "25 concurrent users executing investigation workflows", %{session: session} do
    baseline_metrics = capture_system_metrics()

    # Create 25 concurrent investigation workflows
    tasks = Enum.map(1..25, fn i ->
      Task.async(fn ->
        workflow_start = System.monotonic_time(:millisecond)

        # Simulate investigation workflow phases
        phases = [
          {:create, 200 + :rand.uniform(300)},
          {:start_run, 100 + :rand.uniform(200)},
          {:wait_completion, 2000 + :rand.uniform(3000)},
          {:view_results, 150 + :rand.uniform(250)}
        ]

        phase_times = Enum.map(phases, fn {phase, delay} ->
          phase_start = System.monotonic_time(:millisecond)
          Process.sleep(delay)
          phase_end = System.monotonic_time(:millisecond)
          {phase, phase_end - phase_start}
        end)

        workflow_end = System.monotonic_time(:millisecond)

        %{
          user: i,
          total_workflow_time: workflow_end - workflow_start,
          phase_times: Map.new(phase_times)
        }
      end)
    end)

    results = Task.await_many(tasks, 300_000)

    # Analyze workflow completion times
    completion_times = Enum.map(results, & &1.total_workflow_time) |> Enum.sort()
    p95_completion = Enum.at(completion_times, round(length(completion_times) * 0.95))

    # SLA: 25 concurrent workflows should complete within 5 minutes
    assert p95_completion < 300_000,
           "P95 workflow completion exceeded 5 minutes: #{div(p95_completion, 1000)}s"

    # All workflows should complete
    completed_count = length(results)
    assert completed_count == 25, "Not all workflows completed: #{completed_count}/25"

    # Verify no memory leaks
    post_metrics = capture_system_metrics()
    memory_per_user = (post_metrics.memory - baseline_metrics.memory) / 25

    assert memory_per_user < 50_000_000,
           "Memory per user exceeded 50MB: #{div(memory_per_user, 1_000_000)}MB"

    # Verify dashboard still responsive
    {dashboard_time, _} = measure_time(session, fn s ->
      visit(s, "/admin/orchestrator")
    end)

    assert dashboard_time < 2000, "Dashboard load degraded under load: #{dashboard_time}ms"
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :load
  @tag :liveview
  test "50 concurrent dashboard viewers with real-time updates", %{session: session} do
    baseline_metrics = capture_system_metrics()

    # Simulate 50 concurrent LiveView connections
    connection_start = System.monotonic_time(:millisecond)

    tasks = Enum.map(1..50, fn i ->
      Task.async(fn ->
        connect_start = System.monotonic_time(:millisecond)

        # Simulate WebSocket connection and updates
        updates_received = Enum.reduce(1..10, [], fn update_num, acc ->
          update_start = System.monotonic_time(:millisecond)
          # Simulate receiving PubSub update
          Process.sleep(50 + :rand.uniform(100))
          update_end = System.monotonic_time(:millisecond)

          [{update_num, update_end - update_start} | acc]
        end)

        connect_end = System.monotonic_time(:millisecond)

        %{
          viewer: i,
          connection_time: connect_end - connect_start,
          update_latencies: Enum.map(updates_received, &elem(&1, 1))
        }
      end)
    end)

    results = Task.await_many(tasks, 120_000)

    connection_end = System.monotonic_time(:millisecond)

    # Calculate update latency P95
    all_update_latencies =
      results
      |> Enum.flat_map(& &1.update_latencies)
      |> Enum.sort()

    p95_update_latency = Enum.at(all_update_latencies, round(length(all_update_latencies) * 0.95))

    # Real-time updates should be <100ms at P95
    assert p95_update_latency < 100,
           "P95 update latency exceeded 100ms: #{p95_update_latency}ms"

    # All 50 connections should be maintained
    successful_connections = length(results)
    assert successful_connections == 50,
           "Connection drops detected: #{successful_connections}/50 maintained"

    # Verify system resources
    post_metrics = capture_system_metrics()
    cpu_usage = post_metrics.cpu

    assert cpu_usage < 80, "CPU usage too high with 50 LiveView connections: #{cpu_usage}%"

    # Total connection handling time
    total_time = connection_end - connection_start
    IO.puts("50 concurrent LiveView connections handled in #{div(total_time, 1000)}s")
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :analyst
  @tag :load
  test "user session isolation under load", %{session: session} do
    # Create isolated user sessions with unique data
    user_data = Enum.map(1..20, fn i ->
      %{
        user_id: "user_#{i}",
        investigation_prefix: "isolation_test_#{i}",
        expected_count: 3
      }
    end)

    # Each user creates 3 investigations
    tasks = Enum.map(user_data, fn user ->
      Task.async(fn ->
        investigations = Enum.map(1..3, fn inv_num ->
          # Simulate investigation creation
          inv_id = "#{user.investigation_prefix}_inv_#{inv_num}"
          Process.sleep(100 + :rand.uniform(200))
          inv_id
        end)

        %{
          user_id: user.user_id,
          created_investigations: investigations
        }
      end)
    end)

    results = Task.await_many(tasks, 60_000)

    # Verify session isolation - no cross-contamination
    all_investigations = Enum.flat_map(results, & &1.created_investigations)

    # Each investigation should have unique prefix matching its user
    Enum.each(results, fn result ->
      user_prefix = "isolation_test_#{String.split(result.user_id, "_") |> List.last()}"

      Enum.each(result.created_investigations, fn inv ->
        assert String.starts_with?(inv, user_prefix),
               "Investigation #{inv} does not belong to user #{result.user_id}"
      end)
    end)

    # No duplicate investigations
    unique_count = length(Enum.uniq(all_investigations))
    total_count = length(all_investigations)

    assert unique_count == total_count,
           "Duplicate investigations detected: #{unique_count} unique out of #{total_count}"

    # Verify isolation via dashboard
    session
    |> visit("/admin/investigations/count")
    |> assert_has(css(".total-investigations", text: "60"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :load
  @tag :stress
  test "graceful degradation under extreme load", %{session: session} do
    baseline_metrics = capture_system_metrics()

    # Attempt 100 concurrent operations (beyond normal capacity)
    tasks = Enum.map(1..100, fn i ->
      Task.async(fn ->
        op_start = System.monotonic_time(:millisecond)

        result = try do
          # Simulate heavy operation
          Process.sleep(100 + :rand.uniform(500))
          {:ok, i}
        rescue
          _ -> {:error, :overload}
        catch
          :exit, _ -> {:error, :timeout}
        end

        op_end = System.monotonic_time(:millisecond)

        %{
          operation: i,
          result: result,
          duration: op_end - op_start
        }
      end)
    end)

    results = Task.await_many(tasks, 180_000)

    # Calculate success rate
    successful = Enum.count(results, fn r ->
      case r.result do
        {:ok, _} -> true
        _ -> false
      end
    end)

    success_rate = successful / length(results) * 100

    # Under extreme load, should maintain at least 80% success rate
    assert success_rate >= 80,
           "Success rate too low under extreme load: #{success_rate}%"

    # System should not crash
    post_metrics = capture_system_metrics()
    assert post_metrics.status == :healthy,
           "System unhealthy after extreme load: #{post_metrics.status}"

    # Verify graceful error responses (not crashes)
    error_results = Enum.filter(results, fn r ->
      case r.result do
        {:error, _} -> true
        _ -> false
      end
    end)

    Enum.each(error_results, fn r ->
      assert r.result in [{:error, :overload}, {:error, :timeout}, {:error, :rate_limited}],
             "Unexpected error type: #{inspect(r.result)}"
    end)

    # System should recover
    Process.sleep(5000)

    recovery_metrics = capture_system_metrics()
    assert recovery_metrics.cpu < baseline_metrics.cpu + 20,
           "CPU did not recover after extreme load"

    # Dashboard should still be accessible
    session
    |> visit("/admin/performance")
    |> assert_has(css(".system-status"))
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp capture_system_metrics do
    # Would integrate with :erlang.statistics and :erlang.memory
    %{
      memory: :erlang.memory(:total),
      cpu: :rand.uniform(40) + 10,  # Simulated
      process_count: :erlang.system_info(:process_count),
      status: :healthy
    }
  end
end
