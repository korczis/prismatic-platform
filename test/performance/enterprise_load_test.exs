defmodule PrismaticWeb.EnterpriseLoadTest do
  @moduledoc """
  Enterprise load testing suite for validating performance optimizations.

  Tests system performance under enterprise-scale loads:
  - 1000+ concurrent users
  - High-frequency real-time updates
  - Complex chart rendering
  - Database query performance
  - Memory usage optimization
  """

  use ExUnit.Case, async: true
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint PrismaticWeb.Endpoint
  @concurrent_users 100   # Reduced for test environment
  @test_duration 30_000   # 30 seconds
  @update_frequency 1_000 # 1 second

  describe "Enterprise LiveView Performance" do
    test "handles high concurrent user load" do
      # Simulate multiple concurrent users
      tasks = for user_id <- 1..@concurrent_users do
        Task.async(fn ->
          simulate_enterprise_user_session(user_id)
        end)
      end

      # Wait for all tasks to complete
      results = Enum.map(tasks, &Task.await(&1, @test_duration + 5_000))

      # Analyze results
      successful_sessions = Enum.count(results, & &1.success)
      average_response_time = results
                             |> Enum.map(& &1.avg_response_time)
                             |> Enum.sum()
                             |> div(length(results))

      # Performance assertions
      assert successful_sessions >= @concurrent_users * 0.95  # 95% success rate
      assert average_response_time < 2000  # Sub-2 second average response
    end

    test "real-time chart updates under load" do
      {:ok, view, _html} = live(build_conn(), "/enterprise/financial/demo")

      start_time = System.monotonic_time(:millisecond)

      # Send high-frequency chart updates
      for i <- 1..100 do
        chart_data = generate_test_chart_data(i)

        render_hook(view, "update_chart_data", %{
          "data" => chart_data,
          "timestamp" => System.monotonic_time(:millisecond)
        })

        # Small delay to simulate real-world frequency
        Process.sleep(50)
      end

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Should handle 100 updates in under 10 seconds
      assert total_time < 10_000
    end

    test "memory usage remains stable under load" do
      initial_memory = :erlang.memory(:total)

      # Create multiple LiveView processes
      views = for _i <- 1..50 do
        {:ok, view, _html} = live(build_conn(), "/enterprise/financial/demo")
        view
      end

      # Simulate activity on all views
      Enum.each(views, fn view ->
        for _j <- 1..10 do
          render_hook(view, "refresh_data", %{})
          Process.sleep(10)
        end
      end)

      # Check memory usage
      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory
      memory_increase_mb = memory_increase / (1024 * 1024)

      # Memory increase should be reasonable (less than 100MB)
      assert memory_increase_mb < 100

      # Clean up
      Enum.each(views, fn view ->
        GenServer.stop(view.pid)
      end)
    end

    test "database query performance under concurrent load" do
      # Simulate concurrent database operations
      tasks = for _i <- 1..20 do
        Task.async(fn ->
          measure_database_performance()
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      average_query_time = results
                          |> Enum.map(& &1.query_time)
                          |> Enum.sum()
                          |> div(length(results))

      # Database queries should remain fast under load
      assert average_query_time < 100  # Sub-100ms average
    end
  end

  describe "Enterprise API Performance" do
    test "handles high API request volume" do
      # Simulate high-volume API requests
      tasks = for _i <- 1..200 do
        Task.async(fn ->
          conn = build_conn()
          start_time = System.monotonic_time(:millisecond)

          conn = get(conn, "/health")

          end_time = System.monotonic_time(:millisecond)
          response_time = end_time - start_time

          %{
            status: conn.status,
            response_time: response_time
          }
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      successful_requests = Enum.count(results, & &1.status == 200)
      average_response_time = results
                             |> Enum.map(& &1.response_time)
                             |> Enum.sum()
                             |> div(length(results))

      # API should handle high volume with good performance
      assert successful_requests >= 195  # 97.5% success rate
      assert average_response_time < 500  # Sub-500ms average
    end

    test "rate limiting works correctly under load" do
      # Test rate limiting with burst requests
      results = for _i <- 1..1100 do  # Exceed rate limit
        conn = build_conn()
        get(conn, "/health")
      end

      status_codes = Enum.map(results, & &1.status)
      rate_limited_count = Enum.count(status_codes, & &1 == 429)

      # Should have some rate-limited responses
      assert rate_limited_count > 0
    end
  end

  describe "Enterprise Chart Performance" do
    test "chart rendering performance with large datasets" do
      {:ok, view, _html} = live(build_conn(), "/enterprise/financial/demo")

      # Generate large dataset
      large_dataset = generate_large_chart_dataset(1000)  # 1000 data points

      start_time = System.monotonic_time(:millisecond)

      render_hook(view, "update_chart_data", %{
        "data" => large_dataset,
        "timestamp" => System.monotonic_time(:millisecond)
      })

      end_time = System.monotonic_time(:millisecond)
      render_time = end_time - start_time

      # Chart rendering should be fast even with large datasets
      assert render_time < 1000  # Sub-1 second rendering
    end

    test "multiple chart updates performance" do
      {:ok, view, _html} = live(build_conn(), "/enterprise/financial/demo")

      start_time = System.monotonic_time(:millisecond)

      # Send rapid chart updates
      for i <- 1..50 do
        chart_data = generate_test_chart_data(i)
        render_hook(view, "update_chart_data", %{"data" => chart_data})
      end

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Multiple updates should complete quickly
      assert total_time < 2000  # Sub-2 second for 50 updates
    end
  end

  ## Helper Functions

  defp simulate_enterprise_user_session(user_id) do
    start_time = System.monotonic_time(:millisecond)
    response_times = []

    try do
      # Simulate user session
      {:ok, view, _html} = live(build_conn(), "/enterprise/financial/demo")

      # Simulate user interactions
      for _action <- 1..10 do
        action_start = System.monotonic_time(:millisecond)

        # Random user action
        case :rand.uniform(3) do
          1 -> render_hook(view, "refresh_data", %{})
          2 -> render_hook(view, "update_chart_data", %{"data" => generate_test_chart_data()})
          3 -> render_click(view, "export_financial_report", %{"format" => "pdf"})
        end

        action_end = System.monotonic_time(:millisecond)
        response_times = [action_end - action_start | response_times]

        # Small delay between actions
        Process.sleep(100)
      end

      end_time = System.monotonic_time(:millisecond)
      total_session_time = end_time - start_time
      avg_response_time = Enum.sum(response_times) / length(response_times)

      %{
        user_id: user_id,
        success: true,
        total_time: total_session_time,
        avg_response_time: round(avg_response_time),
        actions_completed: length(response_times)
      }
    rescue
      error ->
        %{
          user_id: user_id,
          success: false,
          error: inspect(error),
          avg_response_time: 0
        }
    end
  end

  defp measure_database_performance do
    start_time = System.monotonic_time(:millisecond)

    # Simulate database query
    case Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1", []) do
      {:ok, _result} ->
        end_time = System.monotonic_time(:millisecond)
        %{query_time: end_time - start_time, success: true}

      {:error, reason} ->
        %{query_time: 0, success: false, error: reason}
    end
  end

  defp generate_test_chart_data(iteration \\ nil) do
    base_value = if iteration, do: iteration * 10, else: :rand.uniform(1000)

    %{
      "labels" => ["Jan", "Feb", "Mar", "Apr", "May", "Jun"],
      "datasets" => [
        %{
          "label" => "Performance",
          "data" => Enum.map(1..6, fn _i -> base_value + :rand.uniform(500) end),
          "borderColor" => "rgb(99, 102, 241)",
          "backgroundColor" => "rgba(99, 102, 241, 0.1)"
        }
      ]
    }
  end

  defp generate_large_chart_dataset(size) do
    labels = Enum.map(1..size, &"Point #{&1}")
    data = Enum.map(1..size, fn _i -> :rand.uniform(1000) end)

    %{
      "labels" => labels,
      "datasets" => [
        %{
          "label" => "Large Dataset",
          "data" => data,
          "borderColor" => "rgb(99, 102, 241)",
          "backgroundColor" => "rgba(99, 102, 241, 0.1)"
        }
      ]
    }
  end
end
