defmodule AppAiDriftWeb.Plugs.RateLimiterTest do
  use ExUnit.Case, async: false
  use Plug.Test

  alias AppAiDriftWeb.Plugs.RateLimiter

  describe "rate limiting" do
    setup do
      # Clean up any existing ETS tables
      case :ets.whereis(:ai_drift_rate_limiter) do
        :undefined -> :ok
        _tid -> :ets.delete(:ai_drift_rate_limiter)
      end

      System.put_env("AI_DRIFT_RATE_LIMITING", "true")

      on_exit(fn ->
        System.delete_env("AI_DRIFT_RATE_LIMITING")

        case :ets.whereis(:ai_drift_rate_limiter) do
          :undefined -> :ok
          _tid -> :ets.delete(:ai_drift_rate_limiter)
        end
      end)

      :ok
    end

    test "allows requests within rate limit" do
      opts = RateLimiter.init(requests_per_minute: 60, burst_size: 5)

      # Make 5 requests (within burst limit)
      for i <- 1..5 do
        conn =
          conn(:get, "/api/test")
          |> Map.put(:remote_ip, {127, 0, 0, 1})
          |> RateLimiter.call(opts)

        refute conn.halted, "Request #{i} should not be rate limited"

        # Check rate limit headers
        assert [limit] = get_resp_header(conn, "x-ratelimit-limit")
        assert [remaining] = get_resp_header(conn, "x-ratelimit-remaining")
        assert String.to_integer(limit) == 60
        assert String.to_integer(remaining) >= 0
      end
    end

    test "blocks requests exceeding burst limit" do
      opts = RateLimiter.init(requests_per_minute: 60, burst_size: 3)

      # Make 3 requests (at burst limit)
      for _ <- 1..3 do
        conn =
          conn(:get, "/api/test")
          |> Map.put(:remote_ip, {127, 0, 0, 1})
          |> RateLimiter.call(opts)

        refute conn.halted
      end

      # 4th request should be rate limited
      conn =
        conn(:get, "/api/test")
        |> Map.put(:remote_ip, {127, 0, 0, 1})
        |> RateLimiter.call(opts)

      assert conn.status == 429
      assert conn.halted

      # Check retry-after header
      assert [retry_after] = get_resp_header(conn, "retry-after")
      assert String.to_integer(retry_after) > 0

      {:ok, body} = Jason.decode(conn.resp_body)
      assert body["error"] == "Too Many Requests"
      assert body["retry_after"] > 0
    end

    test "tracks rate limits per IP" do
      opts = RateLimiter.init(requests_per_minute: 60, burst_size: 2, key_type: :ip)

      # Two requests from IP 1
      for _ <- 1..2 do
        conn =
          conn(:get, "/api/test")
          |> Map.put(:remote_ip, {192, 168, 1, 1})
          |> RateLimiter.call(opts)

        refute conn.halted
      end

      # Third request from IP 1 should be blocked
      conn =
        conn(:get, "/api/test")
        |> Map.put(:remote_ip, {192, 168, 1, 1})
        |> RateLimiter.call(opts)

      assert conn.status == 429
      assert conn.halted

      # But requests from IP 2 should work
      conn =
        conn(:get, "/api/test")
        |> Map.put(:remote_ip, {192, 168, 1, 2})
        |> RateLimiter.call(opts)

      refute conn.halted
    end

    test "tracks rate limits per user" do
      opts = RateLimiter.init(requests_per_minute: 60, burst_size: 2, key_type: :user)

      # Two requests from user1
      for _ <- 1..2 do
        conn =
          conn(:get, "/api/test")
          |> Map.put(:remote_ip, {127, 0, 0, 1})
          |> assign(:current_user, "user1")
          |> RateLimiter.call(opts)

        refute conn.halted
      end

      # Third request from user1 should be blocked
      conn =
        conn(:get, "/api/test")
        |> Map.put(:remote_ip, {127, 0, 0, 1})
        |> assign(:current_user, "user1")
        |> RateLimiter.call(opts)

      assert conn.status == 429

      # But requests from user2 should work
      conn =
        conn(:get, "/api/test")
        |> Map.put(:remote_ip, {127, 0, 0, 1})
        |> assign(:current_user, "user2")
        |> RateLimiter.call(opts)

      refute conn.halted
    end

    test "whitelists specified IPs" do
      opts =
        RateLimiter.init(
          requests_per_minute: 60,
          burst_size: 1,
          key_type: :ip,
          whitelist: ["127.0.0.1"]
        )

      # Make many requests from whitelisted IP
      for _ <- 1..10 do
        conn =
          conn(:get, "/api/test")
          |> Map.put(:remote_ip, {127, 0, 0, 1})
          |> RateLimiter.call(opts)

        refute conn.halted, "Whitelisted IP should never be rate limited"
      end
    end

    test "handles X-Forwarded-For header" do
      opts = RateLimiter.init(requests_per_minute: 60, burst_size: 2, key_type: :ip)

      # Two requests with same forwarded IP
      for _ <- 1..2 do
        conn =
          conn(:get, "/api/test")
          |> put_req_header("x-forwarded-for", "10.0.0.1, 192.168.1.1")
          |> Map.put(:remote_ip, {127, 0, 0, 1})
          |> RateLimiter.call(opts)

        refute conn.halted
      end

      # Third request should be blocked
      conn =
        conn(:get, "/api/test")
        |> put_req_header("x-forwarded-for", "10.0.0.1, 192.168.1.1")
        |> Map.put(:remote_ip, {127, 0, 0, 1})
        |> RateLimiter.call(opts)

      assert conn.status == 429
    end

    test "bypasses rate limiting when disabled" do
      System.put_env("AI_DRIFT_RATE_LIMITING", "false")
      opts = RateLimiter.init(requests_per_minute: 1, burst_size: 1)

      # Make many requests
      for _ <- 1..10 do
        conn =
          conn(:get, "/api/test")
          |> Map.put(:remote_ip, {127, 0, 0, 1})
          |> RateLimiter.call(opts)

        refute conn.halted, "Rate limiting should be disabled"
      end
    end
  end
end
