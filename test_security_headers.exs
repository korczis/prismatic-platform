#!/usr/bin/env elixir

# Test SecurityHeaders plug directly
Mix.install([{:plug, "~> 1.15"}])

defmodule SecurityHeadersTest do
  @moduledoc """
  Minimal test for SecurityHeaders plug functionality
  """

  # Copy the SecurityHeaders plug code
  defmodule SecurityHeaders do
    @behaviour Plug

    import Plug.Conn

    def init(opts), do: opts

    def call(conn, opts) do
      config = Keyword.merge([csp_enabled: true, force_ssl: false], opts)

      conn
      |> maybe_add_csp(config)
      |> maybe_add_hsts(config)
      |> put_resp_header("x-frame-options", "SAMEORIGIN")
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_header("x-xss-protection", "1; mode=block")
      |> put_resp_header("referrer-policy", "strict-origin-when-cross-origin")
      |> put_resp_header("permissions-policy", permissions_policy())
    end

    defp maybe_add_csp(conn, config) do
      if Keyword.get(config, :csp_enabled, true) do
        put_resp_header(conn, "content-security-policy", csp_header())
      else
        conn
      end
    end

    defp maybe_add_hsts(conn, config) do
      env = System.get_env("MIX_ENV") || "dev"
      force_ssl = Keyword.get(config, :force_ssl, env != "dev")

      if force_ssl do
        max_age = Keyword.get(config, :hsts_max_age, 31_536_000)
        put_resp_header(conn, "strict-transport-security", "max-age=#{max_age}; includeSubDomains")
      else
        conn
      end
    end

    defp csp_header do
      # Use HTTPS URLs - CSP doesn't support protocol-relative URLs
      host = System.get_env("PHX_HOST", "prismatic-reality.com")

      """
      default-src 'self';
      script-src 'self' 'unsafe-inline' 'unsafe-eval' https://#{host} https://cdn.jsdelivr.net https://d3js.org;
      style-src 'self' 'unsafe-inline' https://#{host} https://cdn.jsdelivr.net;
      img-src 'self' data: https: https://#{host};
      font-src 'self' data: https://#{host} https://cdn.jsdelivr.net;
      connect-src 'self' ws: wss:;
      frame-ancestors 'self';
      form-action 'self';
      base-uri 'self'
      """
      |> String.replace("\n", " ")
      |> String.trim()
    end

    defp permissions_policy do
      Enum.join([
        "geolocation=()",
        "microphone=()",
        "camera=()",
        "payment=()",
        "usb=()",
        "magnetometer=()",
        "gyroscope=()",
        "accelerometer=()"
      ], ", ")
    end
  end

  def run_tests do
    IO.puts("\n=== Testing SecurityHeaders plug ===\n")

    # Test 1: Basic CSP header contains HTTPS URLs
    IO.puts("Test 1: Basic CSP header validation")
    conn = %Plug.Conn{} |> SecurityHeaders.call([])
    csp_header = get_header(conn, "content-security-policy")

    # Check that CSP contains HTTPS URLs, not protocol-relative
    if String.contains?(csp_header, "https://") do
      IO.puts("✅ CSP contains HTTPS URLs")
    else
      IO.puts("❌ CSP missing HTTPS URLs")
    end

    if not String.contains?(csp_header, "//prismatic-") do
      IO.puts("✅ CSP does not contain protocol-relative URLs")
    else
      IO.puts("❌ CSP contains protocol-relative URLs: #{csp_header}")
    end

    # Test 2: PHX_HOST environment variable handling
    IO.puts("\nTest 2: PHX_HOST environment variable")
    original_host = System.get_env("PHX_HOST")

    try do
      System.put_env("PHX_HOST", "test.example.com")
      conn = %Plug.Conn{} |> SecurityHeaders.call([])
      csp_header = get_header(conn, "content-security-policy")

      if String.contains?(csp_header, "https://test.example.com") do
        IO.puts("✅ CSP respects PHX_HOST with HTTPS")
      else
        IO.puts("❌ CSP does not use PHX_HOST correctly: #{csp_header}")
      end

      IO.puts("CSP Header: #{inspect(csp_header)}")

      # Check for any protocol-relative patterns
      contains_protocol_relative = String.contains?(csp_header, "//test.example.com")
      IO.puts("Contains '//test.example.com': #{contains_protocol_relative}")

      # Let's also check if it contains 'test.example.com' at all
      contains_domain = String.contains?(csp_header, "test.example.com")
      IO.puts("Contains 'test.example.com': #{contains_domain}")

      # Let's look for the specific issue - https:// vs //
      contains_https = String.contains?(csp_header, "https://test.example.com")
      IO.puts("Contains 'https://test.example.com': #{contains_https}")

      # Debug: search for any occurrence of "//" followed by domain
      matches = Regex.scan(~r"//[a-zA-Z0-9.-]+", csp_header)
      IO.puts("Protocol-relative matches: #{inspect(matches)}")

      if contains_protocol_relative do
        IO.puts("❌ CSP uses protocol-relative URLs with PHX_HOST")
      else
        IO.puts("✅ CSP does not use protocol-relative URLs with PHX_HOST")
      end
    after
      if original_host do
        System.put_env("PHX_HOST", original_host)
      else
        System.delete_env("PHX_HOST")
      end
    end

    # Test 3: HSTS header with force_ssl
    IO.puts("\nTest 3: HSTS header with force_ssl")
    conn = %Plug.Conn{} |> SecurityHeaders.call(force_ssl: true)
    hsts_header = get_header(conn, "strict-transport-security")

    if hsts_header != nil and hsts_header != "" do
      IO.puts("✅ HSTS header present when force_ssl: true")
    else
      IO.puts("❌ HSTS header missing when force_ssl: true")
    end

    # Test 4: All security headers present
    IO.puts("\nTest 4: All security headers present")
    conn = %Plug.Conn{} |> SecurityHeaders.call(force_ssl: true)

    expected_headers = [
      "content-security-policy",
      "strict-transport-security",
      "x-frame-options",
      "x-content-type-options",
      "x-xss-protection",
      "referrer-policy",
      "permissions-policy"
    ]

    for header <- expected_headers do
      value = get_header(conn, header)
      if value != nil and value != "" do
        IO.puts("✅ #{header}: present")
      else
        IO.puts("❌ #{header}: missing")
      end
    end

    IO.puts("\n=== Test completed ===\n")
  end

  defp get_header(conn, header_name) do
    case List.keyfind(conn.resp_headers, header_name, 0) do
      {^header_name, value} -> value
      nil -> nil
    end
  end
end

SecurityHeadersTest.run_tests()