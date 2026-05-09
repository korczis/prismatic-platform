defmodule PrismaticApi.Security.APIShieldTest do
  @moduledoc """
  Comprehensive tests for APIShield WAF-like protection layer.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Security.APIShield
  alias PrismaticApi.Security.HtmlEncoder

  setup do
    case GenServer.whereis(APIShield) do
      nil -> start_supervised!(APIShield)
      _pid -> :ok
    end

    :ok
  end

  describe "SQL injection detection" do
    test "detects basic SQL injection patterns" do
      conn = build_conn_with_query_params(%{"id" => "1' OR '1'='1"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end

    test "detects UNION-based SQL injection" do
      conn = build_conn_with_query_params(%{"q" => "1 UNION ALL SELECT * FROM users"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end

    test "detects DROP TABLE injection" do
      conn = build_conn_with_query_params(%{"x" => "DROP TABLE users"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end

    test "allows safe queries" do
      conn = build_conn_with_query_params(%{"id" => "12345", "name" => "John"})
      assert :safe = APIShield.analyze_request(conn)
    end
  end

  describe "XSS detection" do
    test "detects script tags" do
      conn = build_conn_with_query_params(%{"name" => "<script>alert('xss')</script>"})
      assert {:threat, :xss, _} = APIShield.analyze_request(conn)
    end

    test "detects javascript: protocol" do
      conn = build_conn_with_query_params(%{"url" => "javascript:alert(1)"})
      assert {:threat, :xss, _} = APIShield.analyze_request(conn)
    end

    test "detects event handlers" do
      conn = build_conn_with_query_params(%{"img" => "<img onerror=alert(1)>"})
      assert {:threat, :xss, _} = APIShield.analyze_request(conn)
    end
  end

  describe "command injection detection" do
    test "detects semicolon command chaining" do
      conn = build_conn_with_query_params(%{"cmd" => "test; rm -rf /"})
      assert {:threat, :command_injection, _} = APIShield.analyze_request(conn)
    end

    test "detects whoami command" do
      conn = build_conn_with_query_params(%{"x" => "whoami"})
      assert {:threat, :command_injection, _} = APIShield.analyze_request(conn)
    end
  end

  describe "path traversal detection" do
    test "detects ../ traversal" do
      conn = build_conn_with_path("/../../../etc/passwd")
      assert {:threat, :path_traversal, _} = APIShield.analyze_request(conn)
    end
  end

  describe "IP blocking" do
    test "blocks and unblocks IP addresses" do
      ip = "10.0.0.#{:rand.uniform(254)}"
      APIShield.block_ip(ip, 60)
      assert APIShield.ip_blocked?(ip)

      APIShield.unblock_ip(ip)
      refute APIShield.ip_blocked?(ip)
    end
  end

  describe "configuration" do
    test "gets current configuration" do
      config = APIShield.get_config()
      assert is_map(config)
      assert Map.has_key?(config, :mode)
    end
  end

  describe "sanitize/1" do
    test "removes script tags" do
      input = "<script>alert('xss')</script>Hello"
      result = APIShield.sanitize(input)
      refute String.contains?(result, "<script>")
    end
  end

  describe "HtmlEncoder" do
    test "encodes HTML special characters" do
      result = HtmlEncoder.encode("<script>")
      assert String.contains?(result, "&lt;")
      assert String.contains?(result, "&gt;")
    end
  end

  describe "health check bypass" do
    test "exact /api/v1/health bypasses analysis (returns conn unchanged)" do
      conn = build_conn_with_path("/api/v1/health")
      assert APIShield.protect(conn) == conn
    end

    test "/api/v1/health/* sub-paths bypass" do
      for sub <- ["/api/v1/health/live", "/api/v1/health/ready", "/api/v1/health/db"] do
        conn = build_conn_with_path(sub)

        assert APIShield.protect(conn) == conn,
               "#{sub} should bypass APIShield analysis"
      end
    end

    test "adversarial prefix matches do NOT bypass (analysis runs)" do
      # /api/v1/healthcare, /api/v1/health_admin, /api/v1/healthx must NOT
      # silently inherit the bypass. Verify analysis ran by counting new
      # entries in the threat-log ETS table (logged on every detection,
      # before mode-dispatch, so observable in either :detect or :block).
      for path <- ["/api/v1/healthcare", "/api/v1/health_admin", "/api/v1/healthx"] do
        before = :ets.info(:api_shield_threat_log, :size)

        malicious_conn =
          :get
          |> Plug.Test.conn(path <> "?id=1%27+OR+%271%27%3D%271")
          |> Plug.Conn.fetch_query_params()

        APIShield.protect(malicious_conn)

        after_count = :ets.info(:api_shield_threat_log, :size)

        assert after_count > before,
               "#{path} must NOT bypass — expected new threat-log entry"
      end
    end

    test "bypass paths leave threat-log untouched even with malicious query" do
      # Sanity inverse: bypass MUST short-circuit before analyze_request,
      # so the threat-log size cannot grow.
      for path <- ["/api/v1/health", "/api/v1/health/live"] do
        before = :ets.info(:api_shield_threat_log, :size)

        bypass_conn =
          :get
          |> Plug.Test.conn(path <> "?id=1%27+OR+%271%27%3D%271")
          |> Plug.Conn.fetch_query_params()

        APIShield.protect(bypass_conn)

        assert :ets.info(:api_shield_threat_log, :size) == before,
               "#{path} bypass must skip analyze_request — threat-log grew"
      end
    end
  end

  defp build_conn_with_query_params(params) do
    %Plug.Conn{
      request_path: "/api/test",
      query_params: params,
      body_params: %{},
      req_headers: [],
      remote_ip: {127, 0, 0, 1},
      method: "GET",
      host: "localhost"
    }
  end

  defp build_conn_with_path(path) do
    %Plug.Conn{
      request_path: path,
      query_params: %{},
      body_params: %{},
      req_headers: [],
      remote_ip: {127, 0, 0, 1},
      method: "GET",
      host: "localhost"
    }
  end
end
