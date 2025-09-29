defmodule PrismaticWeb.EnterprisePerformanceTest do
  @moduledoc """
  Performance and load tests for Enterprise routes.

  Tests system behavior under various load conditions:
  - Response time measurements
  - Memory usage monitoring
  - Concurrent user simulation
  - Data processing throughput
  - Chart rendering performance
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  import PrismaticWeb.EnterpriseTestFactories
  import PrismaticWeb.EnterpriseTestHelpers

  @tag :performance
  describe "response time benchmarks" do
    test "route loading performance", %{conn: conn} do
      routes = [
        {"/enterprise/consolidation", "Consolidation"},
        {"/enterprise/financial", "Financial"},
        {"/enterprise/revenue", "Revenue"},
        {"/enterprise/risk", "Risk"},
        {"/enterprise/market", "Market"},
        {"/enterprise/dependencies", "Dependencies"}
      ]

      # Measure loading time for each route
      performance_results =
        Enum.map(routes, fn {route, name} ->
          {_view, duration} =
            measure_performance(fn ->
              {:ok, view, html} = live(conn, route)
              assert html =~ name
              view
            end)

          {route, duration}
        end)

      # Log performance results
      Enum.each(performance_results, fn {route, duration} ->
        IO.puts("Route #{route}: #{duration}ms")
      end)

      # All routes should load within performance threshold
      Enum.each(performance_results, fn {route, duration} ->
        assert duration < 1500, "Route #{route} took #{duration}ms, expected < 1500ms"
      end)

      # Calculate average performance
      avg_duration =
        performance_results
        |> Enum.map(fn {_route, duration} -> duration end)
        |> Enum.sum()
        |> div(length(performance_results))

      assert avg_duration < 1000, "Average load time #{avg_duration}ms, expected < 1000ms"
    end

    test "chart data generation performance", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial")

      # Generate large datasets
      dataset_sizes = [100, 500, 1000, 2000, 5000]

      performance_results =
        Enum.map(dataset_sizes, fn size ->
          large_data =
            Enum.map(1..size, fn i ->
              %{
                timestamp: DateTime.add(DateTime.utc_now(), -i * 3600),
                value: :rand.uniform(1000),
                category: "Category #{rem(i, 10)}"
              }
            end)

          {_result, duration} =
            measure_performance(fn ->
              send(view.pid, {:chart_data_update, large_data})
              render(view)
            end)

          {size, duration}
        end)

      # Log chart performance results
      Enum.each(performance_results, fn {size, duration} ->
        IO.puts("Chart data size #{size}: #{duration}ms")
      end)

      # Performance should scale sub-linearly
      Enum.each(performance_results, fn {size, duration} ->
        # 0.1ms per data point + 100ms base
        max_expected = size * 0.1 + 100

        assert duration <= max_expected,
               "Chart processing #{size} points took #{duration}ms, expected <= #{max_expected}ms"
      end)
    end

    test "real-time update performance", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")

      # Measure rapid update processing
      update_counts = [10, 50, 100, 200]

      performance_results =
        Enum.map(update_counts, fn count ->
          {_result, duration} =
            measure_performance(fn ->
              Enum.each(1..count, fn _i ->
                revenue_data = %{
                  total_revenue: :rand.uniform(10_000_000),
                  monthly_growth: :rand.uniform(50),
                  timestamp: DateTime.utc_now()
                }

                send(view.pid, {:revenue_update, revenue_data})
              end)

              render(view)
            end)

          {count, duration}
        end)

      # Log update performance
      Enum.each(performance_results, fn {count, duration} ->
        IO.puts("#{count} updates: #{duration}ms (#{Float.round(duration / count, 2)}ms per update)")
      end)

      # Updates should be processed efficiently
      Enum.each(performance_results, fn {count, duration} ->
        per_update = duration / count
        assert per_update <= 5.0, "Per-update time #{per_update}ms, expected <= 5ms"
      end)
    end
  end

  @tag :performance
  describe "memory usage monitoring" do
    test "memory consumption under load", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/consolidation")

      # Measure initial memory
      initial_memory = :erlang.process_info(view.pid, :memory)[:memory]

      # Perform memory-intensive operations
      operation_counts = [10, 50, 100, 200]

      memory_results =
        Enum.map(operation_counts, fn count ->
          # Generate large consolidation results
          large_results = %{
            czech_registries: generate_test_metrics(count * 10),
            legacy_systems: generate_test_metrics(count * 5),
            dependency_mapping: generate_test_metrics(count * 20),
            risk_assessment: generate_test_metrics(count * 8)
          }

          send(view.pid, {:consolidation_completed, large_results})

          # Force garbage collection
          :erlang.garbage_collect(view.pid)

          current_memory = :erlang.process_info(view.pid, :memory)[:memory]
          memory_growth = current_memory - initial_memory

          {count, memory_growth}
        end)

      # Log memory usage
      Enum.each(memory_results, fn {count, memory} ->
        memory_mb = Float.round(memory / 1024 / 1024, 2)
        IO.puts("#{count} operations: #{memory_mb}MB memory growth")
      end)

      # Memory growth should be reasonable
      Enum.each(memory_results, fn {count, memory} ->
        # 50KB per operation
        max_memory_per_op = 50_000

        assert memory <= count * max_memory_per_op,
               "Memory growth #{memory} bytes for #{count} operations exceeds limit"
      end)
    end

    test "memory leak detection", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/financial")

      # Measure memory before operations
      initial_memory = :erlang.process_info(view.pid, :memory)[:memory]

      # Perform operations that should not accumulate memory
      Enum.each(1..100, fn _i ->
        # Operations that should be garbage collected
        send(view.pid, {:temporary_data, generate_test_metrics(100)})
        send(view.pid, {:chart_refresh})
        render(view)
      end)

      # Force multiple garbage collections
      Enum.each(1..5, fn _i ->
        :erlang.garbage_collect(view.pid)
        :timer.sleep(10)
      end)

      final_memory = :erlang.process_info(view.pid, :memory)[:memory]
      memory_growth = final_memory - initial_memory

      # Memory should not grow significantly after GC
      # 500KB
      max_acceptable_growth = 500_000

      assert memory_growth <= max_acceptable_growth,
             "Memory leak detected: #{memory_growth} bytes growth after operations"
    end
  end

  @tag :performance
  describe "concurrent user simulation" do
    test "multiple users on same route", %{conn: conn} do
      user_counts = [5, 10, 20, 30]

      performance_results =
        Enum.map(user_counts, fn user_count ->
          {_result, duration} =
            measure_performance(fn ->
              # Simulate multiple concurrent users
              tasks =
                Enum.map(1..user_count, fn i ->
                  Task.async(fn ->
                    {:ok, view, html} = live(conn, ~p"/enterprise/financial")
                    assert html =~ "Financial Intelligence"

                    # Perform user interactions
                    view |> element("[phx-click='refresh_data']") |> render_click()

                    # Export data
                    view
                    |> element("[phx-click='export_financial_report']")
                    |> render_click(%{"format" => "pdf"})

                    render(view)
                  end)
                end)

              # Wait for all users to complete
              Task.await_many(tasks, 10_000)
            end)

          {user_count, duration}
        end)

      # Log concurrent user performance
      Enum.each(performance_results, fn {users, duration} ->
        per_user = Float.round(duration / users, 2)
        IO.puts("#{users} concurrent users: #{duration}ms total (#{per_user}ms per user)")
      end)

      # Performance should scale reasonably
      Enum.each(performance_results, fn {users, duration} ->
        # 500ms per user + 1s base
        max_duration = users * 500 + 1000

        assert duration <= max_duration,
               "#{users} users took #{duration}ms, expected <= #{max_duration}ms"
      end)
    end

    test "users across different routes", %{conn: conn} do
      routes = [
        "/enterprise/consolidation",
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market",
        "/enterprise/dependencies"
      ]

      {_result, duration} =
        measure_performance(fn ->
          # Create users on all routes simultaneously
          tasks =
            Enum.flat_map(routes, fn route ->
              Enum.map(1..5, fn _i ->
                Task.async(fn ->
                  {:ok, view, html} = live(conn, route)
                  assert html =~ "Enterprise"

                  # Perform route-specific interactions
                  case route do
                    "/enterprise/revenue" ->
                      view |> element("[phx-click='refresh_revenue_data']") |> render_click()

                    "/enterprise/risk" ->
                      view |> element("[phx-click='refresh_assessment']") |> render_click()

                    "/enterprise/market" ->
                      view |> element("[phx-click='refresh_market_data']") |> render_click()

                    "/enterprise/dependencies" ->
                      view |> element("[phx-click='refresh_dependencies']") |> render_click()

                    _ ->
                      view |> element("[phx-click='refresh_data']") |> render_click()
                  end

                  render(view)
                end)
              end)
            end)

          # Wait for all to complete
          Task.await_many(tasks, 15_000)
        end)

      total_users = length(routes) * 5
      per_user_time = Float.round(duration / total_users, 2)

      IO.puts("#{total_users} users across #{length(routes)} routes: #{duration}ms (#{per_user_time}ms per user)")

      # Should handle distributed load efficiently
      assert duration <= 8000, "Distributed load took #{duration}ms, expected <= 8000ms"
      assert per_user_time <= 300, "Per-user time #{per_user_time}ms, expected <= 300ms"
    end
  end

  @tag :performance
  describe "data processing throughput" do
    test "large dataset processing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/dependencies")

      dataset_sizes = [1000, 5000, 10_000, 20_000]

      throughput_results =
        Enum.map(dataset_sizes, fn size ->
          # Generate large dependency dataset
          large_dataset =
            Enum.map(1..size, fn i ->
              %{
                id: i,
                name: "Dependency #{i}",
                type: Enum.random(["External Service", "Internal Service", "Infrastructure"]),
                risk_level: Enum.random(["low", "medium", "high", "critical"]),
                business_impact: Enum.random(["low", "medium", "high", "critical"]),
                failure_probability: :rand.uniform(100),
                dependencies: Enum.map(1..3, fn j -> "Dep #{i}-#{j}" end)
              }
            end)

          {_result, duration} =
            measure_performance(fn ->
              send(view.pid, {:dependency_bulk_update, large_dataset})
              render(view)
            end)

          # items per second
          throughput = size / (duration / 1000)
          {size, duration, throughput}
        end)

      # Log throughput results
      Enum.each(throughput_results, fn {size, duration, throughput} ->
        IO.puts("#{size} items: #{duration}ms (#{Float.round(throughput, 1)} items/sec)")
      end)

      # Throughput should meet minimum requirements
      Enum.each(throughput_results, fn {_size, _duration, throughput} ->
        assert throughput >= 100, "Throughput #{throughput} items/sec, expected >= 100/sec"
      end)
    end

    test "real-time update processing rate", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/market")

      # Test sustained update rates
      # updates per second
      update_rates = [10, 50, 100, 200]

      rate_results =
        Enum.map(update_rates, fn target_rate ->
          # Run for 2 seconds
          update_count = target_rate * 2
          # milliseconds between updates
          interval = 1000 / target_rate

          {_result, duration} =
            measure_performance(fn ->
              Enum.each(1..update_count, fn i ->
                market_update = %{
                  market_size: 45_000_000_000 + i * 1_000_000,
                  growth_rate: 8.7 + (:rand.uniform() - 0.5),
                  market_share: 12.3 + (:rand.uniform() - 0.5),
                  timestamp: DateTime.utc_now()
                }

                send(view.pid, {:market_update, market_update})

                # Control update rate
                if i < update_count do
                  :timer.sleep(trunc(interval))
                end
              end)

              render(view)
            end)

          actual_rate = update_count / (duration / 1000)
          {target_rate, actual_rate, duration}
        end)

      # Log rate processing results
      Enum.each(rate_results, fn {target, actual, duration} ->
        IO.puts("Target #{target}/s: Actual #{Float.round(actual, 1)}/s (#{duration}ms total)")
      end)

      # Should handle reasonable update rates
      Enum.each(rate_results, fn {target, actual, _duration} ->
        # Allow 10% tolerance
        assert actual >= target * 0.9,
               "Actual rate #{actual}/s below target #{target}/s"
      end)
    end
  end

  @tag :performance
  describe "chart rendering performance" do
    test "chart update performance with varying data sizes", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/enterprise/revenue")

      data_point_counts = [50, 200, 500, 1000, 2000]

      chart_results =
        Enum.map(data_point_counts, fn point_count ->
          # Generate chart data
          chart_data = %{
            labels: Enum.map(1..point_count, &"Point #{&1}"),
            datasets: [
              %{
                label: "Performance Test Data",
                data: Enum.map(1..point_count, fn _i -> :rand.uniform(1000) end),
                backgroundColor: "rgba(59, 130, 246, 0.6)"
              }
            ]
          }

          {_result, duration} =
            measure_performance(fn ->
              send(view.pid, {:chart_update, chart_data})
              render(view)
            end)

          {point_count, duration}
        end)

      # Log chart rendering performance
      Enum.each(chart_results, fn {points, duration} ->
        per_point = Float.round(duration / points, 3)
        IO.puts("#{points} chart points: #{duration}ms (#{per_point}ms per point)")
      end)

      # Chart updates should be efficient
      Enum.each(chart_results, fn {points, duration} ->
        # 0.5ms per point + 100ms base
        max_duration = points * 0.5 + 100

        assert duration <= max_duration,
               "Chart with #{points} points took #{duration}ms, expected <= #{max_duration}ms"
      end)
    end

    test "multiple simultaneous chart updates", %{conn: conn} do
      routes_with_charts = [
        "/enterprise/financial",
        "/enterprise/revenue",
        "/enterprise/risk",
        "/enterprise/market"
      ]

      {_result, duration} =
        measure_performance(fn ->
          # Create views for all chart routes
          views =
            Enum.map(routes_with_charts, fn route ->
              {:ok, view, _html} = live(conn, route)
              view
            end)

          # Send chart updates to all views simultaneously
          tasks =
            Enum.map(views, fn view ->
              Task.async(fn ->
                chart_data = chart_data_factory(:revenue_trends)
                send(view.pid, {:chart_update, chart_data})
                render(view)
              end)
            end)

          # Wait for all chart updates to complete
          Task.await_many(tasks, 5000)
        end)

      chart_count = length(routes_with_charts)
      per_chart = Float.round(duration / chart_count, 2)

      IO.puts("#{chart_count} simultaneous chart updates: #{duration}ms (#{per_chart}ms per chart)")

      # Should handle concurrent chart updates efficiently
      assert duration <= 3000, "Concurrent chart updates took #{duration}ms, expected <= 3000ms"
      assert per_chart <= 800, "Per-chart time #{per_chart}ms, expected <= 800ms"
    end
  end
end
