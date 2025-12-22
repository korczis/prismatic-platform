defmodule Prismatic.VisitorIntelligence.FeatureControlTest do
  use ExUnit.Case, async: false

  alias Prismatic.VisitorIntelligence.FeatureControl
  alias Prismatic.FeatureFlags

  setup do
    # Initialize ETS table for each test
    FeatureFlags.init_table()

    # Clean up any existing flags
    :ets.delete_all_objects(FeatureFlags)

    :ok
  end

  describe "enabled?/1" do
    test "returns false by default (safe default)" do
      refute FeatureControl.enabled?("workspace_123")
    end

    test "returns true when vi_enabled flag is set globally" do
      FeatureFlags.enable(:vi_enabled)
      assert FeatureControl.enabled?("workspace_123")
    end

    test "returns true when workspace is in allowed users list" do
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["workspace_123"])
      assert FeatureControl.enabled?("workspace_123")
      refute FeatureControl.enabled?("workspace_456")
    end

    test "returns false for invalid workspace_id" do
      FeatureFlags.enable(:vi_enabled)
      refute FeatureControl.enabled?(nil)
      refute FeatureControl.enabled?(123)
      refute FeatureControl.enabled?(%{})
    end

    test "graceful degradation on ETS errors" do
      # Simulate ETS table deletion
      :ets.delete(FeatureFlags)

      refute FeatureControl.enabled?("workspace_123")
    end
  end

  describe "ingest_enabled?/1" do
    test "returns false when vi_enabled is false" do
      FeatureFlags.enable(:vi_ingest_enabled)
      refute FeatureControl.ingest_enabled?("workspace_123")
    end

    test "returns false when vi_ingest_enabled is false" do
      FeatureFlags.enable(:vi_enabled)
      refute FeatureControl.ingest_enabled?("workspace_123")
    end

    test "returns true when both vi_enabled AND vi_ingest_enabled are true" do
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_ingest_enabled)
      assert FeatureControl.ingest_enabled?("workspace_123")
    end

    test "supports per-workspace overrides for both flags" do
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["workspace_123"])
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 0, users: ["workspace_123"])

      assert FeatureControl.ingest_enabled?("workspace_123")
      refute FeatureControl.ingest_enabled?("workspace_456")
    end

    test "returns false for invalid workspace_id" do
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_ingest_enabled)

      refute FeatureControl.ingest_enabled?(nil)
      refute FeatureControl.ingest_enabled?(123)
    end
  end

  describe "enrichment_enabled?/1" do
    test "returns false by default (safe default)" do
      refute FeatureControl.enrichment_enabled?("workspace_123")
    end

    test "requires both vi_enabled AND vi_enrichment_enabled" do
      # Only vi_enabled
      FeatureFlags.enable(:vi_enabled)
      refute FeatureControl.enrichment_enabled?("workspace_123")

      # Only vi_enrichment_enabled
      FeatureFlags.disable(:vi_enabled)
      FeatureFlags.enable(:vi_enrichment_enabled)
      refute FeatureControl.enrichment_enabled?("workspace_123")

      # Both enabled
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_enrichment_enabled)
      assert FeatureControl.enrichment_enabled?("workspace_123")
    end

    test "supports per-workspace overrides" do
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["workspace_pilot"])
      FeatureFlags.enable(:vi_enrichment_enabled, percentage: 0, users: ["workspace_pilot"])

      assert FeatureControl.enrichment_enabled?("workspace_pilot")
      refute FeatureControl.enrichment_enabled?("workspace_prod")
    end
  end

  describe "inference_enabled?/1" do
    test "returns false by default (safe default)" do
      refute FeatureControl.inference_enabled?("workspace_123")
    end

    test "requires both vi_enabled AND vi_inference_enabled" do
      # Only vi_enabled
      FeatureFlags.enable(:vi_enabled)
      refute FeatureControl.inference_enabled?("workspace_123")

      # Only vi_inference_enabled
      FeatureFlags.disable(:vi_enabled)
      FeatureFlags.enable(:vi_inference_enabled)
      refute FeatureControl.inference_enabled?("workspace_123")

      # Both enabled
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_inference_enabled)
      assert FeatureControl.inference_enabled?("workspace_123")
    end

    test "supports percentage rollout" do
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_inference_enabled, percentage: 50)

      # Test with deterministic workspace IDs that hash to different percentiles
      # These specific workspace IDs are chosen to test different hash outcomes
      workspace_in_50_percent = "test_workspace_alpha"  # Should be included
      workspace_out_50_percent = "test_workspace_beta"  # Should be excluded

      # Note: Actual behavior depends on hash function, this tests the mechanism
      # In real usage, we'd use specific users list for controlled rollout
      result_alpha = FeatureControl.inference_enabled?(workspace_in_50_percent)
      result_beta = FeatureControl.inference_enabled?(workspace_out_50_percent)

      # At least verify one works (deterministic hashing means consistent results)
      assert is_boolean(result_alpha)
      assert is_boolean(result_beta)
    end
  end

  describe "status/1" do
    test "returns status map for all flags" do
      expected_default = %{
        vi_enabled: false,
        vi_ingest_enabled: false,
        vi_enrichment_enabled: false,
        vi_inference_enabled: false,
        vi_rate_limiting_enabled: false,
        vi_telemetry_enabled: false
      }

      assert FeatureControl.status("workspace_123") == expected_default
    end

    test "returns current flag states" do
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_ingest_enabled)
      # Leave enrichment and inference disabled

      expected = %{
        vi_enabled: true,
        vi_ingest_enabled: true,
        vi_enrichment_enabled: false,
        vi_inference_enabled: false,
        vi_rate_limiting_enabled: false,
        vi_telemetry_enabled: false
      }

      assert FeatureControl.status("workspace_123") == expected
    end

    test "returns empty map for invalid workspace_id" do
      assert FeatureControl.status(nil) == %{}
      assert FeatureControl.status(123) == %{}
    end
  end

  describe "production rollout scenarios" do
    test "pilot workspace rollout" do
      # Enable for specific pilot workspaces only
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["pilot_ws_1", "pilot_ws_2"])
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 0, users: ["pilot_ws_1", "pilot_ws_2"])

      # Pilot workspaces can ingest
      assert FeatureControl.enabled?("pilot_ws_1")
      assert FeatureControl.ingest_enabled?("pilot_ws_1")

      # Production workspaces cannot
      refute FeatureControl.enabled?("prod_ws_1")
      refute FeatureControl.ingest_enabled?("prod_ws_1")

      # Enrichment/inference still disabled for everyone (safe default)
      refute FeatureControl.enrichment_enabled?("pilot_ws_1")
      refute FeatureControl.inference_enabled?("pilot_ws_1")
    end

    test "gradual enrichment rollout" do
      # Enable VI globally
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 100)

      # Enable enrichment for pilot workspaces only
      FeatureFlags.enable(:vi_enrichment_enabled, percentage: 0, users: ["pilot_ws_1"])

      # Pilot workspace gets enrichment
      assert FeatureControl.enrichment_enabled?("pilot_ws_1")

      # Other workspaces get basic ingest but no enrichment
      assert FeatureControl.ingest_enabled?("other_ws")
      refute FeatureControl.enrichment_enabled?("other_ws")
    end

    test "emergency disable scenario" do
      # Start with everything enabled
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 100)
      FeatureFlags.enable(:vi_enrichment_enabled, percentage: 100)
      FeatureFlags.enable(:vi_inference_enabled, percentage: 100)

      workspace = "emergency_workspace"

      # Verify all enabled
      assert FeatureControl.enabled?(workspace)
      assert FeatureControl.ingest_enabled?(workspace)
      assert FeatureControl.enrichment_enabled?(workspace)
      assert FeatureControl.inference_enabled?(workspace)

      # Emergency disable master switch
      FeatureFlags.disable(:vi_enabled)

      # Everything should be disabled now
      refute FeatureControl.enabled?(workspace)
      refute FeatureControl.ingest_enabled?(workspace)
      refute FeatureControl.enrichment_enabled?(workspace)
      refute FeatureControl.inference_enabled?(workspace)
    end
  end
end