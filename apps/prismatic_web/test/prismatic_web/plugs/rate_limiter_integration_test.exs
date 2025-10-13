defmodule PrismaticWeb.Plugs.RateLimiterIntegrationTest do
  use PrismaticWeb.ConnCase, async: false

  alias PrismaticWeb.Plugs.RateLimiter

  setup do
    # Clean up ETS table before each test
    case :ets.whereis(:rate_limit_table) do
      :undefined -> :ok
      _ref -> :ets.delete_all_objects(:rate_limit_table)
    end

    :ok
  end

  describe "RateLimiter plug" do
    test "allows requests under rate limit", %{conn: conn} do
      opts = RateLimiter.init(rate_limit: 10, window_size: 60)

      # Make 5 requests - all should succeed
      results =
        for _i <- 1..5 do
          conn
          |> RateLimiter.call(opts)
          |> Map.get(:halted)
        end

      assert Enum.all?(results, &(&1 == false))
    end

    test "blocks requests over rate limit", %{conn: conn} do
      opts = RateLimiter.init(rate_limit: 5, window_size: 60)

      # Make 6 requests - last one should be blocked
      results =
        for _i <- 1..6 do
          conn
          |> RateLimiter.call(opts)
          |> Map.get(:halted)
        end

      # First 5 should pass, last one should be halted
      assert Enum.take(results, 5) == [false, false, false, false, false]
      assert List.last(results) == true
    end

    test "returns 429 status when rate limited", %{conn: conn} do
      opts = RateLimiter.init(rate_limit: 2, window_size: 60)

      # Exhaust rate limit
      conn = RateLimiter.call(conn, opts)
      conn = RateLimiter.call(conn, opts)

      # This should be rate limited
      conn = RateLimiter.call(conn, opts)

      assert conn.status == 429
      assert conn.halted == true
    end

    test "includes rate limit headers in response", %{conn: conn} do
      opts = RateLimiter.init(rate_limit: 10, window_size: 60)

      conn = RateLimiter.call(conn, opts)

      assert ["10"] = get_resp_header(conn, "x-ratelimit-limit")
      assert [remaining] = get_resp_header(conn, "x-ratelimit-remaining")
      assert String.to_integer(remaining) < 10
      assert [_reset] = get_resp_header(conn, "x-ratelimit-reset")
    end

    test "includes retry-after header when rate limited", %{conn: conn} do
      opts = RateLimiter.init(rate_limit: 1, window_size: 60)

      # Exhaust rate limit
      conn = RateLimiter.call(conn, opts)

      # This should be rate limited
      conn = RateLimiter.call(conn, opts)

      assert [retry_after] = get_resp_header(conn, "retry-after")
      assert String.to_integer(retry_after) > 0
    end

    test "tracks different clients independently", %{conn: conn} do
      opts = RateLimiter.init(rate_limit: 2, window_size: 60)

      # Client 1 exhausts their limit
      conn1 = %{conn | remote_ip: {127, 0, 0, 1}}
      conn1 = RateLimiter.call(conn1, opts)
      conn1 = RateLimiter.call(conn1, opts)
      conn1 = RateLimiter.call(conn1, opts)

      # Client 2 should still have their full limit
      conn2 = %{conn | remote_ip: {127, 0, 0, 2}}
      conn2 = RateLimiter.call(conn2, opts)

      assert conn1.halted == true
      assert conn2.halted == false
    end

    test "uses API key for rate limiting when present", %{conn: conn} do
      opts = RateLimiter.init(rate_limit: 2, window_size: 60)

      # Two different API keys should have independent limits
      conn1 = put_req_header(conn, "x-api-key", "key1")
      conn1 = RateLimiter.call(conn1, opts)
      conn1 = RateLimiter.call(conn1, opts)
      conn1 = RateLimiter.call(conn1, opts)

      conn2 = put_req_header(conn, "x-api-key", "key2")
      conn2 = RateLimiter.call(conn2, opts)

      assert conn1.halted == true
      assert conn2.halted == false
    end

    test "respects burst allowance configuration", %{conn: conn} do
      opts = RateLimiter.init(rate_limit: 5, window_size: 60, burst_allowance: 2)

      # Should allow rate_limit requests
      results =
        for _i <- 1..5 do
          conn
          |> RateLimiter.call(opts)
          |> Map.get(:halted)
        end

      assert Enum.all?(results, &(&1 == false))
    end

    test "returns JSON error response when rate limited", %{conn: conn} do
      opts = RateLimiter.init(rate_limit: 1, window_size: 60)

      # Exhaust rate limit
      conn = RateLimiter.call(conn, opts)
      conn = RateLimiter.call(conn, opts)

      assert conn.status == 429

      # Parse response body
      {:ok, body} = Jason.decode(conn.resp_body)
      assert body["error"] == "Rate limit exceeded"
      assert body["code"] == "RATE_LIMIT_EXCEEDED"
      assert Map.has_key?(body, "timestamp")
    end
  end
end
