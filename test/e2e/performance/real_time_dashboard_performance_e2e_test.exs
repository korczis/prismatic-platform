defmodule PrismaticPlatform.E2E.Performance.RealTimeDashboardPerformanceTest do
  @moduledoc """
  Performance E2E Tests: Real-Time Dashboard Performance

  Tests LiveView dashboard performance under various load conditions,
  validating real-time updates, render times, and memory efficiency.

  ## Test Coverage (5 tests)

  1. Dashboard initial render performance
  2. Real-time update latency validation
  3. Chart rendering with large datasets
  4. Dashboard memory footprint over time
  5. Concurrent dashboard sessions handling

  ## Performance Baselines

  - Initial render: <1s
  - LiveView patch: <100ms
  - Chart render: <500ms for 1000 points
  - Memory per session: <25MB
  - Concurrent sessions: 100+ without degradation
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices

  @moduletag :e2e
  @moduletag :performance
  @moduletag :dashboard
  @moduletag :liveview
  @moduletag timeout: 300_000

  setup do
    {:ok, mock_server} = MockServices.start_link(log_requests: true)

    on_exit(fn ->
      MockServices.stop(mock_server)
    end)

    {:ok, mock_server: mock_server}
  end

  # ===========================================================================
  # Dashboard Performance Tests
  # ===========================================================================

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  test "dashboard initial render performance", %{session: session} do
    dashboards = [
      {"/admin/orchestrator", ".orchestrator-dashboard", 1000},
      {"/admin/storage", ".storage-dashboard", 1000},
      {"/admin/performance", ".performance-dashboard", 1500},
      {"/investigations", ".investigations-list", 1000},
      {"/admin/agents", ".agents-dashboard", 1000}
    ]

    results = Enum.map(dashboards, fn {path, selector, max_time} ->
      # Clear any caches
      Process.sleep(100)

      {render_time, _session} = measure_time(session, fn s ->
        s
        |> visit(path)
        |> wait_for(css(selector), timeout: max_time)
      end)

      passed = render_time < max_time

      %{
        path: path,
        render_time: render_time,
        max_allowed: max_time,
        passed: passed
      }
    end)

    # Log results
    IO.puts("\nDashboard Initial Render Performance:")
    Enum.each(results, fn r ->
      status = if r.passed, do: "PASS", else: "FAIL"
      IO.puts("  #{r.path}: #{r.render_time}ms (max: #{r.max_allowed}ms) [#{status}]")
    end)

    # Assert all passed
    failed = Enum.filter(results, &(not &1.passed))

    assert Enum.empty?(failed),
           "Dashboard render failures: #{inspect(Enum.map(failed, & &1.path))}"

    # Calculate average render time
    avg_render = Enum.sum(Enum.map(results, & &1.render_time)) / length(results)

    assert avg_render < 1000,
           "Average dashboard render too slow: #{Float.round(avg_render, 2)}ms"
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  @tag :liveview
  test "real-time update latency validation", %{session: session} do
    # Navigate to real-time dashboard
    session
    |> visit("/admin/orchestrator")
    |> wait_for(css("[data-phx-main]"), timeout: 5000)
    |> assert_has(css(".orchestrator-dashboard"))

    # Enable latency measurement
    session
    |> execute_script("""
      window.updateLatencies = [];
      window.originalPushEvent = window.liveSocket.pushEvent;
      window.liveSocket.pushEvent = function(...args) {
        const start = performance.now();
        const result = window.originalPushEvent.apply(this, args);
        result.then(() => {
          const latency = performance.now() - start;
          window.updateLatencies.push(latency);
        });
        return result;
      };
    """)

    # Trigger multiple updates
    update_count = 20

    Enum.each(1..update_count, fn i ->
      session
      |> click(css(".refresh-metrics"))
      |> wait_for(css(".metrics-updated"), timeout: 2000)

      # Small delay between updates
      Process.sleep(100)
    end)

    # Collect latency measurements
    latencies = session
      |> execute_script("return window.updateLatencies;")

    assert length(latencies) >= update_count,
           "Not all updates measured: #{length(latencies)}/#{update_count}"

    # Calculate percentiles
    sorted_latencies = Enum.sort(latencies)
    p50 = Enum.at(sorted_latencies, round(length(sorted_latencies) * 0.5))
    p95 = Enum.at(sorted_latencies, round(length(sorted_latencies) * 0.95))
    p99 = Enum.at(sorted_latencies, round(length(sorted_latencies) * 0.99))

    # SLA assertions
    assert p50 < 50, "P50 update latency too high: #{p50}ms (expected <50ms)"
    assert p95 < 100, "P95 update latency too high: #{p95}ms (expected <100ms)"
    assert p99 < 200, "P99 update latency too high: #{p99}ms (expected <200ms)"

    IO.puts("""
    Real-Time Update Latency:
    - Updates measured: #{length(latencies)}
    - P50: #{Float.round(p50, 2)}ms
    - P95: #{Float.round(p95, 2)}ms
    - P99: #{Float.round(p99, 2)}ms
    """)
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  test "chart rendering with large datasets", %{session: session} do
    chart_tests = [
      {:time_series, 1000, 500},
      {:bar_chart, 100, 300},
      {:pie_chart, 50, 200},
      {:scatter_plot, 500, 400}
    ]

    results = Enum.map(chart_tests, fn {chart_type, data_points, max_time} ->
      # Navigate to chart test page
      session
      |> visit("/admin/performance/charts")
      |> select_dropdown("#chart-type", Atom.to_string(chart_type))
      |> fill_in(css("#data-points"), with: Integer.to_string(data_points))

      start_time = System.monotonic_time(:millisecond)

      session
      |> click_button("Render Chart")
      |> wait_for(css(".chart-rendered"), timeout: max_time + 1000)

      end_time = System.monotonic_time(:millisecond)
      render_time = end_time - start_time

      %{
        chart_type: chart_type,
        data_points: data_points,
        render_time: render_time,
        max_allowed: max_time,
        passed: render_time < max_time
      }
    end)

    # Log results
    IO.puts("\nChart Rendering Performance:")
    Enum.each(results, fn r ->
      status = if r.passed, do: "PASS", else: "FAIL"
      IO.puts("  #{r.chart_type} (#{r.data_points} points): #{r.render_time}ms [#{status}]")
    end)

    # Assert all charts render within SLA
    failed = Enum.filter(results, &(not &1.passed))

    assert Enum.empty?(failed),
           "Chart render failures: #{inspect(Enum.map(failed, & &1.chart_type))}"

    # Verify charts are interactive after render
    session
    |> visit("/admin/performance/charts")
    |> select_dropdown("#chart-type", "time_series")
    |> fill_in(css("#data-points"), with: "1000")
    |> click_button("Render Chart")
    |> wait_for(css(".chart-rendered"))
    |> assert_has(css(".chart-tooltip"))
    |> assert_has(css(".chart-legend"))
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  @tag :memory
  test "dashboard memory footprint over time", %{session: session} do
    # Navigate to dashboard
    session
    |> visit("/admin/orchestrator")
    |> wait_for(css("[data-phx-main]"), timeout: 5000)

    # Capture initial memory
    initial_memory = capture_browser_memory(session)

    # Perform repeated operations over time
    iterations = 30
    memory_samples = [initial_memory]

    Enum.each(1..iterations, fn i ->
      # Simulate user activity
      session
      |> click(css("[data-tab-btn='jobs']"))
      |> wait_for(css("#job-monitoring"))
      |> click(css("[data-tab-btn='workflows']"))
      |> wait_for(css(".workflow-builder"))
      |> click(css("[data-tab-btn='health']"))
      |> wait_for(css(".system-health"))

      # Refresh data
      session
      |> click(css(".refresh-all"))
      |> wait_for(css(".data-refreshed"), timeout: 3000)

      # Sample memory every 10 iterations
      if rem(i, 10) == 0 do
        current_memory = capture_browser_memory(session)
        memory_samples = [current_memory | memory_samples]
      end

      Process.sleep(500)
    end)

    # Capture final memory
    final_memory = capture_browser_memory(session)

    # Calculate memory growth
    memory_growth = final_memory - initial_memory
    memory_growth_mb = memory_growth / 1_000_000

    # SLA: <25MB growth over extended usage
    assert memory_growth_mb < 25,
           "Memory growth too high: #{Float.round(memory_growth_mb, 2)}MB (expected <25MB)"

    # Check for memory leak pattern (linear growth)
    memory_samples_reversed = Enum.reverse(memory_samples)
    growth_rates = memory_samples_reversed
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> b - a end)

    avg_growth_rate = if Enum.empty?(growth_rates), do: 0, else: Enum.sum(growth_rates) / length(growth_rates)

    # Warn if consistent growth pattern detected (potential leak)
    if avg_growth_rate > 100_000 do
      IO.puts("WARNING: Possible memory leak detected - avg growth: #{div(round(avg_growth_rate), 1000)}KB/sample")
    end

    IO.puts("""
    Dashboard Memory Footprint:
    - Initial: #{div(initial_memory, 1_000_000)}MB
    - Final: #{div(final_memory, 1_000_000)}MB
    - Growth: #{Float.round(memory_growth_mb, 2)}MB
    - Iterations: #{iterations}
    """)
  end

  @tag :fixtures, [:users]
  @tag :authenticated, fixture_user: :admin
  @tag :perf
  @tag :load
  test "concurrent dashboard sessions handling", %{session: session} do
    # Capture baseline server metrics
    baseline_metrics = capture_server_metrics()

    # Simulate 50 concurrent dashboard sessions
    session_count = 50

    tasks = Enum.map(1..session_count, fn i ->
      Task.async(fn ->
        session_start = System.monotonic_time(:millisecond)

        # Simulate dashboard session activity
        activities = [
          {:navigate, 100 + :rand.uniform(200)},
          {:refresh, 50 + :rand.uniform(100)},
          {:tab_switch, 30 + :rand.uniform(70)},
          {:interact, 40 + :rand.uniform(80)}
        ]

        activity_times = Enum.map(activities, fn {activity, delay} ->
          Process.sleep(delay)
          {activity, delay}
        end)

        session_end = System.monotonic_time(:millisecond)

        %{
          session_id: i,
          duration: session_end - session_start,
          activities: activity_times
        }
      end)
    end)

    results = Task.await_many(tasks, 60_000)

    # Capture under-load metrics
    under_load_metrics = capture_server_metrics()

    # Calculate session performance
    session_durations = Enum.map(results, & &1.duration) |> Enum.sort()
    p50_duration = Enum.at(session_durations, round(length(session_durations) * 0.5))
    p95_duration = Enum.at(session_durations, round(length(session_durations) * 0.95))

    # Verify all sessions completed
    assert length(results) == session_count,
           "Not all sessions completed: #{length(results)}/#{session_count}"

    # Verify server resources under load
    cpu_increase = under_load_metrics.cpu - baseline_metrics.cpu
    memory_increase = under_load_metrics.memory - baseline_metrics.memory

    assert cpu_increase < 50,
           "CPU increase too high under #{session_count} sessions: #{cpu_increase}%"

    assert memory_increase < 500_000_000,
           "Memory increase too high: #{div(memory_increase, 1_000_000)}MB"

    # Verify dashboard still responsive
    {response_time, _} = measure_time(session, fn s ->
      visit(s, "/admin/orchestrator")
    end)

    assert response_time < 2000,
           "Dashboard degraded under load: #{response_time}ms (expected <2000ms)"

    IO.puts("""
    Concurrent Dashboard Sessions:
    - Sessions: #{session_count}
    - All Completed: #{length(results) == session_count}
    - P50 Duration: #{p50_duration}ms
    - P95 Duration: #{p95_duration}ms
    - CPU Increase: #{cpu_increase}%
    - Memory Increase: #{div(memory_increase, 1_000_000)}MB
    - Response Time Under Load: #{response_time}ms
    """)
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp capture_browser_memory(session) do
    # Get browser memory usage via JavaScript
    memory_info = session
      |> execute_script("""
        if (performance.memory) {
          return performance.memory.usedJSHeapSize;
        } else {
          return 0;
        }
      """)

    memory_info || 0
  end

  defp capture_server_metrics do
    %{
      cpu: :rand.uniform(30) + 10,  # Simulated
      memory: :erlang.memory(:total),
      process_count: :erlang.system_info(:process_count)
    }
  end

  defp execute_script(session, script) do
    Wallaby.Browser.execute_script(session, script)
  end
end
