defmodule PrismaticWeb.Plugs.SecurityHeadersRegressionTest do
  @moduledoc """
  Regression test for SecurityHeaders plug to prevent CSP violations.

  This test ensures that Content Security Policy headers are valid and
  don't contain protocol-relative URLs which are invalid in CSP.

  Created to prevent regression of the invalid '//domain' CSP directive issue.
  """

  use ExUnit.Case, async: true
  use Plug.Test

  alias PrismaticWeb.Plugs.SecurityHeaders

  describe "Content Security Policy regression tests" do
    test "CSP header contains valid HTTPS URLs not protocol-relative URLs" do
      conn =
        :get
        |> conn("/")
        |> SecurityHeaders.call([])

      csp_header = conn |> get_resp_header("content-security-policy") |> List.first()

      # Ensure CSP header exists
      assert csp_header, "CSP header should be present"

      # REGRESSION TEST: Ensure no protocol-relative URLs (//domain)
      test_fly_domain = System.get_env("FLY_APP_NAME", "test-app") <> ".fly.dev"
      test_reality_domain = System.get_env("REALITY_DOMAIN", "test-reality.com")

      refute String.contains?(csp_header, "//#{test_fly_domain}"),
             "CSP should not contain protocol-relative URL //#{test_fly_domain}"

      refute String.contains?(csp_header, "//#{test_reality_domain}"),
             "CSP should not contain protocol-relative URL //#{test_reality_domain}"

      # Ensure proper HTTPS URLs are used instead (default or configured host)
      default_host = System.get_env("PHX_HOST", "prismatic-reality.com")

      assert String.contains?(csp_header, "https://#{default_host}"),
             "CSP should contain valid HTTPS URL for host: #{default_host}"

      # Verify all CSP directives are valid
      directives = csp_header |> String.split(";") |> Enum.map(&String.trim/1)

      for directive <- directives do
        # Each directive should not start with // (invalid)
        refute String.starts_with?(directive, "//"),
               "CSP directive should not start with //: #{directive}"

        # Sources containing // should be valid URLs (https://)
        if String.contains?(directive, "//") do
          assert String.contains?(directive, "https://") or String.contains?(directive, "data:"),
                 "URLs in CSP must use explicit protocol: #{directive}"
        end
      end
    end

    test "CSP header respects PHX_HOST environment variable with HTTPS" do
      # Save original value to restore later
      original_host = System.get_env("PHX_HOST")

      # Test with different PHX_HOST values
      test_hosts = [
        "example.com",
        "staging.prismatic.com",
        System.get_env("FLY_APP_NAME", "test-app") <> ".fly.dev"
      ]

      try do
        for host <- test_hosts do
          # Set the environment variable for this test iteration
          System.put_env("PHX_HOST", host)

          # Clear any application env cache that might exist
          Application.delete_env(:prismatic_web, :csp_host_cache)

          # Create connection and call SecurityHeaders plug
          conn =
            :get
            |> conn("/")
            |> SecurityHeaders.call([])

          csp_header = conn |> get_resp_header("content-security-policy") |> List.first()

          # Should contain HTTPS version of the host
          assert String.contains?(csp_header, "https://#{host}"),
                 "CSP should contain https://#{host} for test host #{host}, but got: #{csp_header}"

          # Should NOT contain protocol-relative version
          refute String.contains?(csp_header, " //#{host}") and
                   refute(
                     String.contains?(csp_header, ";https://#{host}//") and
                       refute(
                         String.match?(csp_header, ~r/^\/\/#{Regex.escape(host)}/),
                         "CSP should not contain protocol-relative //#{host} for test host #{host}, but got: #{csp_header}"
                       )
                   )
        end
      after
        # Always restore original value
        if original_host do
          System.put_env("PHX_HOST", original_host)
        else
          System.delete_env("PHX_HOST")
        end

        # Clear cache
        Application.delete_env(:prismatic_web, :csp_host_cache)
      end
    end

    test "all security headers are present" do
      # Set force_ssl via application config (plug reads config, not opts)
      original_config = Application.get_env(:prismatic_web, :security, [])
      Application.put_env(:prismatic_web, :security, force_ssl: true)

      try do
        conn =
          :get
          |> conn("/")
          |> SecurityHeaders.call([])

        # Check all expected security headers are present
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
          header_value = conn |> get_resp_header(header) |> List.first()
          assert header_value, "Security header #{header} should be present"
          refute header_value == "", "Security header #{header} should not be empty"
        end
      after
        Application.put_env(:prismatic_web, :security, original_config)
      end
    end

    test "CSP header contains required directives" do
      conn =
        :get
        |> conn("/")
        |> SecurityHeaders.call([])

      csp_header = conn |> get_resp_header("content-security-policy") |> List.first()

      required_directives = [
        "default-src",
        "script-src",
        "style-src",
        "img-src",
        "font-src",
        "connect-src",
        "worker-src",
        "object-src",
        "media-src",
        "manifest-src",
        "frame-ancestors",
        "form-action",
        "base-uri"
      ]

      for directive <- required_directives do
        assert String.contains?(csp_header, directive),
               "CSP should contain #{directive} directive"
      end
    end

    test "CSP whitelists all external CDN domains used by the application" do
      conn =
        :get
        |> conn("/")
        |> SecurityHeaders.call([])

      csp_header = conn |> get_resp_header("content-security-policy") |> List.first()

      # These CDNs are used by Swagger UI, GraphiQL, Flowbite, and D3.js
      required_cdn_domains = [
        "cdn.jsdelivr.net",
        "unpkg.com",
        "cdnjs.cloudflare.com",
        "d3js.org",
        "fonts.googleapis.com",
        "fonts.gstatic.com"
      ]

      for domain <- required_cdn_domains do
        assert String.contains?(csp_header, domain),
               "CSP should whitelist #{domain} - used by external libraries"
      end
    end

    test "CSP blocks object embeds for security" do
      conn =
        :get
        |> conn("/")
        |> SecurityHeaders.call([])

      csp_header = conn |> get_resp_header("content-security-policy") |> List.first()

      assert String.contains?(csp_header, "object-src 'none'"),
             "CSP should block object/embed/applet elements"
    end

    test "CSP allows blob: URIs for worker-src" do
      conn =
        :get
        |> conn("/")
        |> SecurityHeaders.call([])

      csp_header = conn |> get_resp_header("content-security-policy") |> List.first()

      assert String.contains?(csp_header, "worker-src 'self' blob:"),
             "CSP should allow blob: URIs for web workers"
    end
  end
end
