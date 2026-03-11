defmodule SecurityHardeningP0Test do
  @moduledoc """
  Regression tests for P0 security hardening fixes.

  Covers:
  - NmndMonitor `trend` field in get_status/0 and default_status/0
  - NmndDashboardLive nil-guard for compliance_score component
  - MIX_ENV runtime detection replaced with compile-time Mix.env()
  - x-forwarded-for trust removed from rate_limiter
  - InputValidator malicious pattern false positives reduced
  """

  use ExUnit.Case, async: true

  # ============================================================================
  # NmndMonitor trend field
  # ============================================================================

  describe "NmndMonitor trend field" do
    test "get_status/0 response includes trend field" do
      source = File.read!("apps/prismatic/lib/prismatic/telemetry/nmnd_monitor.ex")
      # The handle_call(:get_status) map must include trend
      assert source =~ ~r/status.*=.*%\{[^}]*trend:/s
    end

    test "default_status/0 includes trend field" do
      source = File.read!("apps/prismatic/lib/prismatic/telemetry/nmnd_monitor.ex")
      # Find the default_status function block
      [_, default_status_body] = String.split(source, "defp default_status do", parts: 2)
      # Take enough lines to capture the full map (use "\n  end" to avoid inner end)
      [default_status_body, _] = String.split(default_status_body, "\n  end", parts: 2)
      assert default_status_body =~ "trend:"
    end
  end

  # ============================================================================
  # NmndDashboardLive nil-guard
  # ============================================================================

  describe "NmndDashboardLive nil-guard" do
    test "compliance_score has nil-guard variant" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/live/nmnd_dashboard_live.ex")
      assert source =~ "defp compliance_score(%{nmnd_status: nil}"
    end
  end

  # ============================================================================
  # MIX_ENV compile-time fix
  # ============================================================================

  describe "MIX_ENV compile-time environment detection" do
    test "api_auth.ex uses Mix.env() not System.get_env(MIX_ENV)" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/api_auth.ex")
      refute source =~ "System.get_env(\"MIX_ENV\")"
      assert source =~ "@env Mix.env()"
    end

    test "rbac.ex uses Mix.env() not System.get_env(MIX_ENV)" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/rbac.ex")
      refute source =~ "System.get_env(\"MIX_ENV\")"
      assert source =~ "@env Mix.env()"
    end

    test "mcp_auth.ex uses Mix.env() not System.get_env(MIX_ENV)" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/mcp_auth.ex")
      refute source =~ ~r/env\s*=\s*System\.get_env\("MIX_ENV"\)/
      assert source =~ "@env Mix.env()"
    end

    test "orchestration_auth.ex uses Mix.env() not System.get_env(MIX_ENV)" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/orchestration_auth.ex")
      refute source =~ "System.get_env(\"MIX_ENV\")"
      assert source =~ "@env Mix.env()"
    end

    test "cer_api_auth.ex uses Mix.env() not System.get_env(MIX_ENV)" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/cer_api_auth.ex")
      refute source =~ "System.get_env(\"MIX_ENV\")"
      assert source =~ "@env Mix.env()"
    end

    test "mcp_auth.ex emergency bypass restricted to dev/test" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/mcp_auth.ex")
      # MCP_AUTH_BYPASS must be gated by @env in [:dev, :test]
      assert source =~ ~r/@env in \[:dev, :test\].*MCP_AUTH_BYPASS/s
    end
  end

  # ============================================================================
  # x-forwarded-for trust
  # ============================================================================

  describe "rate_limiter x-forwarded-for fix" do
    test "does not use x-forwarded-for header for IP detection" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/rate_limiter.ex")
      # Should not have x-forwarded-for in get_req_header calls
      refute source =~ ~r/get_req_header\(conn,\s*"x-forwarded-for"\)/
    end

    test "uses conn.remote_ip as default" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/rate_limiter.ex")
      assert source =~ "conn.remote_ip"
    end
  end

  # ============================================================================
  # InputValidator false positive reduction
  # ============================================================================

  describe "InputValidator malicious pattern narrowing" do
    test "SQL patterns require keyword + operator combination" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/input_validator.ex")
      # Should NOT have bare SQL keyword pattern
      refute source =~ ~r/SELECT\|INSERT\|UPDATE\|DELETE\|DROP\|CREATE\|ALTER\|EXEC\|UNION\|SCRIPT/
      # Should have contextual SQL injection patterns
      assert source =~ "UNION\\s+(ALL\\s+)?SELECT"
    end

    test "does not block parentheses and equals signs" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/input_validator.ex")
      # Should NOT have broad character class blocking parens, equals, etc.
      refute source =~ ~r/\[;\&\|`\$\(\)\]/
      refute source =~ ~r/\[\(\)=\*\&\|\!\]/
    end

    test "does not expose raw errors via inspect()" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/plugs/input_validator.ex")
      refute source =~ "inspect(error)"
    end
  end
end
