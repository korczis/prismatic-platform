defmodule PrismaticApi.Controllers.ChartDataControllerTest do
  @moduledoc """
  Comprehensive test suite for Chart.js real data API endpoints.

  Tests all 4 real data endpoints with NMND compliance:
  - /api/v1/platform/metrics - Platform performance metrics
  - /api/v1/analytics/revenue - Revenue analytics data
  - /api/v1/analytics/sales - Sales performance data
  - /api/v1/realtime/metrics - Real-time data stream

  NMND Requirements:
  - 100% test coverage
  - Performance benchmarks (<100ms response time)
  - Error handling (data unavailable, timeout, malformed request)
  - Rate limiting and security validation
  - JSON-RPC 2.0 protocol compliance

  Created: 2026-03-09
  Version: 1.0.0
  """

  use PrismaticApi.ConnCase
  use ExUnitProperties

  import ExUnit.CaptureLog
  import Mox

  alias PrismaticApi.Cache.ResponseCache
  alias PrismaticApi.ChartDataProvider
  alias PrismaticApi.RateLimiter

  # Verify mocks
  setup :verify_on_exit!

  setup do
    # Clear cache and reset rate limiter before each test
    ResponseCache.clear()
    RateLimiter.reset("test_client")

    # Mock authentication
    conn =
      build_conn()
      |> put_req_header("authorization", "Bearer valid_test_token")
      |> put_req_header("x-client-id", "test_client")
      |> put_req_header("content-type", "application/json")

    {:ok, conn: conn}
  end

  describe "GET /api/v1/platform/metrics" do
    test "returns platform metrics with valid structure", %{conn: conn} do
      # Mock data provider
      mock_metrics = %{
        labels: ["Jan", "Feb", "Mar", "Apr", "May", "Jun"],
        datasets: [
          %{
            label: "Platform Performance",
            data: [65, 59, 80, 81, 56, 55],
            borderColor: "rgb(99, 102, 241)",
            backgroundColor: "rgba(99, 102, 241, 0.2)",
            tension: 0.4
          }
        ]
      }

      ChartDataProvider.Mock
      |> expect(:get_platform_metrics, fn _opts -> {:ok, mock_metrics} end)

      # Make request and measure performance
      start_time = System.monotonic_time(:millisecond)

      conn = get(conn, "/api/v1/platform/metrics")

      end_time = System.monotonic_time(:millisecond)
      response_time = end_time - start_time

      # Assert response
      assert json_response(conn, 200) == mock_metrics
      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]

      # Assert performance threshold (<100ms)
      assert response_time < 100, "Response time #{response_time}ms exceeds 100ms threshold"

      # Verify cache headers
      assert get_resp_header(conn, "cache-control") != []
      assert get_resp_header(conn, "etag") != []
    end

    test "handles data provider errors gracefully", %{conn: conn} do
      ChartDataProvider.Mock
      |> expect(:get_platform_metrics, fn _opts -> {:error, :data_unavailable} end)

      conn = get(conn, "/api/v1/platform/metrics")

      assert json_response(conn, 503) == %{
               "error" => "Service Unavailable",
               "message" => "Platform metrics temporarily unavailable",
               "code" => "DATA_UNAVAILABLE"
             }

      # Should include retry-after header
      assert get_resp_header(conn, "retry-after") == ["60"]
    end

    test "handles timeout errors", %{conn: conn} do
      ChartDataProvider.Mock
      |> expect(:get_platform_metrics, fn _opts -> {:error, :timeout} end)

      conn = get(conn, "/api/v1/platform/metrics")

      assert json_response(conn, 408) == %{
               "error" => "Request Timeout",
               "message" => "Data fetch operation timed out",
               "code" => "TIMEOUT"
             }
    end

    test "validates query parameters", %{conn: conn} do
      ChartDataProvider.Mock
      |> expect(:get_platform_metrics, fn opts ->
        assert opts[:timerange] == "7d"
        assert opts[:granularity] == "hour"
        {:ok, %{labels: [], datasets: []}}
      end)

      conn = get(conn, "/api/v1/platform/metrics?timerange=7d&granularity=hour")

      assert json_response(conn, 200)
    end

    test "rejects invalid query parameters", %{conn: conn} do
      conn = get(conn, "/api/v1/platform/metrics?timerange=invalid&granularity=unknown")

      assert json_response(conn, 422) == %{
               "error" => "Unprocessable Entity",
               "message" => "Invalid query parameters",
               "details" => %{
                 "timerange" => "must be one of: 1h, 6h, 1d, 7d, 30d",
                 "granularity" => "must be one of: minute, hour, day"
               }
             }
    end

    test "enforces rate limiting", %{conn: conn} do
      ChartDataProvider.Mock
      |> stub(:get_platform_metrics, fn _opts -> {:ok, %{labels: [], datasets: []}} end)

      # Make requests up to the limit
      for _i <- 1..100 do
        conn = get(conn, "/api/v1/platform/metrics")
        assert conn.status == 200
      end

      # 101st request should be rate limited
      conn = get(conn, "/api/v1/platform/metrics")

      assert json_response(conn, 429) == %{
               "error" => "Too Many Requests",
               "message" => "Rate limit exceeded",
               "retry_after" => 60
             }

      assert get_resp_header(conn, "x-ratelimit-limit") == ["100"]
      assert get_resp_header(conn, "x-ratelimit-remaining") == ["0"]
    end

    test "supports HTTP caching with ETags", %{conn: conn} do
      mock_metrics = %{labels: ["Test"], datasets: [%{label: "Data", data: [1]}]}

      ChartDataProvider.Mock
      |> stub(:get_platform_metrics, fn _opts -> {:ok, mock_metrics} end)

      # First request
      conn1 = get(conn, "/api/v1/platform/metrics")
      assert json_response(conn1, 200) == mock_metrics

      etag = get_resp_header(conn1, "etag") |> hd()

      # Second request with If-None-Match header
      conn2 =
        build_conn()
        |> put_req_header("authorization", "Bearer valid_test_token")
        |> put_req_header("if-none-match", etag)
        |> get("/api/v1/platform/metrics")

      assert conn2.status == 304
      assert conn2.resp_body == ""
    end
  end

  describe "GET /api/v1/analytics/revenue" do
    test "returns revenue analytics data", %{conn: conn} do
      mock_revenue = %{
        labels: ["Q1 2023", "Q2 2023", "Q3 2023", "Q4 2023"],
        datasets: [
          %{
            label: "Revenue (M$)",
            data: [2.5, 3.2, 4.1, 5.8],
            borderColor: "rgb(75, 192, 192)",
            backgroundColor: "rgba(75, 192, 192, 0.2)"
          }
        ]
      }

      ChartDataProvider.Mock
      |> expect(:get_revenue_analytics, fn _opts -> {:ok, mock_revenue} end)

      start_time = System.monotonic_time(:millisecond)
      conn = get(conn, "/api/v1/analytics/revenue")
      end_time = System.monotonic_time(:millisecond)

      assert json_response(conn, 200) == mock_revenue
      assert end_time - start_time < 100
    end

    test "supports date range filtering", %{conn: conn} do
      ChartDataProvider.Mock
      |> expect(:get_revenue_analytics, fn opts ->
        assert opts[:start_date] == ~D[2023-01-01]
        assert opts[:end_date] == ~D[2023-12-31]
        {:ok, %{labels: [], datasets: []}}
      end)

      conn = get(conn, "/api/v1/analytics/revenue?start_date=2023-01-01&end_date=2023-12-31")

      assert json_response(conn, 200)
    end

    test "validates date parameters", %{conn: conn} do
      conn = get(conn, "/api/v1/analytics/revenue?start_date=invalid-date")

      assert json_response(conn, 422)["error"] == "Unprocessable Entity"
      assert json_response(conn, 422)["details"]["start_date"] == "invalid date format"
    end
  end

  describe "GET /api/v1/analytics/sales" do
    test "returns sales performance data", %{conn: conn} do
      mock_sales = %{
        labels: ["Product A", "Product B", "Product C", "Product D"],
        datasets: [
          %{
            label: "Sales Volume",
            data: [120, 190, 300, 250],
            backgroundColor: [
              "rgba(255, 99, 132, 0.8)",
              "rgba(54, 162, 235, 0.8)",
              "rgba(255, 205, 86, 0.8)",
              "rgba(75, 192, 192, 0.8)"
            ]
          }
        ]
      }

      ChartDataProvider.Mock
      |> expect(:get_sales_analytics, fn _opts -> {:ok, mock_sales} end)

      start_time = System.monotonic_time(:millisecond)
      conn = get(conn, "/api/v1/analytics/sales")
      end_time = System.monotonic_time(:millisecond)

      assert json_response(conn, 200) == mock_sales
      assert end_time - start_time < 100
    end

    test "supports product category filtering", %{conn: conn} do
      ChartDataProvider.Mock
      |> expect(:get_sales_analytics, fn opts ->
        assert opts[:category] == "electronics"
        assert opts[:region] == "north-america"
        {:ok, %{labels: [], datasets: []}}
      end)

      conn = get(conn, "/api/v1/analytics/sales?category=electronics&region=north-america")

      assert json_response(conn, 200)
    end
  end

  describe "GET /api/v1/realtime/metrics" do
    test "returns real-time metrics data", %{conn: conn} do
      mock_realtime = %{
        labels: ["Now-5m", "Now-4m", "Now-3m", "Now-2m", "Now-1m", "Now"],
        datasets: [
          %{
            label: "Active Users",
            data: [1245, 1389, 1456, 1234, 1567, 1623],
            borderColor: "rgb(255, 99, 132)",
            backgroundColor: "rgba(255, 99, 132, 0.1)",
            tension: 0.3
          }
        ],
        timestamp: System.system_time(:millisecond)
      }

      ChartDataProvider.Mock
      |> expect(:get_realtime_metrics, fn _opts -> {:ok, mock_realtime} end)

      start_time = System.monotonic_time(:millisecond)
      conn = get(conn, "/api/v1/realtime/metrics")
      end_time = System.monotonic_time(:millisecond)

      response = json_response(conn, 200)
      assert Map.delete(response, "timestamp") == Map.delete(mock_realtime, :timestamp)
      assert end_time - start_time < 100

      # Should not be cached (real-time data)
      assert get_resp_header(conn, "cache-control") == ["no-cache, no-store, must-revalidate"]
    end

    test "supports metric type filtering", %{conn: conn} do
      ChartDataProvider.Mock
      |> expect(:get_realtime_metrics, fn opts ->
        assert opts[:metrics] == ["cpu", "memory", "disk"]
        {:ok, %{labels: [], datasets: [], timestamp: 0}}
      end)

      conn = get(conn, "/api/v1/realtime/metrics?metrics=cpu,memory,disk")

      assert json_response(conn, 200)
    end
  end

  describe "JSON-RPC 2.0 Protocol Support" do
    test "handles JSON-RPC batch requests", %{conn: conn} do
      batch_request = [
        %{
          "jsonrpc" => "2.0",
          "method" => "get_platform_metrics",
          "params" => %{"timerange" => "1h"},
          "id" => 1
        },
        %{
          "jsonrpc" => "2.0",
          "method" => "get_revenue_analytics",
          "params" => %{},
          "id" => 2
        }
      ]

      ChartDataProvider.Mock
      |> expect(:get_platform_metrics, fn _opts -> {:ok, %{labels: ["1h"], datasets: []}} end)
      |> expect(:get_revenue_analytics, fn _opts ->
        {:ok, %{labels: ["revenue"], datasets: []}}
      end)

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/jsonrpc", Jason.encode!(batch_request))

      response = json_response(conn, 200)

      assert is_list(response)
      assert length(response) == 2
      assert Enum.all?(response, &Map.has_key?(&1, "jsonrpc"))
      assert Enum.all?(response, &(&1["jsonrpc"] == "2.0"))
    end

    test "handles JSON-RPC error responses", %{conn: conn} do
      invalid_request = %{
        "jsonrpc" => "2.0",
        "method" => "invalid_method",
        "id" => 1
      }

      conn =
        conn
        |> post("/api/v1/jsonrpc", Jason.encode!(invalid_request))

      response = json_response(conn, 200)

      assert response["jsonrpc"] == "2.0"
      assert response["error"]["code"] == -32_601
      assert response["error"]["message"] == "Method not found"
      assert response["id"] == 1
    end

    test "validates JSON-RPC protocol compliance", %{conn: conn} do
      malformed_request = %{
        "method" => "get_platform_metrics",
        "id" => 1
        # Missing required "jsonrpc" field
      }

      conn =
        conn
        |> post("/api/v1/jsonrpc", Jason.encode!(malformed_request))

      response = json_response(conn, 200)

      assert response["jsonrpc"] == "2.0"
      assert response["error"]["code"] == -32_600
      assert response["error"]["message"] == "Invalid Request"
    end
  end

  describe "WebSocket Real-time Updates" do
    # Requires WebSocket test setup
    @tag :skip
    test "establishes WebSocket connection for real-time updates" do
      # WebSocket testing would require additional setup
      # This is a placeholder for future implementation
      assert true
    end
  end

  describe "Error Handling Edge Cases" do
    test "handles malformed JSON requests", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/jsonrpc", "invalid json{")

      assert json_response(conn, 400) == %{
               "error" => "Bad Request",
               "message" => "Invalid JSON in request body"
             }
    end

    test "handles missing authentication", %{conn: _conn} do
      conn =
        build_conn()
        |> get("/api/v1/platform/metrics")

      assert json_response(conn, 401) == %{
               "error" => "Unauthorized",
               "message" => "Authentication required"
             }
    end

    test "handles expired authentication tokens", %{conn: _conn} do
      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer expired_token")
        |> get("/api/v1/platform/metrics")

      assert json_response(conn, 401) == %{
               "error" => "Unauthorized",
               "message" => "Token expired"
             }
    end

    test "handles server errors gracefully", %{conn: conn} do
      ChartDataProvider.Mock
      |> expect(:get_platform_metrics, fn _opts -> raise "Database connection failed" end)

      log =
        capture_log(fn ->
          conn = get(conn, "/api/v1/platform/metrics")

          assert json_response(conn, 500) == %{
                   "error" => "Internal Server Error",
                   "message" => "An unexpected error occurred",
                   "request_id" => conn.assigns[:request_id]
                 }
        end)

      assert log =~ "Database connection failed"
    end
  end

  describe "Performance Benchmarks" do
    test "meets response time SLA for concurrent requests", %{conn: conn} do
      ChartDataProvider.Mock
      |> stub(:get_platform_metrics, fn _opts -> {:ok, %{labels: [], datasets: []}} end)

      # Spawn 50 concurrent requests
      tasks =
        for _i <- 1..50 do
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)
            conn = get(conn, "/api/v1/platform/metrics")
            end_time = System.monotonic_time(:millisecond)
            {conn.status, end_time - start_time}
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All requests should succeed
      assert Enum.all?(results, fn {status, _time} -> status == 200 end)

      # 95th percentile should be under 100ms
      response_times = Enum.map(results, fn {_status, time} -> time end)
      p95_time = Enum.at(Enum.sort(response_times), round(length(response_times) * 0.95))
      assert p95_time < 100, "95th percentile response time #{p95_time}ms exceeds 100ms"
    end

    test "handles memory efficiently with large responses", %{conn: conn} do
      # Generate large dataset (10,000 data points)
      large_dataset = %{
        labels: Enum.map(1..10_000, &"Point #{&1}"),
        datasets: [
          %{
            label: "Large Dataset",
            data: Enum.map(1..10_000, fn _i -> :rand.uniform(100) end),
            borderColor: "rgb(99, 102, 241)"
          }
        ]
      }

      ChartDataProvider.Mock
      |> expect(:get_platform_metrics, fn _opts -> {:ok, large_dataset} end)

      start_time = System.monotonic_time(:millisecond)
      {memory_before, _} = :erlang.process_info(self(), :memory)

      conn = get(conn, "/api/v1/platform/metrics")

      {memory_after, _} = :erlang.process_info(self(), :memory)
      end_time = System.monotonic_time(:millisecond)

      # Should still respond within reasonable time even for large datasets
      assert end_time - start_time < 1000

      # Memory usage should not explode (under 50MB increase)
      memory_delta = (memory_after - memory_before) / 1024 / 1024
      assert memory_delta < 50

      # Response should be properly encoded
      assert is_map(json_response(conn, 200))
    end
  end

  describe "Security Validation" do
    test "sanitizes input parameters", %{conn: conn} do
      ChartDataProvider.Mock
      |> expect(:get_platform_metrics, fn opts ->
        # Verify that script tags are sanitized
        refute String.contains?(to_string(opts[:custom_param]), "<script>")
        {:ok, %{labels: [], datasets: []}}
      end)

      conn = get(conn, "/api/v1/platform/metrics?custom_param=<script>alert('xss')</script>")

      assert json_response(conn, 200)
    end

    test "prevents SQL injection in parameters", %{conn: conn} do
      ChartDataProvider.Mock
      |> expect(:get_platform_metrics, fn opts ->
        # SQL injection attempt should be escaped
        param = to_string(opts[:filter])
        refute String.contains?(param, "'; DROP TABLE")
        {:ok, %{labels: [], datasets: []}}
      end)

      conn = get(conn, "/api/v1/platform/metrics?filter='; DROP TABLE users; --")

      assert json_response(conn, 200)
    end

    test "validates Content-Security-Policy headers", %{conn: conn} do
      ChartDataProvider.Mock
      |> stub(:get_platform_metrics, fn _opts -> {:ok, %{labels: [], datasets: []}} end)

      conn = get(conn, "/api/v1/platform/metrics")

      # Should include security headers
      assert get_resp_header(conn, "content-security-policy") != []
      assert get_resp_header(conn, "x-content-type-options") == ["nosniff"]
      assert get_resp_header(conn, "x-frame-options") == ["DENY"]
      assert get_resp_header(conn, "x-xss-protection") == ["1; mode=block"]
    end
  end

  # Property-based tests for robustness
  property "handles arbitrary valid query parameters" do
    check all(
            timerange <- member_of(["1h", "6h", "1d", "7d", "30d"]),
            granularity <- member_of(["minute", "hour", "day"])
          ) do
      ChartDataProvider.Mock
      |> stub(:get_platform_metrics, fn _opts -> {:ok, %{labels: [], datasets: []}} end)

      conn =
        build_conn()
        |> put_req_header("authorization", "Bearer valid_test_token")
        |> get("/api/v1/platform/metrics?timerange=#{timerange}&granularity=#{granularity}")

      assert conn.status == 200
    end
  end

  property "rejects invalid timerange parameters" do
    check all(invalid_timerange <- string(:printable, min_length: 1, max_length: 10)) do
      unless invalid_timerange in ["1h", "6h", "1d", "7d", "30d"] do
        conn =
          build_conn()
          |> put_req_header("authorization", "Bearer valid_test_token")
          |> get("/api/v1/platform/metrics?timerange=#{invalid_timerange}")

        assert conn.status == 422
      end
    end
  end
end
