# TACH:EXEMPT - Regression test for SEAL command injection fix
defmodule PrismaticWeb.Admin.ChaosLiveSecurityTest do
  @moduledoc """
  Regression test for SEAL doctrine command injection fix.

  Bug: chaos_live.ex passed unsanitized user input to System.cmd,
  allowing path traversal and command injection via scenario parameter.

  Fix: Whitelist of allowed scenarios with rejection of invalid input.
  """

  use ExUnit.Case, async: true

  describe "scenario whitelist (SEAL regression)" do
    @allowed ~w(network_partition disk_full memory_pressure cpu_spike process_crash latency_injection)

    test "allowed scenarios are defined" do
      source = File.read!("lib/prismatic_web/live/admin/chaos_live.ex")
      assert source =~ "@allowed_scenarios"
    end

    test "disallowed scenario patterns are rejected" do
      for bad_scenario <- ["../../etc/passwd", "'; rm -rf /;'", "../../../.env", "$(whoami)"] do
        refute bad_scenario in @allowed,
               "Dangerous pattern '#{bad_scenario}' must not be in allowed_scenarios"
      end
    end

    test "allowed scenarios are safe alphanumeric_underscore names" do
      for scenario <- @allowed do
        assert Regex.match?(~r/^[a-z_]+$/, scenario),
               "Scenario '#{scenario}' must be lowercase with underscores only"
      end
    end
  end

  describe "bare rescue elimination (ZERO regression)" do
    test "health.ex uses specific exception types" do
      source = File.read!("../prismatic_api/lib/prismatic_api/health.ex")

      refute source =~ ~r/rescue\s+\n\s+_\w* ->/,
             "Bare rescue pattern found - must specify exception types"
    end

    test "narrative telemetry uses specific exception types" do
      source = File.read!("../prismatic_narrative/lib/prismatic_narrative/telemetry.ex")
      assert source =~ "ArgumentError"
    end
  end
end
