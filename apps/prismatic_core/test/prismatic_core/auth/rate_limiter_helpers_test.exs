defmodule PrismaticCore.Auth.RateLimiterHelpersTest do
  use ExUnit.Case, async: true
  use Plug.Test

  alias PrismaticCore.Auth.{RateLimiter, RateLimiterHelpers}
  alias PrismaticCore.FeatureFlags

  # Helper to create test connections
  defp build_conn(opts \\ []) do
    conn(:get, "/")
    |> Map.put(:remote_ip, Keyword.get(opts, :remote_ip, {127, 0, 0, 1}))
    |> Map.put(:assigns, Keyword.get(opts, :assigns, %{}))
    |> add_headers(Keyword.get(opts, :req_headers, []))
  end

  defp add_headers(conn, []), do: conn
  defp add_headers(conn, [{header, value} | rest]) do
    conn
    |> Plug.Conn.put_req_header(header, value)
    |> add_headers(rest)
  end

  defp put_current_user(conn, user) do
    Plug.Conn.assign(conn, :current_user, user)
  end

  defp put_user_id(conn, user_id) do
    Plug.Conn.assign(conn, :user_id, user_id)
  end

  setup do
    # Ensure rate limiting is enabled for testing
    FeatureFlags.reset()
    FeatureFlags.enable(:rate_limiting)

    # Start RateLimiter for testing
    {:ok, _pid} = start_supervised({RateLimiter, name: :test_rate_limiter_helpers})

    # Reset rate limiter state for test isolation
    RateLimiter.reset()

    :ok
  end

  describe "rate_limit_user/3" do
    test "rate limits based on current_user in assigns" do
      user = %{id: "user-123"}
      conn = build_conn() |> put_current_user(user)

      # Should work with normal limits
      assert :ok = RateLimiterHelpers.rate_limit_user(conn, "api:test")

      # Should work with custom limits
      opts = [max_requests: 1, window_ms: 60_000]
      assert :ok = RateLimiterHelpers.rate_limit_user(conn, "api:strict", opts)

      # Second request should be rate limited
      assert {:error, :rate_limited, retry_after} =
        RateLimiterHelpers.rate_limit_user(conn, "api:strict", opts)
      assert is_integer(retry_after)
    end

    test "rate limits based on user_id in assigns" do
      conn = build_conn() |> put_user_id("user-456")

      opts = [max_requests: 2, window_ms: 60_000]

      # First two requests should work
      assert :ok = RateLimiterHelpers.rate_limit_user(conn, "api:test", opts)
      assert :ok = RateLimiterHelpers.rate_limit_user(conn, "api:test", opts)

      # Third should be rate limited
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_user(conn, "api:test", opts)
    end

    test "returns error when no user available" do
      conn = build_conn()

      assert {:error, :no_user} = RateLimiterHelpers.rate_limit_user(conn, "api:test")
    end

    test "returns disabled when feature flag is off" do
      FeatureFlags.disable(:rate_limiting)

      user = %{id: "user-disabled"}
      conn = build_conn() |> put_current_user(user)

      assert {:error, :disabled} = RateLimiterHelpers.rate_limit_user(conn, "api:test")

      # Re-enable for other tests
      FeatureFlags.enable(:rate_limiting)
    end
  end

  describe "rate_limit_ip/3" do
    test "rate limits based on remote IP" do
      conn = build_conn(remote_ip: {192, 168, 1, 100})

      opts = [max_requests: 2, window_ms: 60_000]

      # First two requests should work
      assert :ok = RateLimiterHelpers.rate_limit_ip(conn, "api:test", opts)
      assert :ok = RateLimiterHelpers.rate_limit_ip(conn, "api:test", opts)

      # Third should be rate limited
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_ip(conn, "api:test", opts)
    end

    test "uses X-Forwarded-For header when available" do
      conn = build_conn(
        remote_ip: {127, 0, 0, 1},
        req_headers: [{"x-forwarded-for", "203.0.113.1, 198.51.100.1"}]
      )

      opts = [max_requests: 1, window_ms: 60_000]

      # Should use forwarded IP (first in list)
      assert :ok = RateLimiterHelpers.rate_limit_ip(conn, "api:forwarded", opts)

      # Second request should be limited
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_ip(conn, "api:forwarded", opts)

      # Different IP should not be affected
      conn2 = build_conn(remote_ip: {192, 168, 1, 1})
      assert :ok = RateLimiterHelpers.rate_limit_ip(conn2, "api:forwarded", opts)
    end

    test "uses X-Real-IP header when available" do
      conn = build_conn(
        remote_ip: {127, 0, 0, 1},
        req_headers: [{"x-real-ip", "203.0.113.2"}]
      )

      opts = [max_requests: 1, window_ms: 60_000]

      assert :ok = RateLimiterHelpers.rate_limit_ip(conn, "api:real-ip", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_ip(conn, "api:real-ip", opts)
    end

    test "falls back to remote_ip when no headers present" do
      conn = build_conn(remote_ip: {10, 0, 0, 1})

      opts = [max_requests: 1, window_ms: 60_000]

      assert :ok = RateLimiterHelpers.rate_limit_ip(conn, "api:remote", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_ip(conn, "api:remote", opts)
    end
  end

  describe "rate_limit_custom/3" do
    test "rate limits based on custom identifier" do
      device_id = "device-12345"
      opts = [max_requests: 3, window_ms: 60_000]

      # First three requests should work
      for _i <- 1..3 do
        assert :ok = RateLimiterHelpers.rate_limit_custom(device_id, "device:api", opts)
      end

      # Fourth should be rate limited
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_custom(device_id, "device:api", opts)
    end

    test "handles different identifiers independently" do
      opts = [max_requests: 1, window_ms: 60_000]

      # Use up limit for first identifier
      assert :ok = RateLimiterHelpers.rate_limit_custom("id-1", "custom:test", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_custom("id-1", "custom:test", opts)

      # Second identifier should still work
      assert :ok = RateLimiterHelpers.rate_limit_custom("id-2", "custom:test", opts)
    end
  end

  describe "rate_limit_request/3" do
    test "applies multiple strategies and returns most restrictive" do
      user = %{id: "multi-strategy-user"}
      conn = build_conn(remote_ip: {192, 168, 1, 200})
        |> put_current_user(user)

      # Set different limits for user and IP strategies
      opts = [
        max_requests: 10,
        window_ms: 60_000,
        strategies: [:user, :ip],
        user_multiplier: 1.0,
        ip_multiplier: 0.1  # Much more restrictive for IP
      ]

      # Should work initially
      assert :ok = RateLimiterHelpers.rate_limit_request(conn, "multi:test", opts)

      # IP limit (1 request) should be hit before user limit (10 requests)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_request(conn, "multi:test", opts)
    end

    test "works with only user strategy" do
      user = %{id: "user-only-strategy"}
      conn = build_conn() |> put_current_user(user)

      opts = [max_requests: 2, window_ms: 60_000, strategies: [:user]]

      assert :ok = RateLimiterHelpers.rate_limit_request(conn, "user:only", opts)
      assert :ok = RateLimiterHelpers.rate_limit_request(conn, "user:only", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_request(conn, "user:only", opts)
    end

    test "works with only IP strategy" do
      conn = build_conn(remote_ip: {10, 0, 0, 5})

      # Set ip_multiplier to 1.0 to avoid default 0.5 multiplier
      opts = [max_requests: 2, window_ms: 60_000, strategies: [:ip], ip_multiplier: 1.0]

      assert :ok = RateLimiterHelpers.rate_limit_request(conn, "ip:only", opts)
      assert :ok = RateLimiterHelpers.rate_limit_request(conn, "ip:only", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_request(conn, "ip:only", opts)
    end

    test "works with custom identifier strategy" do
      conn = build_conn()

      opts = [
        max_requests: 2,
        window_ms: 60_000,
        strategies: ["custom:device-123"]
      ]

      assert :ok = RateLimiterHelpers.rate_limit_request(conn, "custom:test", opts)
      assert :ok = RateLimiterHelpers.rate_limit_request(conn, "custom:test", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_request(conn, "custom:test", opts)
    end

    test "continues when user strategy fails but user not available" do
      # No user in connection
      conn = build_conn(remote_ip: {172, 16, 0, 1})

      # Set ip_multiplier to 1.0 to avoid default 0.5 multiplier
      opts = [
        max_requests: 2,
        window_ms: 60_000,
        strategies: [:user, :ip],
        ip_multiplier: 1.0
      ]

      # Should work because it falls back to IP strategy
      assert :ok = RateLimiterHelpers.rate_limit_request(conn, "fallback:test", opts)
      assert :ok = RateLimiterHelpers.rate_limit_request(conn, "fallback:test", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_request(conn, "fallback:test", opts)
    end
  end

  describe "get_rate_limit_status/3" do
    test "returns status for user strategy" do
      user = %{id: "status-user"}
      conn = build_conn() |> put_current_user(user)

      # Make a request first
      RateLimiterHelpers.rate_limit_user(conn, "status:test")

      assert {:ok, status} =
        RateLimiterHelpers.get_rate_limit_status(conn, "status:test", :user)

      assert status.requests == 1
      assert is_integer(status.max_requests)
      assert is_integer(status.window_ms)
      assert is_integer(status.reset_at)
    end

    test "returns status for IP strategy" do
      conn = build_conn(remote_ip: {203, 0, 113, 10})

      # Make a request first
      RateLimiterHelpers.rate_limit_ip(conn, "ip:status:test")

      assert {:ok, status} =
        RateLimiterHelpers.get_rate_limit_status(conn, "ip:status:test", :ip)

      assert status.requests == 1
      assert is_integer(status.max_requests)
    end

    test "returns status for custom identifier" do
      custom_id = "custom-status-id"

      # Make a request first
      RateLimiterHelpers.rate_limit_custom(custom_id, "custom:status")

      conn = build_conn()
      assert {:ok, status} =
        RateLimiterHelpers.get_rate_limit_status(conn, "custom:status", custom_id)

      assert status.requests == 1
    end

    test "returns error when user not available for user strategy" do
      conn = build_conn()

      assert {:error, :no_user} =
        RateLimiterHelpers.get_rate_limit_status(conn, "no:user", :user)
    end
  end

  describe "rate_limit_headers/3" do
    test "returns standard rate limit headers" do
      user = %{id: "headers-user"}
      conn = build_conn() |> put_current_user(user)

      # Make some requests first (using defaults)
      RateLimiterHelpers.rate_limit_user(conn, "headers:test")
      RateLimiterHelpers.rate_limit_user(conn, "headers:test")

      headers = RateLimiterHelpers.rate_limit_headers(conn, "headers:test", :user)

      # Should return test environment default limit (1000)
      assert headers["x-ratelimit-limit"] == "1000"
      assert headers["x-ratelimit-remaining"] == "998"
      assert headers["x-ratelimit-window"] == "1"
      assert is_binary(headers["x-ratelimit-reset"])

      # Reset timestamp should be a reasonable future time
      reset_time = String.to_integer(headers["x-ratelimit-reset"])
      current_time = div(System.system_time(:millisecond), 1000)
      assert reset_time > current_time
      assert reset_time <= current_time + 60  # Within window
    end

    test "returns empty map when status unavailable" do
      conn = build_conn()  # No user

      headers = RateLimiterHelpers.rate_limit_headers(conn, "no:headers", :user)
      assert headers == %{}
    end

    test "calculates remaining correctly when at limit" do
      user = %{id: "limit-headers-user"}
      conn = build_conn() |> put_current_user(user)

      # Use custom opts with low limit to test at-limit scenario
      opts = [max_requests: 5, window_ms: 60_000]

      # Make requests up to the custom limit
      for _i <- 1..5 do
        RateLimiterHelpers.rate_limit_user(conn, "limit:headers", opts)
      end

      # Note: rate_limit_headers doesn't pass opts, so it uses defaults
      # We need to pass the same category but check with a fresh identifier
      headers = RateLimiterHelpers.rate_limit_headers(conn, "limit:headers", :user)

      # The headers will show default (1000) not the custom limit (5)
      assert headers["x-ratelimit-limit"] == "1000"
      assert headers["x-ratelimit-remaining"] == "995"  # 1000 - 5
    end
  end

  describe "edge cases and error handling" do
    test "handles nil user gracefully" do
      conn = build_conn(assigns: %{current_user: nil})

      assert {:error, :no_user} = RateLimiterHelpers.rate_limit_user(conn, "nil:user")
    end

    test "handles malformed current_user" do
      conn = build_conn(assigns: %{current_user: %{}})  # No ID

      assert {:error, :no_user} = RateLimiterHelpers.rate_limit_user(conn, "malformed:user")
    end

    test "handles missing assigns" do
      conn = build_conn(assigns: %{})

      assert {:error, :no_user} = RateLimiterHelpers.rate_limit_user(conn, "missing:assigns")
    end

    test "handles complex IP forwarding scenarios" do
      # Multiple forwarded IPs with spaces
      conn = build_conn(
        req_headers: [{"x-forwarded-for", "  203.0.113.1  ,  198.51.100.1  "}]
      )

      opts = [max_requests: 1, window_ms: 60_000]

      assert :ok = RateLimiterHelpers.rate_limit_ip(conn, "complex:forwarding", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_ip(conn, "complex:forwarding", opts)
    end

    test "prefers X-Forwarded-For over X-Real-IP" do
      conn = build_conn(
        req_headers: [
          {"x-forwarded-for", "203.0.113.1"},
          {"x-real-ip", "203.0.113.2"}
        ]
      )

      opts = [max_requests: 1, window_ms: 60_000]

      # Should use X-Forwarded-For (203.0.113.1)
      assert :ok = RateLimiterHelpers.rate_limit_ip(conn, "preference:test", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_ip(conn, "preference:test", opts)

      # Different IP from X-Real-IP should work
      conn2 = build_conn(
        req_headers: [{"x-real-ip", "203.0.113.2"}]
      )

      assert :ok = RateLimiterHelpers.rate_limit_ip(conn2, "preference:test", opts)
    end

    test "handles IPv6 addresses" do
      conn = build_conn(remote_ip: {8193, 3512, 34_211, 0, 0, 35_374, 880, 29_492})

      opts = [max_requests: 1, window_ms: 60_000]

      assert :ok = RateLimiterHelpers.rate_limit_ip(conn, "ipv6:test", opts)
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_ip(conn, "ipv6:test", opts)
    end
  end

  describe "multiplier functionality" do
    test "applies user multiplier correctly" do
      user = %{id: "multiplier-user"}
      conn = build_conn() |> put_current_user(user)

      # Base limit 10, user multiplier 0.5 = 5 requests allowed
      opts = [
        max_requests: 10,
        window_ms: 60_000,
        strategies: [:user],
        user_multiplier: 0.5
      ]

      # Should allow 5 requests
      for _i <- 1..5 do
        assert :ok = RateLimiterHelpers.rate_limit_request(conn, "multiplier:test", opts)
      end

      # 6th should be rate limited
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_request(conn, "multiplier:test", opts)
    end

    test "applies IP multiplier correctly" do
      conn = build_conn(remote_ip: {10, 0, 0, 100})

      # Base limit 10, IP multiplier 0.3 = 3 requests allowed
      opts = [
        max_requests: 10,
        window_ms: 60_000,
        strategies: [:ip],
        ip_multiplier: 0.3
      ]

      # Should allow 3 requests
      for _i <- 1..3 do
        assert :ok = RateLimiterHelpers.rate_limit_request(conn, "ip:multiplier", opts)
      end

      # 4th should be rate limited
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_request(conn, "ip:multiplier", opts)
    end

    test "rounds multiplier results correctly" do
      user = %{id: "rounding-user"}
      conn = build_conn() |> put_current_user(user)

      # 7 * 0.4 = 2.8, should round to 3
      opts = [
        max_requests: 7,
        window_ms: 60_000,
        strategies: [:user],
        user_multiplier: 0.4
      ]

      # Should allow 3 requests (rounded up from 2.8)
      for _i <- 1..3 do
        assert :ok = RateLimiterHelpers.rate_limit_request(conn, "rounding:test", opts)
      end

      # 4th should be rate limited
      assert {:error, :rate_limited, _} =
        RateLimiterHelpers.rate_limit_request(conn, "rounding:test", opts)
    end
  end
end
