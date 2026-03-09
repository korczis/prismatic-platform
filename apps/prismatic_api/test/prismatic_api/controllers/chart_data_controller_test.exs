[38;2;248;248;242mdefmodule PrismaticApi.Controllers.ChartDataControllerTest do[0m
[38;2;248;248;242m  @moduledoc """[0m
[38;2;248;248;242m  Comprehensive test suite for Chart.js real data API endpoints.[0m

[38;2;248;248;242m  Tests all 4 real data endpoints with NMND compliance:[0m
[38;2;248;248;242m  - /api/v1/platform/metrics - Platform performance metrics[0m
[38;2;248;248;242m  - /api/v1/analytics/revenue - Revenue analytics data  [0m
[38;2;248;248;242m  - /api/v1/analytics/sales - Sales performance data[0m
[38;2;248;248;242m  - /api/v1/realtime/metrics - Real-time data stream[0m

[38;2;248;248;242m  NMND Requirements:[0m
[38;2;248;248;242m  - 100% test coverage[0m
[38;2;248;248;242m  - Performance benchmarks (<100ms response time)[0m
[38;2;248;248;242m  - Error handling (data unavailable, timeout, malformed request)[0m
[38;2;248;248;242m  - Rate limiting and security validation[0m
[38;2;248;248;242m  - JSON-RPC 2.0 protocol compliance[0m

[38;2;248;248;242m  Created: 2026-03-09[0m
[38;2;248;248;242m  Version: 1.0.0[0m
[38;2;248;248;242m  """[0m

[38;2;248;248;242m  use PrismaticApi.ConnCase[0m
[38;2;248;248;242m  use ExUnitProperties[0m

[38;2;248;248;242m  import ExUnit.CaptureLog[0m
[38;2;248;248;242m  import Mox[0m

[38;2;248;248;242m  alias PrismaticApi.ChartDataProvider[0m
[38;2;248;248;242m  alias PrismaticApi.RateLimiter[0m
[38;2;248;248;242m  alias PrismaticApi.Cache.ResponseCache[0m

[38;2;248;248;242m  # Verify mocks[0m
[38;2;248;248;242m  setup :verify_on_exit![0m

[38;2;248;248;242m  setup do[0m
[38;2;248;248;242m    # Clear cache and reset rate limiter before each test[0m
[38;2;248;248;242m    ResponseCache.clear()[0m
[38;2;248;248;242m    RateLimiter.reset("test_client")[0m

[38;2;248;248;242m    # Mock authentication[0m
[38;2;248;248;242m    conn = [0m
[38;2;248;248;242m      build_conn()[0m
[38;2;248;248;242m      |> put_req_header("authorization", "Bearer valid_test_token")[0m
[38;2;248;248;242m      |> put_req_header("x-client-id", "test_client")[0m
[38;2;248;248;242m      |> put_req_header("content-type", "application/json")[0m

[38;2;248;248;242m    {:ok, conn: conn}[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "GET /api/v1/platform/metrics" do[0m
[38;2;248;248;242m    test "returns platform metrics with valid structure", %{conn: conn} do[0m
[38;2;248;248;242m      # Mock data provider[0m
[38;2;248;248;242m      mock_metrics = %{[0m
[38;2;248;248;242m        labels: ["Jan", "Feb", "Mar", "Apr", "May", "Jun"],[0m
[38;2;248;248;242m        datasets: [%{[0m
[38;2;248;248;242m          label: "Platform Performance",[0m
[38;2;248;248;242m          data: [65, 59, 80, 81, 56, 55],[0m
[38;2;248;248;242m          borderColor: "rgb(99, 102, 241)",[0m
[38;2;248;248;242m          backgroundColor: "rgba(99, 102, 241, 0.2)",[0m
[38;2;248;248;242m          tension: 0.4[0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_platform_metrics, fn _opts -> {:ok, mock_metrics} end)[0m

[38;2;248;248;242m      # Make request and measure performance[0m
[38;2;248;248;242m      start_time = System.monotonic_time(:millisecond)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics")[0m

[38;2;248;248;242m      end_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m      response_time = end_time - start_time[0m

[38;2;248;248;242m      # Assert response[0m
[38;2;248;248;242m      assert json_response(conn, 200) == mock_metrics[0m
[38;2;248;248;242m      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"][0m

[38;2;248;248;242m      # Assert performance threshold (<100ms)[0m
[38;2;248;248;242m      assert response_time < 100, "Response time #{response_time}ms exceeds 100ms threshold"[0m

[38;2;248;248;242m      # Verify cache headers[0m
[38;2;248;248;242m      assert get_resp_header(conn, "cache-control") != [][0m
[38;2;248;248;242m      assert get_resp_header(conn, "etag") != [][0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "handles data provider errors gracefully", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_platform_metrics, fn _opts -> {:error, :data_unavailable} end)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics")[0m

[38;2;248;248;242m      assert json_response(conn, 503) == %{[0m
[38;2;248;248;242m        "error" => "Service Unavailable",[0m
[38;2;248;248;242m        "message" => "Platform metrics temporarily unavailable",[0m
[38;2;248;248;242m        "code" => "DATA_UNAVAILABLE"[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      # Should include retry-after header[0m
[38;2;248;248;242m      assert get_resp_header(conn, "retry-after") == ["60"][0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "handles timeout errors", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_platform_metrics, fn _opts -> {:error, :timeout} end)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics")[0m

[38;2;248;248;242m      assert json_response(conn, 408) == %{[0m
[38;2;248;248;242m        "error" => "Request Timeout",[0m
[38;2;248;248;242m        "message" => "Data fetch operation timed out",[0m
[38;2;248;248;242m        "code" => "TIMEOUT"[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "validates query parameters", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_platform_metrics, fn opts -> [0m
[38;2;248;248;242m        assert opts[:timerange] == "7d"[0m
[38;2;248;248;242m        assert opts[:granularity] == "hour"[0m
[38;2;248;248;242m        {:ok, %{labels: [], datasets: []}}[0m
[38;2;248;248;242m      end)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics?timerange=7d&granularity=hour")[0m

[38;2;248;248;242m      assert json_response(conn, 200)[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "rejects invalid query parameters", %{conn: conn} do[0m
[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics?timerange=invalid&granularity=unknown")[0m

[38;2;248;248;242m      assert json_response(conn, 422) == %{[0m
[38;2;248;248;242m        "error" => "Unprocessable Entity",[0m
[38;2;248;248;242m        "message" => "Invalid query parameters",[0m
[38;2;248;248;242m        "details" => %{[0m
[38;2;248;248;242m          "timerange" => "must be one of: 1h, 6h, 1d, 7d, 30d",[0m
[38;2;248;248;242m          "granularity" => "must be one of: minute, hour, day"[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "enforces rate limiting", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> stub(:get_platform_metrics, fn _opts -> {:ok, %{labels: [], datasets: []}} end)[0m

[38;2;248;248;242m      # Make requests up to the limit[0m
[38;2;248;248;242m      for _i <- 1..100 do[0m
[38;2;248;248;242m        conn = get(conn, "/api/v1/platform/metrics")[0m
[38;2;248;248;242m        assert conn.status == 200[0m
[38;2;248;248;242m      end[0m

[38;2;248;248;242m      # 101st request should be rate limited[0m
[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics")[0m

[38;2;248;248;242m      assert json_response(conn, 429) == %{[0m
[38;2;248;248;242m        "error" => "Too Many Requests",[0m
[38;2;248;248;242m        "message" => "Rate limit exceeded",[0m
[38;2;248;248;242m        "retry_after" => 60[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      assert get_resp_header(conn, "x-ratelimit-limit") == ["100"][0m
[38;2;248;248;242m      assert get_resp_header(conn, "x-ratelimit-remaining") == ["0"][0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "supports HTTP caching with ETags", %{conn: conn} do[0m
[38;2;248;248;242m      mock_metrics = %{labels: ["Test"], datasets: [%{label: "Data", data: [1]}]}[0m

[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> stub(:get_platform_metrics, fn _opts -> {:ok, mock_metrics} end)[0m

[38;2;248;248;242m      # First request[0m
[38;2;248;248;242m      conn1 = get(conn, "/api/v1/platform/metrics")[0m
[38;2;248;248;242m      assert json_response(conn1, 200) == mock_metrics[0m

[38;2;248;248;242m      etag = get_resp_header(conn1, "etag") |> hd()[0m

[38;2;248;248;242m      # Second request with If-None-Match header[0m
[38;2;248;248;242m      conn2 = [0m
[38;2;248;248;242m        build_conn()[0m
[38;2;248;248;242m        |> put_req_header("authorization", "Bearer valid_test_token")[0m
[38;2;248;248;242m        |> put_req_header("if-none-match", etag)[0m
[38;2;248;248;242m        |> get("/api/v1/platform/metrics")[0m

[38;2;248;248;242m      assert conn2.status == 304[0m
[38;2;248;248;242m      assert conn2.resp_body == ""[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "GET /api/v1/analytics/revenue" do[0m
[38;2;248;248;242m    test "returns revenue analytics data", %{conn: conn} do[0m
[38;2;248;248;242m      mock_revenue = %{[0m
[38;2;248;248;242m        labels: ["Q1 2023", "Q2 2023", "Q3 2023", "Q4 2023"],[0m
[38;2;248;248;242m        datasets: [%{[0m
[38;2;248;248;242m          label: "Revenue (M$)",[0m
[38;2;248;248;242m          data: [2.5, 3.2, 4.1, 5.8],[0m
[38;2;248;248;242m          borderColor: "rgb(75, 192, 192)",[0m
[38;2;248;248;242m          backgroundColor: "rgba(75, 192, 192, 0.2)"[0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_revenue_analytics, fn _opts -> {:ok, mock_revenue} end)[0m

[38;2;248;248;242m      start_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m      conn = get(conn, "/api/v1/analytics/revenue")[0m
[38;2;248;248;242m      end_time = System.monotonic_time(:millisecond)[0m

[38;2;248;248;242m      assert json_response(conn, 200) == mock_revenue[0m
[38;2;248;248;242m      assert (end_time - start_time) < 100[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "supports date range filtering", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_revenue_analytics, fn opts ->[0m
[38;2;248;248;242m        assert opts[:start_date] == ~D[2023-01-01][0m
[38;2;248;248;242m        assert opts[:end_date] == ~D[2023-12-31][0m
[38;2;248;248;242m        {:ok, %{labels: [], datasets: []}}[0m
[38;2;248;248;242m      end)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/analytics/revenue?start_date=2023-01-01&end_date=2023-12-31")[0m

[38;2;248;248;242m      assert json_response(conn, 200)[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "validates date parameters", %{conn: conn} do[0m
[38;2;248;248;242m      conn = get(conn, "/api/v1/analytics/revenue?start_date=invalid-date")[0m

[38;2;248;248;242m      assert json_response(conn, 422)["error"] == "Unprocessable Entity"[0m
[38;2;248;248;242m      assert json_response(conn, 422)["details"]["start_date"] == "invalid date format"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "GET /api/v1/analytics/sales" do[0m
[38;2;248;248;242m    test "returns sales performance data", %{conn: conn} do[0m
[38;2;248;248;242m      mock_sales = %{[0m
[38;2;248;248;242m        labels: ["Product A", "Product B", "Product C", "Product D"],[0m
[38;2;248;248;242m        datasets: [%{[0m
[38;2;248;248;242m          label: "Sales Volume",[0m
[38;2;248;248;242m          data: [120, 190, 300, 250],[0m
[38;2;248;248;242m          backgroundColor: [[0m
[38;2;248;248;242m            "rgba(255, 99, 132, 0.8)",[0m
[38;2;248;248;242m            "rgba(54, 162, 235, 0.8)", [0m
[38;2;248;248;242m            "rgba(255, 205, 86, 0.8)",[0m
[38;2;248;248;242m            "rgba(75, 192, 192, 0.8)"[0m
[38;2;248;248;242m          ][0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_sales_analytics, fn _opts -> {:ok, mock_sales} end)[0m

[38;2;248;248;242m      start_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m      conn = get(conn, "/api/v1/analytics/sales")[0m
[38;2;248;248;242m      end_time = System.monotonic_time(:millisecond)[0m

[38;2;248;248;242m      assert json_response(conn, 200) == mock_sales[0m
[38;2;248;248;242m      assert (end_time - start_time) < 100[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "supports product category filtering", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_sales_analytics, fn opts ->[0m
[38;2;248;248;242m        assert opts[:category] == "electronics"[0m
[38;2;248;248;242m        assert opts[:region] == "north-america"[0m
[38;2;248;248;242m        {:ok, %{labels: [], datasets: []}}[0m
[38;2;248;248;242m      end)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/analytics/sales?category=electronics&region=north-america")[0m

[38;2;248;248;242m      assert json_response(conn, 200)[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "GET /api/v1/realtime/metrics" do[0m
[38;2;248;248;242m    test "returns real-time metrics data", %{conn: conn} do[0m
[38;2;248;248;242m      mock_realtime = %{[0m
[38;2;248;248;242m        labels: ["Now-5m", "Now-4m", "Now-3m", "Now-2m", "Now-1m", "Now"],[0m
[38;2;248;248;242m        datasets: [%{[0m
[38;2;248;248;242m          label: "Active Users",[0m
[38;2;248;248;242m          data: [1245, 1389, 1456, 1234, 1567, 1623],[0m
[38;2;248;248;242m          borderColor: "rgb(255, 99, 132)",[0m
[38;2;248;248;242m          backgroundColor: "rgba(255, 99, 132, 0.1)",[0m
[38;2;248;248;242m          tension: 0.3[0m
[38;2;248;248;242m        }],[0m
[38;2;248;248;242m        timestamp: System.system_time(:millisecond)[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_realtime_metrics, fn _opts -> {:ok, mock_realtime} end)[0m

[38;2;248;248;242m      start_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m      conn = get(conn, "/api/v1/realtime/metrics")[0m
[38;2;248;248;242m      end_time = System.monotonic_time(:millisecond)[0m

[38;2;248;248;242m      response = json_response(conn, 200)[0m
[38;2;248;248;242m      assert Map.delete(response, "timestamp") == Map.delete(mock_realtime, :timestamp)[0m
[38;2;248;248;242m      assert (end_time - start_time) < 100[0m

[38;2;248;248;242m      # Should not be cached (real-time data)[0m
[38;2;248;248;242m      assert get_resp_header(conn, "cache-control") == ["no-cache, no-store, must-revalidate"][0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "supports metric type filtering", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_realtime_metrics, fn opts ->[0m
[38;2;248;248;242m        assert opts[:metrics] == ["cpu", "memory", "disk"][0m
[38;2;248;248;242m        {:ok, %{labels: [], datasets: [], timestamp: 0}}[0m
[38;2;248;248;242m      end)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/realtime/metrics?metrics=cpu,memory,disk")[0m

[38;2;248;248;242m      assert json_response(conn, 200)[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "JSON-RPC 2.0 Protocol Support" do[0m
[38;2;248;248;242m    test "handles JSON-RPC batch requests", %{conn: conn} do[0m
[38;2;248;248;242m      batch_request = [[0m
[38;2;248;248;242m        %{[0m
[38;2;248;248;242m          "jsonrpc" => "2.0",[0m
[38;2;248;248;242m          "method" => "get_platform_metrics",[0m
[38;2;248;248;242m          "params" => %{"timerange" => "1h"},[0m
[38;2;248;248;242m          "id" => 1[0m
[38;2;248;248;242m        },[0m
[38;2;248;248;242m        %{[0m
[38;2;248;248;242m          "jsonrpc" => "2.0", [0m
[38;2;248;248;242m          "method" => "get_revenue_analytics",[0m
[38;2;248;248;242m          "params" => %{},[0m
[38;2;248;248;242m          "id" => 2[0m
[38;2;248;248;242m        }[0m
[38;2;248;248;242m      ][0m

[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_platform_metrics, fn _opts -> {:ok, %{labels: ["1h"], datasets: []}} end)[0m
[38;2;248;248;242m      |> expect(:get_revenue_analytics, fn _opts -> {:ok, %{labels: ["revenue"], datasets: []}} end)[0m

[38;2;248;248;242m      conn = [0m
[38;2;248;248;242m        conn[0m
[38;2;248;248;242m        |> put_req_header("content-type", "application/json")[0m
[38;2;248;248;242m        |> post("/api/v1/jsonrpc", Jason.encode!(batch_request))[0m

[38;2;248;248;242m      response = json_response(conn, 200)[0m

[38;2;248;248;242m      assert is_list(response)[0m
[38;2;248;248;242m      assert length(response) == 2[0m
[38;2;248;248;242m      assert Enum.all?(response, &Map.has_key?(&1, "jsonrpc"))[0m
[38;2;248;248;242m      assert Enum.all?(response, &(&1["jsonrpc"] == "2.0"))[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "handles JSON-RPC error responses", %{conn: conn} do[0m
[38;2;248;248;242m      invalid_request = %{[0m
[38;2;248;248;242m        "jsonrpc" => "2.0",[0m
[38;2;248;248;242m        "method" => "invalid_method",[0m
[38;2;248;248;242m        "id" => 1[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      conn = [0m
[38;2;248;248;242m        conn[0m
[38;2;248;248;242m        |> post("/api/v1/jsonrpc", Jason.encode!(invalid_request))[0m

[38;2;248;248;242m      response = json_response(conn, 200)[0m

[38;2;248;248;242m      assert response["jsonrpc"] == "2.0"[0m
[38;2;248;248;242m      assert response["error"]["code"] == -32601[0m
[38;2;248;248;242m      assert response["error"]["message"] == "Method not found"[0m
[38;2;248;248;242m      assert response["id"] == 1[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "validates JSON-RPC protocol compliance", %{conn: conn} do[0m
[38;2;248;248;242m      malformed_request = %{[0m
[38;2;248;248;242m        "method" => "get_platform_metrics",[0m
[38;2;248;248;242m        "id" => 1[0m
[38;2;248;248;242m        # Missing required "jsonrpc" field[0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      conn = [0m
[38;2;248;248;242m        conn[0m
[38;2;248;248;242m        |> post("/api/v1/jsonrpc", Jason.encode!(malformed_request))[0m

[38;2;248;248;242m      response = json_response(conn, 200)[0m

[38;2;248;248;242m      assert response["jsonrpc"] == "2.0"[0m
[38;2;248;248;242m      assert response["error"]["code"] == -32600[0m
[38;2;248;248;242m      assert response["error"]["message"] == "Invalid Request"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "WebSocket Real-time Updates" do[0m
[38;2;248;248;242m    @tag :skip # Requires WebSocket test setup[0m
[38;2;248;248;242m    test "establishes WebSocket connection for real-time updates" do[0m
[38;2;248;248;242m      # WebSocket testing would require additional setup[0m
[38;2;248;248;242m      # This is a placeholder for future implementation[0m
[38;2;248;248;242m      assert true[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "Error Handling Edge Cases" do[0m
[38;2;248;248;242m    test "handles malformed JSON requests", %{conn: conn} do[0m
[38;2;248;248;242m      conn = [0m
[38;2;248;248;242m        conn[0m
[38;2;248;248;242m        |> put_req_header("content-type", "application/json")[0m
[38;2;248;248;242m        |> post("/api/v1/jsonrpc", "invalid json{")[0m

[38;2;248;248;242m      assert json_response(conn, 400) == %{[0m
[38;2;248;248;242m        "error" => "Bad Request",[0m
[38;2;248;248;242m        "message" => "Invalid JSON in request body"[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "handles missing authentication", %{conn: _conn} do[0m
[38;2;248;248;242m      conn = [0m
[38;2;248;248;242m        build_conn()[0m
[38;2;248;248;242m        |> get("/api/v1/platform/metrics")[0m

[38;2;248;248;242m      assert json_response(conn, 401) == %{[0m
[38;2;248;248;242m        "error" => "Unauthorized", [0m
[38;2;248;248;242m        "message" => "Authentication required"[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "handles expired authentication tokens", %{conn: _conn} do[0m
[38;2;248;248;242m      conn =[0m
[38;2;248;248;242m        build_conn() [0m
[38;2;248;248;242m        |> put_req_header("authorization", "Bearer expired_token")[0m
[38;2;248;248;242m        |> get("/api/v1/platform/metrics")[0m

[38;2;248;248;242m      assert json_response(conn, 401) == %{[0m
[38;2;248;248;242m        "error" => "Unauthorized",[0m
[38;2;248;248;242m        "message" => "Token expired"[0m
[38;2;248;248;242m      }[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "handles server errors gracefully", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_platform_metrics, fn _opts -> raise "Database connection failed" end)[0m

[38;2;248;248;242m      log =[0m
[38;2;248;248;242m        capture_log(fn ->[0m
[38;2;248;248;242m          conn = get(conn, "/api/v1/platform/metrics")[0m

[38;2;248;248;242m          assert json_response(conn, 500) == %{[0m
[38;2;248;248;242m            "error" => "Internal Server Error",[0m
[38;2;248;248;242m            "message" => "An unexpected error occurred",[0m
[38;2;248;248;242m            "request_id" => conn.assigns[:request_id][0m
[38;2;248;248;242m          }[0m
[38;2;248;248;242m        end)[0m

[38;2;248;248;242m      assert log =~ "Database connection failed"[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "Performance Benchmarks" do[0m
[38;2;248;248;242m    test "meets response time SLA for concurrent requests", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> stub(:get_platform_metrics, fn _opts -> {:ok, %{labels: [], datasets: []}} end)[0m

[38;2;248;248;242m      # Spawn 50 concurrent requests[0m
[38;2;248;248;242m      tasks = [0m
[38;2;248;248;242m        for _i <- 1..50 do[0m
[38;2;248;248;242m          Task.async(fn ->[0m
[38;2;248;248;242m            start_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m            conn = get(conn, "/api/v1/platform/metrics")[0m
[38;2;248;248;242m            end_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m            {conn.status, end_time - start_time}[0m
[38;2;248;248;242m          end)[0m
[38;2;248;248;242m        end[0m

[38;2;248;248;242m      results = Task.await_many(tasks, 5000)[0m

[38;2;248;248;242m      # All requests should succeed[0m
[38;2;248;248;242m      assert Enum.all?(results, fn {status, _time} -> status == 200 end)[0m

[38;2;248;248;242m      # 95th percentile should be under 100ms[0m
[38;2;248;248;242m      response_times = Enum.map(results, fn {_status, time} -> time end)[0m
[38;2;248;248;242m      p95_time = Enum.at(Enum.sort(response_times), round(length(response_times) * 0.95))[0m
[38;2;248;248;242m      assert p95_time < 100, "95th percentile response time #{p95_time}ms exceeds 100ms"[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "handles memory efficiently with large responses", %{conn: conn} do[0m
[38;2;248;248;242m      # Generate large dataset (10,000 data points)[0m
[38;2;248;248;242m      large_dataset = %{[0m
[38;2;248;248;242m        labels: Enum.map(1..10_000, &"Point #{&1}"),[0m
[38;2;248;248;242m        datasets: [%{[0m
[38;2;248;248;242m          label: "Large Dataset",[0m
[38;2;248;248;242m          data: Enum.map(1..10_000, fn _i -> :rand.uniform(100) end),[0m
[38;2;248;248;242m          borderColor: "rgb(99, 102, 241)"[0m
[38;2;248;248;242m        }][0m
[38;2;248;248;242m      }[0m

[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_platform_metrics, fn _opts -> {:ok, large_dataset} end)[0m

[38;2;248;248;242m      start_time = System.monotonic_time(:millisecond)[0m
[38;2;248;248;242m      {memory_before, _} = :erlang.process_info(self(), :memory)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics")[0m

[38;2;248;248;242m      {memory_after, _} = :erlang.process_info(self(), :memory)[0m
[38;2;248;248;242m      end_time = System.monotonic_time(:millisecond)[0m

[38;2;248;248;242m      # Should still respond within reasonable time even for large datasets  [0m
[38;2;248;248;242m      assert (end_time - start_time) < 1000[0m

[38;2;248;248;242m      # Memory usage should not explode (under 50MB increase)[0m
[38;2;248;248;242m      memory_delta = (memory_after - memory_before) / 1024 / 1024[0m
[38;2;248;248;242m      assert memory_delta < 50[0m

[38;2;248;248;242m      # Response should be properly encoded[0m
[38;2;248;248;242m      assert is_map(json_response(conn, 200))[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  describe "Security Validation" do[0m
[38;2;248;248;242m    test "sanitizes input parameters", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_platform_metrics, fn opts ->[0m
[38;2;248;248;242m        # Verify that script tags are sanitized[0m
[38;2;248;248;242m        refute String.contains?(to_string(opts[:custom_param]), "<script>")[0m
[38;2;248;248;242m        {:ok, %{labels: [], datasets: []}}[0m
[38;2;248;248;242m      end)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics?custom_param=<script>alert('xss')</script>")[0m

[38;2;248;248;242m      assert json_response(conn, 200)[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "prevents SQL injection in parameters", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> expect(:get_platform_metrics, fn opts ->[0m
[38;2;248;248;242m        # SQL injection attempt should be escaped[0m
[38;2;248;248;242m        param = to_string(opts[:filter])[0m
[38;2;248;248;242m        refute String.contains?(param, "'; DROP TABLE")[0m
[38;2;248;248;242m        {:ok, %{labels: [], datasets: []}}[0m
[38;2;248;248;242m      end)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics?filter='; DROP TABLE users; --")[0m

[38;2;248;248;242m      assert json_response(conn, 200)[0m
[38;2;248;248;242m    end[0m

[38;2;248;248;242m    test "validates Content-Security-Policy headers", %{conn: conn} do[0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> stub(:get_platform_metrics, fn _opts -> {:ok, %{labels: [], datasets: []}} end)[0m

[38;2;248;248;242m      conn = get(conn, "/api/v1/platform/metrics")[0m

[38;2;248;248;242m      # Should include security headers[0m
[38;2;248;248;242m      assert get_resp_header(conn, "content-security-policy") != [][0m
[38;2;248;248;242m      assert get_resp_header(conn, "x-content-type-options") == ["nosniff"][0m
[38;2;248;248;242m      assert get_resp_header(conn, "x-frame-options") == ["DENY"][0m
[38;2;248;248;242m      assert get_resp_header(conn, "x-xss-protection") == ["1; mode=block"][0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  # Property-based tests for robustness[0m
[38;2;248;248;242m  property "handles arbitrary valid query parameters" do[0m
[38;2;248;248;242m    check all timerange <- member_of(["1h", "6h", "1d", "7d", "30d"]),[0m
[38;2;248;248;242m              granularity <- member_of(["minute", "hour", "day"]) do[0m
[38;2;248;248;242m      [0m
[38;2;248;248;242m      ChartDataProvider.Mock[0m
[38;2;248;248;242m      |> stub(:get_platform_metrics, fn _opts -> {:ok, %{labels: [], datasets: []}} end)[0m

[38;2;248;248;242m      conn = [0m
[38;2;248;248;242m        build_conn()[0m
[38;2;248;248;242m        |> put_req_header("authorization", "Bearer valid_test_token")[0m
[38;2;248;248;242m        |> get("/api/v1/platform/metrics?timerange=#{timerange}&granularity=#{granularity}")[0m

[38;2;248;248;242m      assert conn.status == 200[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m

[38;2;248;248;242m  property "rejects invalid timerange parameters" do[0m
[38;2;248;248;242m    check all invalid_timerange <- string(:printable, min_length: 1, max_length: 10) do[0m
[38;2;248;248;242m      unless invalid_timerange in ["1h", "6h", "1d", "7d", "30d"] do[0m
[38;2;248;248;242m        conn = [0m
[38;2;248;248;242m          build_conn()[0m
[38;2;248;248;242m          |> put_req_header("authorization", "Bearer valid_test_token")[0m
[38;2;248;248;242m          |> get("/api/v1/platform/metrics?timerange=#{invalid_timerange}")[0m

[38;2;248;248;242m        assert conn.status == 422[0m
[38;2;248;248;242m      end[0m
[38;2;248;248;242m    end[0m
[38;2;248;248;242m  end[0m
[38;2;248;248;242mend[0m
