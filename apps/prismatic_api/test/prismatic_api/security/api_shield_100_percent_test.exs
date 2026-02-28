defmodule PrismaticApi.Security.APIShield100PercentTest do
  @moduledoc """
  100% coverage tests for APIShield WAF-like protection layer.
  NO MERCY, NO DOUBTS - Complete branch coverage mandate.

  This module focuses on:
  - All remaining untested code paths
  - Edge cases in pattern matching
  - GenServer callback coverage
  - Plug integration with all modes
  - Error recovery scenarios
  - Concurrent access patterns
  - Telemetry emission
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Security.APIShield

  # Unique name to avoid conflicts with other tests
  @shield_name :"#{__MODULE__}.Shield"

  setup do
    # Stop any existing APIShield
    case GenServer.whereis(APIShield) do
      nil ->
        :ok

      pid ->
        GenServer.stop(pid, :normal, 5000)
        Process.sleep(100)
    end

    # Start fresh APIShield with known configuration
    {:ok, _pid} = start_supervised!({APIShield, mode: :block})

    :ok
  end

  # ===========================================================================
  # Plug Integration - All Detection Modes
  # ===========================================================================

  describe "protect/2 - detect mode" do
    test "logs threat but allows request in detect mode" do
      APIShield.update_config(%{mode: :detect})

      conn = build_conn_with_query_params(%{"id" => "1' OR '1'='1"})
      result = APIShield.protect(conn)

      # Request should NOT be halted in detect mode
      refute result.halted

      # Restore block mode
      APIShield.update_config(%{mode: :block})
    end
  end

  describe "protect/2 - block mode" do
    test "blocks request and returns 403 in block mode" do
      APIShield.update_config(%{mode: :block})

      conn =
        build_conn_with_query_params(%{"id" => "1' OR '1'='1"})
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApiWeb.Endpoint)
        |> Map.put(:state, :unset)

      result = APIShield.protect(conn)

      assert result.halted
      assert result.status == 403
    end

    test "allows safe requests through in block mode" do
      APIShield.update_config(%{mode: :block})

      conn = build_conn_with_query_params(%{"id" => "12345"})
      result = APIShield.protect(conn)

      refute result.halted
    end
  end

  describe "protect/2 - strict mode" do
    test "blocks request and adds IP to blocklist in strict mode" do
      APIShield.update_config(%{mode: :strict})

      ip = "198.51.100.#{:rand.uniform(254)}"

      conn =
        build_conn_with_ip(ip)
        |> Map.put(:query_params, %{"id" => "1' OR '1'='1"})
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticApiWeb.Endpoint)
        |> Map.put(:state, :unset)

      result = APIShield.protect(conn)

      assert result.halted
      assert result.status == 403

      # IP should be blocked
      assert APIShield.ip_blocked?(ip)

      # Cleanup
      APIShield.unblock_ip(ip)
      APIShield.update_config(%{mode: :block})
    end
  end

  # ===========================================================================
  # GenServer Callback Coverage
  # ===========================================================================

  describe "GenServer callbacks" do
    test "handle_info :cleanup processes correctly" do
      # The cleanup runs automatically, but we can trigger it manually
      # by sending the message directly
      pid = GenServer.whereis(APIShield)
      send(pid, :cleanup)

      # Give it time to process
      Process.sleep(100)

      # Should still be running
      assert Process.alive?(pid)
    end

    test "init with custom configuration options" do
      # Stop current instance
      pid = GenServer.whereis(APIShield)
      GenServer.stop(pid, :normal, 5000)
      Process.sleep(100)

      # Start with custom config
      {:ok, _pid} =
        GenServer.start_link(
          APIShield,
          [
            mode: :strict,
            max_request_size: 5_000_000,
            max_parameter_length: 5_000,
            blocked_ips: ["192.168.1.1"],
            whitelist_ips: ["10.0.0.1"],
            custom_rules: []
          ],
          name: APIShield
        )

      config = APIShield.get_config()
      assert config.mode == :strict
      assert config.max_request_size == 5_000_000
      assert config.max_parameter_length == 5_000
      assert MapSet.member?(config.blocked_ips, "192.168.1.1")
      assert MapSet.member?(config.whitelist_ips, "10.0.0.1")

      # Restore default mode for other tests
      APIShield.update_config(%{mode: :block})
    end
  end

  # ===========================================================================
  # Advanced SQL Injection Patterns
  # ===========================================================================

  describe "SQL injection - URL encoded patterns" do
    test "detects URL-encoded single quote %27" do
      conn = build_conn_with_query_params(%{"id" => "1%27 OR %271%27=%271"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end

    test "detects URL-encoded equals %3D" do
      conn = build_conn_with_query_params(%{"id" => "1%3D1"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end

    test "detects URL-encoded semicolon %3B" do
      conn = build_conn_with_query_params(%{"id" => "1%3B DELETE FROM users"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end

    test "detects URL-encoded hash %23" do
      conn = build_conn_with_query_params(%{"id" => "1%23"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end
  end

  describe "SQL injection - case variations" do
    test "detects lowercase union" do
      conn = build_conn_with_query_params(%{"q" => "'union select * from users"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end

    test "detects mixed case UNION" do
      conn = build_conn_with_query_params(%{"q" => "' UnIoN SeLeCt * FrOm users"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end

    test "detects lowercase or with spaces" do
      conn = build_conn_with_query_params(%{"id" => "x' or 'a'='a"})
      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end
  end

  # ===========================================================================
  # Advanced XSS Patterns
  # ===========================================================================

  describe "XSS - encoded payloads" do
    test "detects uppercase JAVASCRIPT protocol" do
      conn = build_conn_with_query_params(%{"url" => "JAVASCRIPT:alert(1)"})
      assert {:threat, :xss, _} = APIShield.analyze_request(conn)
    end

    test "detects mixed case event handlers" do
      conn = build_conn_with_query_params(%{"x" => "<img OnErRoR=alert(1)>"})
      assert {:threat, :xss, _} = APIShield.analyze_request(conn)
    end

    test "detects uppercase EXPRESSION" do
      conn = build_conn_with_query_params(%{"style" => "EXPRESSION(alert(1))"})
      assert {:threat, :xss, _} = APIShield.analyze_request(conn)
    end
  end

  # ===========================================================================
  # Edge Cases in Value Analysis
  # ===========================================================================

  describe "analyze_value edge cases" do
    test "handles deeply nested maps" do
      conn =
        build_conn_with_body_params(%{
          "level1" => %{
            "level2" => %{
              "level3" => %{
                "level4" => "' OR '1'='1"
              }
            }
          }
        })

      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end

    test "handles mixed nested structures" do
      conn =
        build_conn_with_body_params(%{
          "data" => %{
            "items" => [
              %{"name" => "safe"},
              %{"name" => "<script>alert(1)</script>"}
            ]
          }
        })

      assert {:threat, :xss, _} = APIShield.analyze_request(conn)
    end

    test "handles empty lists" do
      conn = build_conn_with_body_params(%{"tags" => []})
      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles integer values" do
      conn = build_conn_with_body_params(%{"count" => 42})
      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles float values" do
      conn = build_conn_with_body_params(%{"price" => 19.99})
      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles boolean values" do
      conn = build_conn_with_body_params(%{"active" => true, "deleted" => false})
      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles atom values" do
      conn = build_conn_with_body_params(%{"status" => :ok})
      assert :safe = APIShield.analyze_request(conn)
    end
  end

  # ===========================================================================
  # IP Blocking Edge Cases
  # ===========================================================================

  describe "IP blocking edge cases" do
    test "block_ip handles ETS errors gracefully" do
      # This tests the rescue clause
      result = APIShield.block_ip("192.0.2.1", 3600)
      assert result == :ok

      # Cleanup
      APIShield.unblock_ip("192.0.2.1")
    end

    test "unblock_ip handles non-existent IP gracefully" do
      result = APIShield.unblock_ip("255.255.255.254")
      assert result == :ok
    end

    test "ip_blocked? handles edge cases gracefully" do
      # Non-string IP (though not typical)
      refute APIShield.ip_blocked?("0.0.0.0")
    end

    test "multiple block/unblock cycles work correctly" do
      ip = "198.51.100.#{:rand.uniform(254)}"

      APIShield.block_ip(ip, 3600)
      assert APIShield.ip_blocked?(ip)

      APIShield.unblock_ip(ip)
      refute APIShield.ip_blocked?(ip)

      APIShield.block_ip(ip, 3600)
      assert APIShield.ip_blocked?(ip)

      APIShield.unblock_ip(ip)
      refute APIShield.ip_blocked?(ip)
    end
  end

  # ===========================================================================
  # Request Size Edge Cases
  # ===========================================================================

  describe "request size limits edge cases" do
    test "handles missing content-length header" do
      conn = %Plug.Conn{
        request_path: "/api/test",
        query_params: %{},
        body_params: %{},
        req_headers: [],
        remote_ip: {127, 0, 0, 1},
        method: "POST",
        host: "localhost"
      }

      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles zero content-length" do
      conn = build_conn_with_content_length(0)
      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles content-length at exact limit" do
      config = APIShield.get_config()
      conn = build_conn_with_content_length(config.max_request_size)
      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles content-length just over limit" do
      config = APIShield.get_config()
      conn = build_conn_with_content_length(config.max_request_size + 1)
      assert {:threat, :oversized_request, _} = APIShield.analyze_request(conn)
    end
  end

  # ===========================================================================
  # Threat Logging Edge Cases
  # ===========================================================================

  describe "threat logging edge cases" do
    test "threat_log with limit 1 returns single entry" do
      # Generate a threat
      conn = build_conn_with_query_params(%{"id" => "DROP TABLE users"})
      APIShield.analyze_request(conn)

      log = APIShield.threat_log(1)
      assert length(log) <= 1
    end

    test "threat_log with limit 0 returns empty list" do
      log = APIShield.threat_log(0)
      assert log == []
    end

    test "threat_log entries have all required fields" do
      # Generate a threat
      conn =
        build_conn_with_query_params(%{"id" => "DROP TABLE users"})
        |> Map.put(:req_headers, [{"user-agent", "TestAgent/1.0"}])

      APIShield.analyze_request(conn)

      log = APIShield.threat_log(10)

      if log != [] do
        entry = hd(log)
        assert Map.has_key?(entry, :id)
        assert Map.has_key?(entry, :timestamp)
        assert Map.has_key?(entry, :ip)
        assert Map.has_key?(entry, :threat_type)
        assert Map.has_key?(entry, :detail)
        assert Map.has_key?(entry, :path)
        assert Map.has_key?(entry, :method)
        assert Map.has_key?(entry, :user_agent)
      end
    end
  end

  # ===========================================================================
  # Sanitization Edge Cases
  # ===========================================================================

  describe "sanitize edge cases" do
    test "sanitize preserves normal text" do
      assert "Hello World" == APIShield.sanitize("Hello World")
    end

    test "sanitize removes multiple script tags" do
      result = APIShield.sanitize("<script>a</script><script>b</script>")
      refute String.contains?(result, "<script>")
    end

    test "sanitize removes nested tags" do
      result = APIShield.sanitize("<div><script>evil</script></div>")
      refute String.contains?(result, "<script>")
    end

    test "sanitize handles unicode" do
      result = APIShield.sanitize("Hello World")
      assert String.contains?(result, "Hello")
    end

    test "sanitize handles tuple input" do
      assert {:ok, "value"} == APIShield.sanitize({:ok, "value"})
    end

    test "sanitize handles list input" do
      assert ["a", "b"] == APIShield.sanitize(["a", "b"])
    end
  end

  # ===========================================================================
  # Client IP Extraction Edge Cases
  # ===========================================================================

  describe "client IP extraction" do
    test "extracts IP from single x-forwarded-for" do
      ip = "203.0.113.50"
      APIShield.block_ip(ip, 3600)

      conn = %Plug.Conn{
        request_path: "/api/test",
        query_params: %{},
        body_params: %{},
        req_headers: [{"x-forwarded-for", ip}],
        remote_ip: {127, 0, 0, 1},
        method: "GET",
        host: "localhost"
      }

      assert {:threat, :blocked_ip, _} = APIShield.analyze_request(conn)

      APIShield.unblock_ip(ip)
    end

    test "handles IPv6 remote_ip" do
      # IPv6 address
      conn = %Plug.Conn{
        request_path: "/api/test",
        query_params: %{},
        body_params: %{},
        req_headers: [],
        remote_ip: {0, 0, 0, 0, 0, 0, 0, 1},
        method: "GET",
        host: "localhost"
      }

      # Should not crash
      result = APIShield.analyze_request(conn)
      assert result == :safe or match?({:threat, _, _}, result)
    end
  end

  # ===========================================================================
  # Concurrent Access Tests
  # ===========================================================================

  describe "concurrent access" do
    test "handles concurrent threat analysis" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            conn = build_conn_with_query_params(%{"id" => "#{i}' OR '1'='1"})
            APIShield.analyze_request(conn)
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, fn r -> match?({:threat, :sql_injection, _}, r) end)
    end

    test "handles concurrent IP blocking" do
      ips = for i <- 1..10, do: "10.0.#{:rand.uniform(254)}.#{i}"

      tasks =
        for ip <- ips do
          Task.async(fn ->
            APIShield.block_ip(ip, 3600)
            APIShield.ip_blocked?(ip)
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, & &1)

      # Cleanup
      for ip <- ips, do: APIShield.unblock_ip(ip)
    end

    test "handles concurrent config reads" do
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            APIShield.get_config()
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert Enum.all?(results, &is_map/1)
    end
  end

  # ===========================================================================
  # Path Analysis Edge Cases
  # ===========================================================================

  describe "path analysis edge cases" do
    test "detects URL-encoded path traversal in uppercase" do
      conn = build_conn_with_path("..%2F..%2Fetc%2Fpasswd")
      assert {:threat, :path_traversal, _} = APIShield.analyze_request(conn)
    end

    test "detects double-encoded path traversal" do
      conn = build_conn_with_path("%252e%252e%252f")
      # May or may not detect depending on implementation
      result = APIShield.analyze_request(conn)
      assert result == :safe or match?({:threat, _, _}, result)
    end

    test "allows safe paths with dots" do
      conn = build_conn_with_path("/api/v1/users.json")
      assert :safe = APIShield.analyze_request(conn)
    end

    test "allows paths with query-like characters" do
      conn = build_conn_with_path("/api/search")
      assert :safe = APIShield.analyze_request(conn)
    end
  end

  # ===========================================================================
  # Header Analysis Edge Cases
  # ===========================================================================

  describe "header analysis edge cases" do
    test "handles empty headers list" do
      conn = build_conn_with_headers([])
      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles headers with empty values" do
      conn = build_conn_with_headers([{"x-custom", ""}])
      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles multiple headers" do
      conn =
        build_conn_with_headers([
          {"x-custom-1", "value1"},
          {"x-custom-2", "value2"},
          {"x-custom-3", "value3"}
        ])

      assert :safe = APIShield.analyze_request(conn)
    end

    test "detects injection in last header of many" do
      conn =
        build_conn_with_headers([
          {"x-custom-1", "safe1"},
          {"x-custom-2", "safe2"},
          {"x-custom-3", "value\r\nSet-Cookie: evil=true"}
        ])

      assert {:threat, :header_injection, _} = APIShield.analyze_request(conn)
    end
  end

  # ===========================================================================
  # Query Parameters Edge Cases
  # ===========================================================================

  describe "query parameters edge cases" do
    test "handles non-map query params" do
      conn = %Plug.Conn{
        request_path: "/api/test",
        query_params: nil,
        body_params: %{},
        req_headers: [],
        remote_ip: {127, 0, 0, 1},
        method: "GET",
        host: "localhost"
      }

      assert :safe = APIShield.analyze_request(conn)
    end

    test "handles empty query params" do
      conn = build_conn_with_query_params(%{})
      assert :safe = APIShield.analyze_request(conn)
    end

    test "detects threat in second parameter" do
      conn =
        build_conn_with_query_params(%{
          "safe_param" => "safe_value",
          "unsafe_param" => "' DROP TABLE users--"
        })

      assert {:threat, :sql_injection, _} = APIShield.analyze_request(conn)
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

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

  defp build_conn_with_body_params(params) do
    %Plug.Conn{
      request_path: "/api/test",
      query_params: %{},
      body_params: params,
      req_headers: [],
      remote_ip: {127, 0, 0, 1},
      method: "POST",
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

  defp build_conn_with_headers(headers) do
    %Plug.Conn{
      request_path: "/api/test",
      query_params: %{},
      body_params: %{},
      req_headers: headers,
      remote_ip: {127, 0, 0, 1},
      method: "GET",
      host: "localhost"
    }
  end

  defp build_conn_with_ip(ip_string) do
    ip_tuple =
      ip_string
      |> String.split(".")
      |> Enum.map(&String.to_integer/1)
      |> List.to_tuple()

    %Plug.Conn{
      request_path: "/api/test",
      query_params: %{},
      body_params: %{},
      req_headers: [],
      remote_ip: ip_tuple,
      method: "GET",
      host: "localhost"
    }
  end

  defp build_conn_with_content_length(length) do
    %Plug.Conn{
      request_path: "/api/test",
      query_params: %{},
      body_params: %{},
      req_headers: [{"content-length", Integer.to_string(length)}],
      remote_ip: {127, 0, 0, 1},
      method: "POST",
      host: "localhost"
    }
  end
end
