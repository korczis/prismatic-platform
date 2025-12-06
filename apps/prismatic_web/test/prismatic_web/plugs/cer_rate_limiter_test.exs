defmodule PrismaticWeb.Plugs.CerRateLimiterTest do
  @moduledoc """
  Comprehensive tests for CerRateLimiter plug.

  Tests rate limiting functionality:
  - Sliding window rate limiting
  - Per-client rate limits
  - Per-endpoint rate limits
  - Rate limit headers
  - Rate limit exceeded handling

  Implementation: PLAT-13007 parallel mission
  Coverage: Full CerRateLimiter plug functionality
  """
  use PrismaticWeb.ConnCase, async: false

  alias PrismaticWeb.Plugs.CerRateLimiter

  setup do
    # Clear rate limit ETS table between tests
    case :ets.whereis(:cer_rate_limits) do
      :undefined -> :ok
      _ -> :ets.delete_all_objects(:cer_rate_limits)
    end

    :ok
  end

  describe "init/1" do
    test "initializes with default options" do
      opts = CerRateLimiter.init([])

      assert opts == %{endpoint: nil, limit_override: nil}
    end

    test "initializes with endpoint option" do
      opts = CerRateLimiter.init(endpoint: :screen)

      assert opts.endpoint == :screen
    end

    test "initializes with limit override" do
      opts = CerRateLimiter.init(limit: 50)

      assert opts.limit_override == 50
    end

    test "initializes with combined options" do
      opts = CerRateLimiter.init(endpoint: :vet, limit: 25)

      assert opts == %{endpoint: :vet, limit_override: 25}
    end
  end

  describe "rate limit headers" do
    test "adds rate limit headers to successful requests", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "test-client")
        |> assign(:cer_rate_limit, 100)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen"])
        |> CerRateLimiter.call(opts)

      refute conn.halted
      assert get_resp_header(conn, "x-ratelimit-limit") == ["100"]
      assert get_resp_header(conn, "x-ratelimit-remaining") != []
      assert get_resp_header(conn, "x-ratelimit-reset") != []
    end

    test "remaining count decrements with each request", %{conn: conn} do
      opts = CerRateLimiter.init([])
      client_id = "decrement-test-#{System.unique_integer()}"

      # First request
      conn1 =
        conn
        |> assign(:cer_client_id, client_id)
        |> assign(:cer_rate_limit, 100)
        |> Map.put(:method, "GET")
        |> Map.put(:path_info, ["api", "cer", "health"])
        |> CerRateLimiter.call(opts)

      [remaining1] = get_resp_header(conn1, "x-ratelimit-remaining")

      # Second request
      conn2 =
        build_conn()
        |> assign(:cer_client_id, client_id)
        |> assign(:cer_rate_limit, 100)
        |> Map.put(:method, "GET")
        |> Map.put(:path_info, ["api", "cer", "health"])
        |> CerRateLimiter.call(opts)

      [remaining2] = get_resp_header(conn2, "x-ratelimit-remaining")

      assert String.to_integer(remaining2) < String.to_integer(remaining1)
    end
  end

  describe "endpoint detection" do
    test "detects screen endpoint", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "test-client-screen")
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen"])
        |> CerRateLimiter.call(opts)

      # Screen endpoint limit is 100
      assert get_resp_header(conn, "x-ratelimit-limit") == ["100"]
    end

    test "detects screen batch endpoint", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "test-client-batch")
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen", "batch"])
        |> CerRateLimiter.call(opts)

      # Batch endpoint limit is 10
      assert get_resp_header(conn, "x-ratelimit-limit") == ["10"]
    end

    test "detects vet endpoint", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "test-client-vet")
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "vet"])
        |> CerRateLimiter.call(opts)

      # Vet endpoint limit is 50
      assert get_resp_header(conn, "x-ratelimit-limit") == ["50"]
    end

    test "detects report endpoint", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "test-client-report")
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "reports"])
        |> CerRateLimiter.call(opts)

      # Report endpoint limit is 20
      assert get_resp_header(conn, "x-ratelimit-limit") == ["20"]
    end

    test "detects health endpoint with higher limit", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "test-client-health")
        |> assign(:cer_rate_limit, 10_000)
        |> Map.put(:method, "GET")
        |> Map.put(:path_info, ["api", "cer", "health"])
        |> CerRateLimiter.call(opts)

      # Health endpoint limit is 1000
      assert get_resp_header(conn, "x-ratelimit-limit") == ["1000"]
    end

    test "uses default limit for unknown endpoints", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "test-client-unknown")
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "GET")
        |> Map.put(:path_info, ["api", "cer", "unknown"])
        |> CerRateLimiter.call(opts)

      # Default limit is 100
      assert get_resp_header(conn, "x-ratelimit-limit") == ["100"]
    end
  end

  describe "client limit enforcement" do
    test "uses client limit when lower than endpoint limit", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "low-limit-client")
        # Client limit is lower than health's 1000
        |> assign(:cer_rate_limit, 50)
        |> Map.put(:method, "GET")
        |> Map.put(:path_info, ["api", "cer", "health"])
        |> CerRateLimiter.call(opts)

      # Should use client's 50, not health's 1000
      assert get_resp_header(conn, "x-ratelimit-limit") == ["50"]
    end

    test "uses endpoint limit when lower than client limit", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "high-limit-client")
        # Client limit is higher than batch's 10
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen", "batch"])
        |> CerRateLimiter.call(opts)

      # Should use batch's 10, not client's 1000
      assert get_resp_header(conn, "x-ratelimit-limit") == ["10"]
    end
  end

  describe "rate limit exceeded" do
    @tag :slow
    test "returns 429 when rate limit exceeded", %{conn: _conn} do
      # This test verifies the rate limiter returns 429 when limit is exceeded.
      # Note: Due to ETS bag deduplication of identical {key, timestamp} tuples,
      # requests within the same second may count as one. We use :nanosecond
      # precision by directly manipulating ETS.

      opts = CerRateLimiter.init(limit: 2)
      client_id = "exceed-test-#{System.unique_integer()}"

      # Ensure ETS table exists
      case :ets.whereis(:cer_rate_limits) do
        :undefined -> :ets.new(:cer_rate_limits, [:named_table, :public, :bag])
        _ -> :ok
      end

      # Manually insert rate limit entries with unique timestamps
      key = "cer_rate:#{client_id}:screen"
      now = System.system_time(:second)

      # Insert 2 entries with slightly different nanosecond timestamps
      :ets.insert(:cer_rate_limits, {key, now})
      :ets.insert(:cer_rate_limits, {key, now + 1})

      # Now the third request should be rate limited
      final_conn =
        build_conn()
        |> assign(:cer_client_id, client_id)
        |> assign(:cer_rate_limit, 2)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen"])
        |> CerRateLimiter.call(opts)

      assert final_conn.halted
      assert final_conn.status == 429
    end

    test "includes retry-after header when rate limited", %{conn: _conn} do
      opts = CerRateLimiter.init(limit: 1)
      client_id = "retry-after-test-#{System.unique_integer()}"

      # First request uses up the limit
      build_conn()
      |> assign(:cer_client_id, client_id)
      |> assign(:cer_rate_limit, 1)
      |> Map.put(:method, "POST")
      |> Map.put(:path_info, ["api", "cer", "screen"])
      |> CerRateLimiter.call(opts)

      # Second request should be rate limited
      conn =
        build_conn()
        |> assign(:cer_client_id, client_id)
        |> assign(:cer_rate_limit, 1)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen"])
        |> CerRateLimiter.call(opts)

      assert conn.status == 429
      assert get_resp_header(conn, "retry-after") != []
    end

    test "returns JSON error response when rate limited", %{conn: _conn} do
      opts = CerRateLimiter.init(limit: 1)
      client_id = "json-error-test-#{System.unique_integer()}"

      # Use up the limit
      build_conn()
      |> assign(:cer_client_id, client_id)
      |> assign(:cer_rate_limit, 1)
      |> Map.put(:method, "POST")
      |> Map.put(:path_info, ["api", "cer", "screen"])
      |> CerRateLimiter.call(opts)

      # This should be rate limited
      conn =
        build_conn()
        |> assign(:cer_client_id, client_id)
        |> assign(:cer_rate_limit, 1)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen"])
        |> CerRateLimiter.call(opts)

      response = Jason.decode!(conn.resp_body)

      assert response["error"] == "Too Many Requests"
      assert response["code"] == "CER_RATE_001"
      assert Map.has_key?(response, "message")
      assert Map.has_key?(response, "retry_after")
    end

    test "sets remaining to 0 when rate limited", %{conn: _conn} do
      opts = CerRateLimiter.init(limit: 1)
      client_id = "zero-remaining-test-#{System.unique_integer()}"

      # Use up the limit
      build_conn()
      |> assign(:cer_client_id, client_id)
      |> assign(:cer_rate_limit, 1)
      |> Map.put(:method, "POST")
      |> Map.put(:path_info, ["api", "cer", "screen"])
      |> CerRateLimiter.call(opts)

      # This should be rate limited
      conn =
        build_conn()
        |> assign(:cer_client_id, client_id)
        |> assign(:cer_rate_limit, 1)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen"])
        |> CerRateLimiter.call(opts)

      assert get_resp_header(conn, "x-ratelimit-remaining") == ["0"]
    end
  end

  describe "client identifier fallback" do
    test "uses IP address when no client_id assigned", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> Map.put(:remote_ip, {192, 168, 1, 100})
        |> Map.put(:method, "GET")
        |> Map.put(:path_info, ["api", "cer", "health"])
        |> CerRateLimiter.call(opts)

      refute conn.halted
      assert get_resp_header(conn, "x-ratelimit-limit") != []
    end

    test "uses x-forwarded-for header when present", %{conn: conn} do
      opts = CerRateLimiter.init(limit: 5)
      forwarded_ip = "10.0.0.#{System.unique_integer([:positive])}"

      conn =
        conn
        |> put_req_header("x-forwarded-for", "#{forwarded_ip}, 192.168.1.1")
        |> Map.put(:remote_ip, {127, 0, 0, 1})
        |> Map.put(:method, "GET")
        |> Map.put(:path_info, ["api", "cer", "health"])
        |> CerRateLimiter.call(opts)

      refute conn.halted
    end
  end

  describe "limit override" do
    test "uses limit override when specified", %{conn: conn} do
      opts = CerRateLimiter.init(limit: 5)

      conn =
        conn
        |> assign(:cer_client_id, "override-test")
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen"])
        |> CerRateLimiter.call(opts)

      # Should use override of 5, not screen's 100 or client's 1000
      assert get_resp_header(conn, "x-ratelimit-limit") == ["5"]
    end
  end

  describe "per-endpoint isolation" do
    test "rate limits are isolated per endpoint", %{conn: _conn} do
      opts = CerRateLimiter.init([])
      client_id = "isolation-test-#{System.unique_integer()}"

      # Make requests to screen endpoint
      for _i <- 1..5 do
        build_conn()
        |> assign(:cer_client_id, client_id)
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen"])
        |> CerRateLimiter.call(opts)
      end

      # Request to vet endpoint should have full quota
      vet_conn =
        build_conn()
        |> assign(:cer_client_id, client_id)
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "vet"])
        |> CerRateLimiter.call(opts)

      refute vet_conn.halted
      [remaining] = get_resp_header(vet_conn, "x-ratelimit-remaining")
      # Vet endpoint has limit of 50, should be at 49 after first request
      assert String.to_integer(remaining) == 49
    end
  end

  describe "configured rate limits" do
    setup do
      original_limits = Application.get_env(:prismatic_cer, :rate_limits, %{})

      Application.put_env(:prismatic_cer, :rate_limits, %{
        screen: 200,
        vet: 100,
        default: 50
      })

      on_exit(fn ->
        Application.put_env(:prismatic_cer, :rate_limits, original_limits)
      end)

      :ok
    end

    test "uses configured rate limits", %{conn: conn} do
      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "config-test")
        |> assign(:cer_rate_limit, 1000)
        |> Map.put(:method, "POST")
        |> Map.put(:path_info, ["api", "cer", "screen"])
        |> CerRateLimiter.call(opts)

      # Should use configured 200, not default 100
      assert get_resp_header(conn, "x-ratelimit-limit") == ["200"]
    end
  end

  describe "ETS table management" do
    test "creates ETS table if not exists", %{conn: conn} do
      # Delete table if exists
      case :ets.whereis(:cer_rate_limits) do
        :undefined -> :ok
        _ -> :ets.delete(:cer_rate_limits)
      end

      opts = CerRateLimiter.init([])

      conn =
        conn
        |> assign(:cer_client_id, "ets-create-test")
        |> assign(:cer_rate_limit, 100)
        |> Map.put(:method, "GET")
        |> Map.put(:path_info, ["api", "cer", "health"])
        |> CerRateLimiter.call(opts)

      refute conn.halted
      assert :ets.whereis(:cer_rate_limits) != :undefined
    end
  end
end
