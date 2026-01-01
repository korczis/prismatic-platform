# Simple Web App Metrics Example
#
# This example demonstrates how to integrate the Prismatic Metrics System
# into a simple web application with automatic request tracking, business
# metrics, and a real-time dashboard.
#
# Run with: mix run apps/prismatic_web/examples/metrics/simple_web_app.exs
#
# This is a conceptual example - adapt for your actual Phoenix application.

defmodule SimpleWebAppMetrics do
  @moduledoc """
  Example: Integrating metrics into a simple web application.

  This module demonstrates:
  1. Automatic request latency tracking via Plug
  2. Business metric recording
  3. Real-time dashboard data
  4. Health check with trend analysis
  """

  alias PrismaticWeb.Metrics.HistoryManager

  # ===========================================================================
  # Step 1: Plug for Automatic Request Metrics
  # ===========================================================================

  defmodule Plugs.RequestMetrics do
    @moduledoc """
    Automatically records latency for all HTTP requests.

    Add to your router:
        plug SimpleWebAppMetrics.Plugs.RequestMetrics
    """

    import Plug.Conn

    def init(opts), do: opts

    def call(conn, _opts) do
      start_time = System.monotonic_time(:microsecond)

      register_before_send(conn, fn conn ->
        duration_ms = (System.monotonic_time(:microsecond) - start_time) / 1000

        HistoryManager.record_metric(:request_latency, duration_ms, %{
          method: conn.method,
          path: conn.request_path,
          status: conn.status
        })

        # Also record error if 5xx
        if conn.status >= 500 do
          HistoryManager.record_metric(:request_errors, 1, %{
            path: conn.request_path,
            status: conn.status
          })
        end

        conn
      end)
    end
  end

  # ===========================================================================
  # Step 2: Business Metrics Module
  # ===========================================================================

  defmodule BusinessMetrics do
    @moduledoc """
    Domain-specific metrics with consistent naming and context.
    """

    alias PrismaticWeb.Metrics.HistoryManager

    # User actions
    def record_signup(source \\ "organic") do
      HistoryManager.record_metric(:user_signups, 1, %{source: source})
    end

    def record_login(user_id, success?) do
      HistoryManager.record_metric(:user_logins, 1, %{
        user_id: user_id,
        success: success?
      })
    end

    # Product actions
    def record_page_view(page, user_id \\ nil) do
      HistoryManager.record_metric(:page_views, 1, %{
        page: page,
        user_id: user_id,
        anonymous: is_nil(user_id)
      })
    end

    def record_search(query, results_count) do
      HistoryManager.record_metric(:search_queries, 1, %{
        query_length: String.length(query),
        results_count: results_count,
        has_results: results_count > 0
      })
    end

    # Revenue
    def record_purchase(amount, currency \\ "USD") do
      HistoryManager.record_metric(:purchase_amount, amount, %{
        currency: currency
      })
    end
  end

  # ===========================================================================
  # Step 3: Dashboard Data Provider
  # ===========================================================================

  defmodule DashboardData do
    @moduledoc """
    Provides formatted data for real-time dashboards.
    """

    alias PrismaticWeb.Metrics.HistoryManager

    def get_overview do
      {:ok, summary} = HistoryManager.get_all_metrics_summary()

      %{
        latency: format_latency(Map.get(summary, :request_latency, %{})),
        traffic: format_traffic(summary),
        errors: format_errors(Map.get(summary, :request_errors, %{})),
        business: format_business(summary)
      }
    end

    defp format_latency(stats) when map_size(stats) > 0 do
      %{
        current: Map.get(stats, :current, 0),
        average: Float.round(Map.get(stats, :avg, 0.0), 2),
        p95_approx: Map.get(stats, :max, 0) * 0.95,  # Simplified
        status: latency_status(Map.get(stats, :avg, 0.0))
      }
    end
    defp format_latency(_), do: %{current: 0, average: 0, p95_approx: 0, status: :unknown}

    defp latency_status(avg) when avg < 100, do: :excellent
    defp latency_status(avg) when avg < 500, do: :good
    defp latency_status(avg) when avg < 1000, do: :warning
    defp latency_status(_), do: :critical

    defp format_traffic(summary) do
      page_views = Map.get(summary, :page_views, %{})
      %{
        total_requests: Map.get(page_views, :count, 0),
        # Simplified - would calculate from timestamps in production
        requests_per_minute: 0
      }
    end

    defp format_errors(stats) when map_size(stats) > 0 do
      %{
        total: Map.get(stats, :count, 0),
        rate: 0.0  # Would calculate against total requests
      }
    end
    defp format_errors(_), do: %{total: 0, rate: 0.0}

    defp format_business(summary) do
      %{
        signups: Map.get(summary, :user_signups, %{}) |> Map.get(:count, 0),
        logins: Map.get(summary, :user_logins, %{}) |> Map.get(:count, 0),
        revenue: Map.get(summary, :purchase_amount, %{}) |> Map.get(:current, 0)
      }
    end

    def get_latency_trend do
      case HistoryManager.analyze_trends(:request_latency) do
        {:ok, analysis} ->
          %{
            direction: analysis.trend.direction,
            confidence: Float.round(analysis.trend.confidence * 100, 1),
            uncertainty: Float.round(analysis.nabla_analysis.uncertainty * 100, 1),
            recommendations: analysis.recommendations
          }
        {:error, reason} ->
          %{error: reason}
      end
    end

    def get_chart_data(metric_name, limit \\ 50) do
      case HistoryManager.get_recent_history(metric_name, limit: limit) do
        {:ok, history} ->
          history
          |> Enum.reverse()
          |> Enum.map(fn entry ->
            %{
              timestamp: DateTime.to_unix(entry.timestamp, :millisecond),
              value: entry.value
            }
          end)
        {:error, _} -> []
      end
    end
  end

  # ===========================================================================
  # Step 4: Health Check
  # ===========================================================================

  defmodule HealthCheck do
    @moduledoc """
    Health check based on metrics analysis.
    """

    alias PrismaticWeb.Metrics.HistoryManager

    @thresholds %{
      request_latency: %{warning: 500, critical: 1000},
      request_errors: %{warning: 10, critical: 50}
    }

    def check do
      metrics_status = check_metrics()
      trend_status = check_trends()

      overall = determine_overall_status([metrics_status, trend_status])

      %{
        status: overall,
        metrics: metrics_status,
        trends: trend_status,
        timestamp: DateTime.utc_now()
      }
    end

    defp check_metrics do
      Enum.reduce(@thresholds, %{status: :healthy}, fn {metric, thresholds}, acc ->
        case HistoryManager.get_recent_history(metric, limit: 1) do
          {:ok, [%{value: value} | _]} ->
            status = cond do
              value >= thresholds.critical -> :critical
              value >= thresholds.warning -> :warning
              true -> :healthy
            end
            Map.put(acc, metric, %{value: value, status: status})
            |> update_overall_status(status)

          _ ->
            acc
        end
      end)
    end

    defp check_trends do
      case HistoryManager.analyze_trends(:request_latency) do
        {:ok, %{trend: %{direction: :increasing, slope: slope}}} when slope > 0.1 ->
          %{status: :warning, message: "Latency trending upward"}
        {:ok, %{nabla_analysis: %{uncertainty: unc}}} when unc > 0.5 ->
          %{status: :warning, message: "High uncertainty in metrics"}
        {:ok, _} ->
          %{status: :healthy}
        {:error, _} ->
          %{status: :unknown, message: "Insufficient data"}
      end
    end

    defp update_overall_status(acc, :critical), do: Map.put(acc, :status, :critical)
    defp update_overall_status(%{status: :critical} = acc, _), do: acc
    defp update_overall_status(acc, :warning), do: Map.put(acc, :status, :warning)
    defp update_overall_status(acc, _), do: acc

    defp determine_overall_status(statuses) do
      cond do
        Enum.any?(statuses, &(&1.status == :critical)) -> :critical
        Enum.any?(statuses, &(&1.status == :warning)) -> :warning
        Enum.any?(statuses, &(&1.status == :unknown)) -> :unknown
        true -> :healthy
      end
    end
  end

  # ===========================================================================
  # Demo: Simulate Application Activity
  # ===========================================================================

  def run_demo do
    IO.puts("""

    ================================================================================
    Simple Web App Metrics Demo
    ================================================================================

    This demo simulates a web application with:
    - Request latency tracking
    - Business metric recording
    - Dashboard data generation
    - Health checks

    """)

    # Ensure HistoryManager is running
    case Process.whereis(HistoryManager) do
      nil ->
        IO.puts("Starting HistoryManager...")
        {:ok, _} = HistoryManager.start_link([])
      _ ->
        IO.puts("HistoryManager already running.")
    end

    # Simulate request latencies
    IO.puts("\n1. Simulating 50 HTTP requests...")
    Enum.each(1..50, fn i ->
      latency = 100 + :rand.uniform(200) + if(rem(i, 10) == 0, do: 500, else: 0)
      HistoryManager.record_metric(:request_latency, latency, %{
        method: Enum.random(["GET", "POST"]),
        path: Enum.random(["/", "/api/users", "/api/products"]),
        status: if(rem(i, 20) == 0, do: 500, else: 200)
      })
      Process.sleep(10)
    end)
    IO.puts("   Done.")

    # Record business metrics
    IO.puts("\n2. Recording business metrics...")
    Enum.each(1..10, fn i ->
      BusinessMetrics.record_signup(Enum.random(["organic", "referral", "paid"]))
      BusinessMetrics.record_login("user_#{i}", true)
      BusinessMetrics.record_page_view(Enum.random(["/", "/products", "/about"]))
      BusinessMetrics.record_purchase(:rand.uniform(100) * 1.0)
    end)
    IO.puts("   Done.")

    # Show dashboard data
    IO.puts("\n3. Dashboard Overview:")
    overview = DashboardData.get_overview()
    IO.puts("   Latency: #{inspect(overview.latency)}")
    IO.puts("   Traffic: #{inspect(overview.traffic)}")
    IO.puts("   Errors: #{inspect(overview.errors)}")
    IO.puts("   Business: #{inspect(overview.business)}")

    # Show trend analysis
    IO.puts("\n4. Latency Trend Analysis:")
    trend = DashboardData.get_latency_trend()
    case trend do
      %{error: reason} ->
        IO.puts("   Cannot analyze: #{reason}")
      _ ->
        IO.puts("   Direction: #{trend.direction}")
        IO.puts("   Confidence: #{trend.confidence}%")
        IO.puts("   Uncertainty: #{trend.uncertainty}%")
        IO.puts("   Recommendations: #{Enum.join(trend.recommendations, "; ")}")
    end

    # Show health check
    IO.puts("\n5. Health Check:")
    health = HealthCheck.check()
    IO.puts("   Overall Status: #{health.status}")
    IO.puts("   Metrics: #{inspect(health.metrics)}")
    IO.puts("   Trends: #{inspect(health.trends)}")

    # Show chart data
    IO.puts("\n6. Chart Data (last 10 points):")
    chart_data = DashboardData.get_chart_data(:request_latency, 10)
    Enum.each(chart_data, fn point ->
      IO.puts("   #{point.timestamp}: #{point.value}ms")
    end)

    IO.puts("""

    ================================================================================
    Demo Complete!

    In a real application, you would:
    1. Add the RequestMetrics plug to your router
    2. Call BusinessMetrics functions from your controllers
    3. Use DashboardData in your LiveView dashboard
    4. Expose HealthCheck via /health endpoint

    See the full documentation for more patterns and examples.
    ================================================================================
    """)
  end
end

# Run the demo
SimpleWebAppMetrics.run_demo()
