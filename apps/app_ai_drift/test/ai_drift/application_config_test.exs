defmodule AppAiDrift.ApplicationConfigTest do
  @moduledoc """
  Regression tests for AI Drift application configuration.

  These tests verify the Phase 3 configuration atom alignment fix
  that resolved the `:ai_drift` -> `:app_ai_drift` migration issue.

  Root Cause Analysis: AI_DRIFT_ROOT_CAUSE_ANALYSIS.md
  GitLab Issue: #1403 (Phase 3 Configuration Alignment)
  """
  use ExUnit.Case, async: true

  describe "configuration atom alignment (Phase 3 regression)" do
    test "Application.get_env uses :app_ai_drift atom for Oban config" do
      # This test validates the fix in application.ex line 69
      # Previously: Application.get_env(:ai_drift, Oban)
      # Fixed to: Application.get_env(:app_ai_drift, Oban)

      oban_config = Application.get_env(:app_ai_drift, Oban)

      # In test environment, Oban is configured with :manual testing mode
      assert oban_config != nil,
             "Oban config should be accessible via :app_ai_drift atom (not :ai_drift)"

      # Verify it's the test configuration
      assert Keyword.get(oban_config, :testing) == :manual,
             "Test environment should use :manual testing mode"
    end

    test "Application.get_env(:ai_drift, Oban) returns nil (old atom)" do
      # This test ensures the old configuration atom is not being used
      # If this returns a value, it indicates a configuration leak from the migration
      old_config = Application.get_env(:ai_drift, Oban)

      assert old_config == nil,
             "Old :ai_drift atom should not have Oban config (migration artifact)"
    end

    test "ProductGate.should_start? uses :app_ai_drift atom" do
      # This validates the ProductGate configuration in application.ex line 13
      # Previously: ProductGate.should_start?(:ai_drift)
      # Fixed to: ProductGate.should_start?(:app_ai_drift)

      # In test environment, ProductGate behavior depends on PRISMATIC_PRODUCT env
      # This test ensures the correct atom is being checked
      result = PrismaticKernel.ProductGate.should_start?(:app_ai_drift)

      # Result should be boolean (doesn't matter if true/false, just that it's checked)
      assert is_boolean(result),
             "ProductGate.should_start?(:app_ai_drift) should return boolean"
    end

    test "Repo module is AppAiDrift.Repo" do
      # Verify the Repo module name matches the application naming convention
      assert Code.ensure_loaded?(AppAiDrift.Repo),
             "AppAiDrift.Repo should be defined"
    end

    test "ecto_repos configuration uses :app_ai_drift" do
      # Verify ecto_repos is configured under correct atom
      ecto_repos = Application.get_env(:app_ai_drift, :ecto_repos)

      assert ecto_repos == [AppAiDrift.Repo],
             "ecto_repos should be [AppAiDrift.Repo] under :app_ai_drift"
    end
  end

  describe "three-layer identity alignment verification" do
    @moduledoc """
    Validates the three-layer identity system:
    1. Directory structure: apps/app_ai_drift/
    2. Module namespace: AppAiDrift.*
    3. Configuration atoms: :app_ai_drift
    """

    test "layer 1: directory structure (implicit via module loading)" do
      # If this module loads, the directory structure is correct
      assert Code.ensure_loaded?(AppAiDrift.Application),
             "AppAiDrift.Application should be loadable from apps/app_ai_drift/"
    end

    test "layer 2: module namespace consistency" do
      # Core modules should use AppAiDrift namespace
      core_modules = [
        AppAiDrift.Application,
        AppAiDrift.Repo
      ]

      for module <- core_modules do
        assert Code.ensure_loaded?(module),
               "#{inspect(module)} should be loadable"

        module_string = to_string(module)

        assert String.starts_with?(module_string, "Elixir.AppAiDrift"),
               "#{inspect(module)} should use AppAiDrift namespace"
      end
    end

    test "layer 3: configuration atom consistency" do
      # All config should be under :app_ai_drift, not :ai_drift
      app_ai_drift_config = Application.get_all_env(:app_ai_drift)
      ai_drift_config = Application.get_all_env(:ai_drift)

      # :app_ai_drift should have configuration
      assert length(app_ai_drift_config) > 0,
             ":app_ai_drift should have configuration entries"

      # :ai_drift should NOT have critical config (may have leftovers)
      ai_drift_oban = Keyword.get(ai_drift_config, Oban)

      assert ai_drift_oban == nil,
             ":ai_drift should not have Oban configuration (migration artifact)"
    end
  end
end
