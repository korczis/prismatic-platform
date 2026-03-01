defmodule PrismaticWeb.Plugs.SecurityHeadersTest do
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Plugs.SecurityHeaders

  describe "SecurityHeaders plug" do
    test "adds Content-Security-Policy header", %{conn: conn} do
      conn = SecurityHeaders.call(conn, [])

      assert [csp] = get_resp_header(conn, "content-security-policy")
      assert csp =~ "default-src 'self'"
      assert csp =~ "script-src 'self' 'unsafe-inline' 'unsafe-eval'"
      assert csp =~ "style-src 'self' 'unsafe-inline'"
      assert csp =~ "img-src 'self' data: https:"
      assert csp =~ "connect-src 'self' ws: wss:"
      assert csp =~ "worker-src 'self' blob:"
      assert csp =~ "object-src 'none'"
      assert csp =~ "media-src 'self'"
      assert csp =~ "manifest-src 'self'"
      assert csp =~ "frame-ancestors 'self'"
      assert csp =~ "form-action 'self'"
    end

    test "adds X-Frame-Options header", %{conn: conn} do
      conn = SecurityHeaders.call(conn, [])

      assert ["SAMEORIGIN"] = get_resp_header(conn, "x-frame-options")
    end

    test "adds X-Content-Type-Options header", %{conn: conn} do
      conn = SecurityHeaders.call(conn, [])

      assert ["nosniff"] = get_resp_header(conn, "x-content-type-options")
    end

    test "adds X-XSS-Protection header", %{conn: conn} do
      conn = SecurityHeaders.call(conn, [])

      assert ["1; mode=block"] = get_resp_header(conn, "x-xss-protection")
    end

    test "adds Referrer-Policy header", %{conn: conn} do
      conn = SecurityHeaders.call(conn, [])

      assert ["strict-origin-when-cross-origin"] = get_resp_header(conn, "referrer-policy")
    end

    test "adds Permissions-Policy header", %{conn: conn} do
      conn = SecurityHeaders.call(conn, [])

      assert [permissions] = get_resp_header(conn, "permissions-policy")
      assert permissions =~ "geolocation=()"
      assert permissions =~ "microphone=()"
      assert permissions =~ "camera=()"
      assert permissions =~ "payment=()"
    end

    test "adds HSTS header when force_ssl is enabled", %{conn: conn} do
      # Set config for test
      original_config = Application.get_env(:prismatic_web, :security, [])
      Application.put_env(:prismatic_web, :security, force_ssl: true, hsts_max_age: 31_536_000)

      conn = SecurityHeaders.call(conn, [])

      assert ["max-age=31536000; includeSubDomains"] = get_resp_header(conn, "strict-transport-security")

      # Restore config
      Application.put_env(:prismatic_web, :security, original_config)
    end

    test "skips HSTS header when force_ssl is disabled", %{conn: conn} do
      # Set config for test
      original_config = Application.get_env(:prismatic_web, :security, [])
      Application.put_env(:prismatic_web, :security, force_ssl: false)

      conn = SecurityHeaders.call(conn, [])

      assert [] = get_resp_header(conn, "strict-transport-security")

      # Restore config
      Application.put_env(:prismatic_web, :security, original_config)
    end

    test "skips CSP header when csp_enabled is false", %{conn: conn} do
      # Set config for test
      original_config = Application.get_env(:prismatic_web, :security, [])
      Application.put_env(:prismatic_web, :security, csp_enabled: false)

      conn = SecurityHeaders.call(conn, [])

      assert [] = get_resp_header(conn, "content-security-policy")

      # Restore config
      Application.put_env(:prismatic_web, :security, original_config)
    end

    test "all security headers are present with default configuration", %{conn: conn} do
      conn = SecurityHeaders.call(conn, [])

      # Verify all security headers are present
      refute Enum.empty?(get_resp_header(conn, "x-frame-options"))
      refute Enum.empty?(get_resp_header(conn, "x-content-type-options"))
      refute Enum.empty?(get_resp_header(conn, "x-xss-protection"))
      refute Enum.empty?(get_resp_header(conn, "referrer-policy"))
      refute Enum.empty?(get_resp_header(conn, "permissions-policy"))
      refute Enum.empty?(get_resp_header(conn, "content-security-policy"))
    end
  end
end
