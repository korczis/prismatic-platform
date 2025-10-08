defmodule PrismaticWeb.Plugs.SecurityMiddlewareTest do
  @moduledoc """
  Unit tests for security middleware functionality without database dependencies.
  """

  use ExUnit.Case, async: true

  import Plug.Conn
  import Plug.Test

  alias PrismaticWeb.Plugs.CORS
  alias PrismaticWeb.Plugs.InputValidator
  alias PrismaticWeb.Plugs.RateLimiter
  alias PrismaticWeb.Plugs.RequestLogger

  describe "Rate Limiter" do
    test "allows requests within limit" do
      opts = RateLimiter.init(rate_limit: 10, window_size: 60)

      conn =
        :get
        |> conn("/test")
        |> put_req_header("x-forwarded-for", "1.2.3.4")
        |> RateLimiter.call(opts)

      refute conn.halted
      assert get_resp_header(conn, "x-ratelimit-limit") == ["10"]
    end

    test "blocks requests exceeding limit" do
      opts = RateLimiter.init(rate_limit: 1, window_size: 60)

      # First request should pass
      conn1 =
        :get
        |> conn("/test")
        |> put_req_header("x-forwarded-for", "1.2.3.5")
        |> RateLimiter.call(opts)

      refute conn1.halted

      # Second request should be blocked
      conn2 =
        :get
        |> conn("/test")
        |> put_req_header("x-forwarded-for", "1.2.3.5")
        |> RateLimiter.call(opts)

      assert conn2.halted
      assert conn2.status == 429
      assert get_resp_header(conn2, "x-ratelimit-remaining") == ["0"]
    end
  end

  describe "CORS" do
    test "allows configured origins" do
      opts = CORS.init(origins: ["http://localhost:4000"])

      conn =
        :get
        |> conn("/api/test")
        |> put_req_header("origin", "http://localhost:4000")
        |> CORS.call(opts)

      assert get_resp_header(conn, "access-control-allow-origin") == ["http://localhost:4000"]
      assert get_resp_header(conn, "access-control-allow-credentials") == ["true"]
    end

    test "blocks disallowed origins" do
      opts = CORS.init(origins: ["http://localhost:4000"])

      conn =
        :get
        |> conn("/api/test")
        |> put_req_header("origin", "http://malicious.com")
        |> CORS.call(opts)

      assert get_resp_header(conn, "access-control-allow-origin") == []
    end

    test "handles preflight OPTIONS requests" do
      opts = CORS.init(origins: ["http://localhost:4000"])

      conn =
        :options
        |> conn("/api/test")
        |> put_req_header("origin", "http://localhost:4000")
        |> put_req_header("access-control-request-method", "POST")
        |> CORS.call(opts)

      assert conn.status == 200
      assert conn.halted
      assert get_resp_header(conn, "access-control-allow-methods") != []
    end
  end

  describe "Input Validator" do
    test "allows valid query parameters" do
      conn =
        :get
        |> conn("/apps?capability=ops&status=active")
        |> fetch_query_params()
        |> InputValidator.call([])

      refute conn.halted
    end

    test "blocks SQL injection attempts" do
      malicious_query = "'; DROP TABLE users; --"

      conn =
        :get
        |> conn("/apps?q=#{URI.encode(malicious_query)}")
        |> fetch_query_params()
        |> InputValidator.call([])

      assert conn.halted
      assert conn.status == 400
    end

    test "blocks XSS attempts" do
      xss_payload = "<script>alert('xss')</script>"

      conn =
        :get
        |> conn("/apps?q=#{URI.encode(xss_payload)}")
        |> fetch_query_params()
        |> InputValidator.call([])

      assert conn.halted
      assert conn.status == 400
    end

    test "validates parameter lengths" do
      long_query = String.duplicate("a", 1000)

      conn =
        :get
        |> conn("/apps?q=#{long_query}")
        |> fetch_query_params()
        |> InputValidator.call([])

      assert conn.halted
      assert conn.status == 400
    end

    test "sanitizes valid input" do
      conn =
        :get
        |> conn("/apps?q=test%20query")
        |> fetch_query_params()
        |> InputValidator.call([])

      refute conn.halted
      # Input should be sanitized but request allowed
      assert conn.query_params["q"]
    end
  end

  describe "Request Logger" do
    test "logs requests without errors" do
      opts = RequestLogger.init(include_query_params: false)

      conn =
        :get
        |> conn("/test")
        |> put_req_header("user-agent", "test-agent")
        |> RequestLogger.call(opts)

      refute conn.halted
      # Logger should have been called (we can't easily test logs in unit tests)
    end

    test "handles missing headers gracefully" do
      opts = RequestLogger.init(log_headers: true, include_query_params: false)

      conn =
        :get
        |> conn("/test")
        |> RequestLogger.call(opts)

      refute conn.halted
    end
  end

  describe "Integration" do
    test "all middleware works together" do
      rate_limiter_opts = RateLimiter.init(rate_limit: 100, window_size: 60)
      cors_opts = CORS.init(origins: ["http://localhost:4000"])
      input_validator_opts = InputValidator.init([])
      request_logger_opts = RequestLogger.init(include_query_params: false)

      conn =
        :get
        |> conn("/apps?capability=ops")
        |> put_req_header("origin", "http://localhost:4000")
        |> put_req_header("user-agent", "test-browser")
        |> put_req_header("x-forwarded-for", "192.168.1.100")
        |> fetch_query_params()
        |> RequestLogger.call(request_logger_opts)
        |> RateLimiter.call(rate_limiter_opts)
        |> CORS.call(cors_opts)
        |> InputValidator.call(input_validator_opts)

      refute conn.halted
      # CORS headers should be set
      assert get_resp_header(conn, "access-control-allow-origin") == ["http://localhost:4000"]
      # Rate limit headers should be set
      assert get_resp_header(conn, "x-ratelimit-limit") == ["100"]
    end

    test "security chain blocks malicious requests" do
      rate_limiter_opts = RateLimiter.init(rate_limit: 100, window_size: 60)
      cors_opts = CORS.init(origins: ["http://localhost:4000"])
      input_validator_opts = InputValidator.init([])
      request_logger_opts = RequestLogger.init(include_query_params: false)

      # Test with malicious input
      malicious_query = "<script>alert('xss')</script>"

      conn =
        :get
        |> conn("/apps?q=#{URI.encode(malicious_query)}")
        |> put_req_header("origin", "http://malicious.com")
        |> fetch_query_params()
        |> RequestLogger.call(request_logger_opts)
        |> RateLimiter.call(rate_limiter_opts)
        |> CORS.call(cors_opts)
        |> InputValidator.call(input_validator_opts)

      # Should be blocked by input validator
      assert conn.halted
      assert conn.status == 400
      # CORS should not allow malicious origin
      assert get_resp_header(conn, "access-control-allow-origin") == []
    end
  end
end
