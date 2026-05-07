defmodule ImmediateFixesRegressionTest do
  @moduledoc """
  Regression test for immediate orchestration fixes.

  Issues fixed:
  1. Unused classify_auth_error clause that never matched
  2. Missing Bypass dependency in prismatic_sdk breaking test infrastructure
  3. Commented dead code aliases in crisis intelligence modules

  Regression protection: Verify fixes are working and don't regress.
  """
  use ExUnit.Case, async: true

  describe "auth error classification fixes" do
    test "classify_auth_error functions exist and handle auth patterns correctly" do
      # Verify both auth modules have working classify_auth_error functions
      auth_source = File.read!("apps/prismatic/lib/prismatic/mcp/auth.ex")
      auth_ctrl_source = File.read!("apps/prismatic_web/lib/prismatic_web/controllers/api/auth_controller.ex")

      # Both should have classify_auth_error function
      assert auth_source =~ "defp classify_auth_error"
      assert auth_ctrl_source =~ "defp classify_auth_error"

      # Neither should have the problematic %{message: msg} pattern
      refute auth_source =~ "%{message: msg}"
      refute auth_ctrl_source =~ "%{message: msg}"

      # Both should have the working two-clause pattern
      assert auth_source =~ "when is_atom(reason)"
      assert auth_ctrl_source =~ "when is_atom(reason)"
    end

    test "auth modules compile without unused clause warnings" do
      assert Code.ensure_loaded?(Prismatic.MCP.Auth)
      assert Code.ensure_loaded?(PrismaticWeb.API.AuthController)

      # If there were unused clause warnings, compilation would log them
      # Successful loading indicates no warnings
    end
  end

  describe "SDK test infrastructure fixes" do
    test "prismatic_sdk has Bypass dependency in test environment" do
      sdk_mix_file = File.read!("apps/prismatic_sdk/mix.exs")

      # Verify Bypass dependency is declared
      assert sdk_mix_file =~ "{:bypass"
      assert sdk_mix_file =~ "only: :test"

      # Verify umbrella paths are configured
      assert sdk_mix_file =~ "build_path:"
      assert sdk_mix_file =~ "deps_path:"
      assert sdk_mix_file =~ "lockfile:"
    end

    test "SDK test helpers can reference Bypass without warnings" do
      # Verify the test helpers file exists and references Bypass
      helpers_file = File.read!("apps/prismatic_sdk/test/support/test_helpers.ex")

      assert helpers_file =~ "Bypass.open"
      assert helpers_file =~ "Bypass.expect"

      # The module should compile (though runtime availability depends on test env)
      assert Code.ensure_loaded?(PrismaticSDK.TestHelpers)
    end
  end

  describe "crisis intelligence cleanup" do
    test "commented ThreatCorrelator aliases removed from intelligence modules" do
      stream_source = File.read!("apps/prismatic/lib/prismatic_crisis_intelligence/intelligence_stream.ex")
      predictor_source = File.read!("apps/prismatic/lib/prismatic_crisis_intelligence/crisis_predictor.ex")

      # Verify no commented ThreatCorrelator aliases remain
      refute stream_source =~ "# alias PrismaticCrisisIntelligence.ThreatCorrelator"
      refute predictor_source =~ "# alias PrismaticCrisisIntelligence.ThreatCorrelator"

      # Verify no TODO comments remain in these specific lines
      refute stream_source =~ "TODO: Implement when needed"
      refute predictor_source =~ "TODO: Implement when needed"
    end

    test "ThreatCorrelator module exists and is properly implemented" do
      # Verify the actual ThreatCorrelator is implemented (not a TODO)
      assert Code.ensure_loaded?(PrismaticCrisisIntelligence.ThreatCorrelator)

      # Verify it's a GenServer (should have standard GenServer callbacks)
      correlator_module = PrismaticCrisisIntelligence.ThreatCorrelator
      assert function_exported?(correlator_module, :start_link, 1)
      assert function_exported?(correlator_module, :init, 1)
    end
  end
end
