defmodule PrismaticWeb.Security.CSPHeaderRegressionTest do
  @moduledoc """
  Regression test for the Content Security Policy HTTP header.

  Catches the recurring "Chrome Issues panel reports `CSP blocks eval`"
  false-positive class. The issue is that Chrome retains DevTools issues
  across reloads AND aggregates them from extensions (MetaMask, SES) — even
  when our actual CSP is permissive enough.

  This test asserts the SERVER-SIDE truth: every page must respond with a
  CSP header that includes the directives we need:

  - `'unsafe-eval'` — Alpine.js compiles `x-data`/`x-show`/`x-text`
    expressions via the Function constructor which CSP treats as eval.
    Without it, every Alpine directive on the page silently fails.

  - `'unsafe-inline'` for both script-src and style-src — Phoenix LV
    serializes per-request inline scripts (CSRF token, nonce hooks)
    and Tailwind injects per-component inline styles for animations.

  - `ws:` / `wss:` in connect-src for the LV WebSocket channel.

  When this test fails, it means a CSP refactor accidentally tightened the
  policy beyond what runtime code needs. The runtime warning surfaces in
  the browser as "CSP blocks eval" — but the FIX is server-side, not
  client-side. Re-add the missing directive to:

      apps/prismatic_web/lib/prismatic_web/security/content_security_policy.ex
      apps/prismatic_web/lib/prismatic_web/plugs/security_headers.ex (fallback)
  """

  use PrismaticWeb.ConnCase, async: false

  @moduletag :csp_regression

  describe "CSP header on landing page" do
    setup do
      # Force the persistent_term cache to repopulate so we test live state.
      :persistent_term.erase({PrismaticWeb.Plugs.SecurityHeaders, :csp})
      :ok
    end

    test "GET / responds with content-security-policy header", %{conn: conn} do
      conn = get(conn, "/")

      [csp] = get_resp_header(conn, "content-security-policy")
      assert is_binary(csp), "missing content-security-policy header"
      assert String.length(csp) > 100, "CSP suspiciously short: #{csp}"
    end

    test "CSP script-src includes 'unsafe-eval' (Alpine.js requirement)", %{conn: conn} do
      conn = get(conn, "/")
      [csp] = get_resp_header(conn, "content-security-policy")

      assert csp =~ "script-src",
             "CSP missing script-src directive entirely"

      script_src = extract_directive(csp, "script-src")

      assert script_src =~ "'unsafe-eval'",
             """
             CSP script-src does NOT include 'unsafe-eval'.

             Alpine.js compiles its x-* directive expressions through the
             Function constructor — without 'unsafe-eval' every Alpine
             directive on the page fails silently and Chrome DevTools
             Issues panel reports "CSP blocks eval".

             Current script-src: #{script_src}

             Fix in apps/prismatic_web/lib/prismatic_web/security/content_security_policy.ex
             AND apps/prismatic_web/lib/prismatic_web/plugs/security_headers.ex (fallback).
             """
    end

    test "CSP script-src includes 'unsafe-inline' (Phoenix LV inline scripts)", %{conn: conn} do
      conn = get(conn, "/")
      [csp] = get_resp_header(conn, "content-security-policy")
      script_src = extract_directive(csp, "script-src")

      assert script_src =~ "'unsafe-inline'",
             "CSP script-src missing 'unsafe-inline' (current: #{script_src})"
    end

    test "CSP style-src includes 'unsafe-inline' (Tailwind/Flowbite styles)", %{conn: conn} do
      conn = get(conn, "/")
      [csp] = get_resp_header(conn, "content-security-policy")
      style_src = extract_directive(csp, "style-src")

      assert style_src =~ "'unsafe-inline'",
             "CSP style-src missing 'unsafe-inline' (current: #{style_src})"
    end

    test "CSP connect-src allows WebSocket for Phoenix LiveView", %{conn: conn} do
      conn = get(conn, "/")
      [csp] = get_resp_header(conn, "content-security-policy")
      connect_src = extract_directive(csp, "connect-src")

      assert connect_src =~ "ws:" or connect_src =~ "wss:",
             """
             CSP connect-src does not allow WebSocket connections.
             Phoenix LiveView REQUIRES ws:// or wss:// in connect-src.
             Without it, every LV channel join fails and the page falls
             back to dead render only (no real-time updates).

             Current connect-src: #{connect_src}
             """
    end
  end

  # Extracts a single CSP directive value (everything up to ';') by name.
  defp extract_directive(csp, name) do
    csp
    |> String.split(";")
    |> Enum.map(&String.trim/1)
    |> Enum.find_value(fn segment ->
      case String.split(segment, " ", parts: 2) do
        [^name, value] -> value
        _ -> nil
      end
    end) || ""
  end
end
