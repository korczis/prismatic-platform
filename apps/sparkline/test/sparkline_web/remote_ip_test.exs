defmodule SparklineWeb.RemoteIPTest do
  use ExUnit.Case, async: true
  alias SparklineWeb.RemoteIP

  describe "parse_ip/1" do
    test "parses valid IPv4 addresses" do
      assert RemoteIP.parse_ip("127.0.0.1") == {127, 0, 0, 1}
      assert RemoteIP.parse_ip("192.168.1.1") == {192, 168, 1, 1}
      assert RemoteIP.parse_ip("10.0.0.1") == {10, 0, 0, 1}
      assert RemoteIP.parse_ip("8.8.8.8") == {8, 8, 8, 8}
    end

    test "parses valid IPv6 addresses" do
      assert RemoteIP.parse_ip("::1") == {0, 0, 0, 0, 0, 0, 0, 1}
      assert RemoteIP.parse_ip("2001:db8::1") == {8193, 3512, 0, 0, 0, 0, 0, 1}
      assert RemoteIP.parse_ip("fe80::1") == {65_152, 0, 0, 0, 0, 0, 0, 1}
    end

    test "handles whitespace" do
      assert RemoteIP.parse_ip("  127.0.0.1  ") == {127, 0, 0, 1}
      assert RemoteIP.parse_ip("\t192.168.1.1\n") == {192, 168, 1, 1}
    end

    test "returns nil for invalid inputs" do
      assert RemoteIP.parse_ip("invalid") == nil
      assert RemoteIP.parse_ip("256.256.256.256") == nil
      # Note: Erlang's :inet.parse_address treats "127.0.0" as "127.0.0.0" - valid shorthand
      assert RemoteIP.parse_ip("127.0.0") == {127, 0, 0, 0}
      assert RemoteIP.parse_ip("127.0.0.0.1") == nil
      assert RemoteIP.parse_ip("") == nil
      assert RemoteIP.parse_ip(nil) == nil
    end

    test "handles non-string inputs" do
      assert RemoteIP.parse_ip(123) == nil
      assert RemoteIP.parse_ip({127, 0, 0, 1}) == nil
      assert RemoteIP.parse_ip([]) == nil
    end
  end

  describe "client_ip/1" do
    test "extracts IP from x-forwarded-for header" do
      conn = %Plug.Conn{
        req_headers: [{"x-forwarded-for", "203.0.113.1, 198.51.100.2"}],
        remote_ip: {192, 168, 1, 1}
      }

      assert RemoteIP.client_ip(conn) == {203, 0, 113, 1}
    end

    test "extracts IP from x-real-ip header when no x-forwarded-for" do
      conn = %Plug.Conn{
        req_headers: [{"x-real-ip", "203.0.113.1"}],
        remote_ip: {192, 168, 1, 1}
      }

      assert RemoteIP.client_ip(conn) == {203, 0, 113, 1}
    end

    test "falls back to conn.remote_ip when no headers" do
      conn = %Plug.Conn{
        req_headers: [],
        remote_ip: {192, 168, 1, 1}
      }

      assert RemoteIP.client_ip(conn) == {192, 168, 1, 1}
    end

    test "handles multiple x-forwarded-for IPs correctly" do
      conn = %Plug.Conn{
        req_headers: [{"x-forwarded-for", "203.0.113.1, 198.51.100.2, 10.0.0.1"}],
        remote_ip: {192, 168, 1, 1}
      }

      # Should take the first IP (original client)
      assert RemoteIP.client_ip(conn) == {203, 0, 113, 1}
    end

    test "handles invalid IPs in headers gracefully" do
      conn = %Plug.Conn{
        req_headers: [{"x-forwarded-for", "invalid-ip"}],
        remote_ip: {192, 168, 1, 1}
      }

      # Should skip invalid and use remote_ip
      assert RemoteIP.client_ip(conn) == {192, 168, 1, 1}
    end

    test "handles IPv6 in headers" do
      conn = %Plug.Conn{
        req_headers: [{"x-forwarded-for", "2001:db8::1"}],
        remote_ip: {192, 168, 1, 1}
      }

      assert RemoteIP.client_ip(conn) == {8193, 3512, 0, 0, 0, 0, 0, 1}
    end

    test "returns nil when no IP can be extracted" do
      conn = %Plug.Conn{
        req_headers: [{"x-forwarded-for", "invalid"}],
        remote_ip: nil
      }

      assert RemoteIP.client_ip(conn) == nil
    end

    test "priority order: x-forwarded-for > x-real-ip > remote_ip" do
      # All three present
      conn = %Plug.Conn{
        req_headers: [
          {"x-forwarded-for", "203.0.113.1"},
          {"x-real-ip", "198.51.100.1"}
        ],
        remote_ip: {192, 168, 1, 1}
      }

      assert RemoteIP.client_ip(conn) == {203, 0, 113, 1}

      # No x-forwarded-for
      conn = %Plug.Conn{
        req_headers: [{"x-real-ip", "198.51.100.1"}],
        remote_ip: {192, 168, 1, 1}
      }

      assert RemoteIP.client_ip(conn) == {198, 51, 100, 1}

      # Only remote_ip
      conn = %Plug.Conn{
        req_headers: [],
        remote_ip: {192, 168, 1, 1}
      }

      assert RemoteIP.client_ip(conn) == {192, 168, 1, 1}
    end
  end
end
