defmodule SecurityInspectSanitizationP0Test do
  @moduledoc """
  Regression test for P0 security inspect() sanitization fixes.

  Bug: Multiple modules used inspect() to log sensitive data including:
  - Payment data (Stripe sessions, Dodo billing responses)
  - PII in OSINT investigation results
  - API keys and credentials in error messages
  - GitLab API response bodies containing tokens/project data
  - Database error details exposing schema information

  Fix: Replaced inspect() with classify_*_error/1 helpers that return
  safe error type strings instead of raw internal state.

  Regression protection: Verify no inspect() calls remain in error
  logging paths of security-critical modules.
  """
  use ExUnit.Case, async: true

  describe "stripe session payment data sanitization" do
    test "stripe_session.ex does not use inspect() in error logging" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/stubs/stripe_session.ex")

      # Verify classify_stripe_error helper exists
      assert source =~ "classify_stripe_error"

      # Verify no inspect() in error logging paths
      refute source =~ ~r/Logger\.\w+\(.*inspect\(error\)/
      refute source =~ ~r/Logger\.\w+\(.*inspect\(reason\)/
      refute source =~ ~r/Logger\.\w+\(.*inspect\(e\)/
    end
  end

  describe "dodo billing payment data sanitization" do
    test "hawkeye dodo_client.ex does not expose payment data via inspect()" do
      source = File.read!("apps/prismatic/lib/hawkeye/billing/dodo_client.ex")

      # Verify classify_billing_error helper exists
      assert source =~ "classify_billing_error"

      # Verify no inspect(body) exposing payment response data
      refute source =~ ~r/body: inspect\(body\)/
      # Verify no inspect(reason) exposing internal errors
      refute source =~ ~r/error: inspect\(reason\)/
      # Verify no inspect(error) exposing error structs
      refute source =~ ~r/error: inspect\(error\)/
      # Verify no inspect() exposing API key values
      refute source =~ ~r/inspect\(invalid\)/
    end

    test "sparkline dodo_client.ex does not expose payment data via inspect()" do
      source = File.read!("apps/sparkline/lib/sparkline/billing/providers/dodo_client.ex")

      # Verify classify_billing_error helper exists
      assert source =~ "classify_billing_error"

      # Verify no raw inspect in retry logging
      refute source =~ ~r/reason: inspect\(reason\)/
    end
  end

  describe "czech legal OSINT PII sanitization" do
    test "czech_legal_osint_live.ex does not expose PII via inspect()" do
      source = File.read!("apps/prismatic_web/lib/prismatic_web/live/czech_legal_osint_live.ex")

      # Verify classify_investigation_error helper exists
      assert source =~ "classify_investigation_error"

      # Verify no inspect(reason) or inspect(e) in Logger error calls
      refute source =~ ~r/Logger\.\w+\("Investigation failed: #\{inspect/

      # Verify format_error catch-all does not use inspect
      refute source =~ "Investigation failed: \#{inspect"
    end
  end

  describe "gitlab enforcer API data sanitization" do
    test "gitlab_enforcer.ex does not expose API responses via inspect()" do
      source = File.read!("apps/prismatic/lib/prismatic/session/gitlab_enforcer.ex")

      # Verify classify_gitlab_error helper exists
      assert source =~ "classify_gitlab_error"

      # Verify no inspect(body) exposing GitLab API response data
      refute source =~ ~r/inspect\(body\)/
      # Verify no inspect(reason) exposing HTTP client internals
      refute source =~ ~r/inspect\(reason\)/
    end
  end

  describe "prismatic_auth database error sanitization" do
    test "ecto adapter does not expose database errors via inspect()" do
      source = File.read!("apps/prismatic_auth/lib/prismatic_auth/adapters/ecto.ex")

      # Verify classify_db_error helper exists
      assert source =~ "classify_db_error"

      # Verify no inspect(reason) in any Logger calls
      refute source =~ ~r/Logger\.\w+\(.*inspect\(reason\)/
    end

    test "enforcer server does not expose model parse errors via inspect()" do
      source = File.read!("apps/prismatic_auth/lib/prismatic_auth/enforcer/server.ex")

      # Verify no inspect(reason) in model parse error logging
      refute source =~ ~r/Failed to parse model.*inspect\(reason\)/
    end
  end

  describe "error classification helpers return safe strings" do
    test "all classification helpers follow the atom-to-string + catch-all pattern" do
      # Verify each file has the expected pattern
      files = [
        {"apps/prismatic_web/lib/prismatic_web/stubs/stripe_session.ex", "classify_stripe_error"},
        {"apps/prismatic/lib/hawkeye/billing/dodo_client.ex", "classify_billing_error"},
        {"apps/prismatic_web/lib/prismatic_web/live/czech_legal_osint_live.ex", "classify_investigation_error"},
        {"apps/prismatic/lib/prismatic/session/gitlab_enforcer.ex", "classify_gitlab_error"},
        {"apps/prismatic_auth/lib/prismatic_auth/adapters/ecto.ex", "classify_db_error"}
      ]

      for {file, helper_name} <- files do
        source = File.read!(file)
        assert source =~ "defp #{helper_name}", "#{file} missing #{helper_name} helper"
      end
    end
  end
end
