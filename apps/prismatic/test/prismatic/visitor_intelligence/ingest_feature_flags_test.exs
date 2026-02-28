defmodule Prismatic.VisitorIntelligence.IngestFeatureFlagsTest do
  use ExUnit.Case, async: false

  alias Prismatic.VisitorIntelligence.Ingest
  alias Prismatic.FeatureFlags

  # Valid test event data
  @valid_params %{
    "session_id" => "test_session",
    "event_type" => "pageview",
    "timestamp" => "2025-12-22T10:00:00Z",
    "page_url" => "https://example.com/test"
  }

  setup do
    # Initialize ETS table for each test
    FeatureFlags.init_table()

    # Clean up any existing flags
    :ets.delete_all_objects(FeatureFlags)

    :ok
  end

  describe "process_event/2 with feature flags" do
    test "returns {:error, :disabled} when vi_enabled is false (default)" do
      result = Ingest.process_event("test_workspace", @valid_params)
      assert result == {:error, :disabled}
    end

    test "returns {:error, :disabled} when vi_enabled is true but vi_ingest_enabled is false" do
      FeatureFlags.enable(:vi_enabled)
      # vi_ingest_enabled defaults to false

      result = Ingest.process_event("test_workspace", @valid_params)
      assert result == {:error, :disabled}
    end

    test "processes event when both vi_enabled and vi_ingest_enabled are true" do
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_ingest_enabled)

      # Note: This will likely fail with Broadway not running, but we're testing flag logic
      result = Ingest.process_event("test_workspace", @valid_params)

      # Should not return :disabled error - may return other errors (Broadway, etc)
      refute match?({:error, :disabled}, result)
      # Likely returns {:error, :enqueue_failed, _} due to Broadway not running in test
      assert match?({:error, :enqueue_failed, _}, result) or result == :ok
    end

    test "respects per-workspace flag overrides" do
      # Enable for specific workspace only
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["pilot_workspace"])
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 0, users: ["pilot_workspace"])

      # Pilot workspace should not get :disabled error
      result_pilot = Ingest.process_event("pilot_workspace", @valid_params)
      refute match?({:error, :disabled}, result_pilot)

      # Regular workspace should get :disabled error
      result_regular = Ingest.process_event("regular_workspace", @valid_params)
      assert result_regular == {:error, :disabled}
    end

    test "handles invalid workspace_id gracefully" do
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_ingest_enabled)

      # Invalid workspace_ids should return disabled (fail-closed)
      result_nil = Ingest.process_event(nil, @valid_params)
      assert match?({:error, :invalid_payload, _}, result_nil)

      result_number = Ingest.process_event(123, @valid_params)
      assert match?({:error, :invalid_payload, _}, result_number)
    end

    test "emits telemetry for disabled attempts" do
      # Capture telemetry events
      test_pid = self()
      telemetry_handler_id = make_ref()

      :telemetry.attach(
        telemetry_handler_id,
        [:prismatic, :vi, :ingest, :disabled],
        fn name, measurements, metadata, _ ->
          send(test_pid, {:telemetry, name, measurements, metadata})
        end,
        nil
      )

      # Attempt ingest with flags disabled (default)
      Ingest.process_event("test_workspace", @valid_params)

      # Should receive telemetry event
      assert_receive {:telemetry, [:prismatic, :vi, :ingest, :disabled], %{count: 1},
                      %{workspace_id: "test_workspace", event_type: "pageview"}},
                     1000

      # Clean up
      :telemetry.detach(telemetry_handler_id)
    end

    test "validates payload before checking feature flags" do
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_ingest_enabled)

      # Invalid payload should fail validation, not feature flag check
      invalid_params = %{"invalid" => "data"}
      result = Ingest.process_event("test_workspace", invalid_params)

      assert match?({:error, :invalid_payload, _}, result)
    end
  end

  describe "feature flag edge cases" do
    test "graceful degradation when ETS table is missing" do
      # Delete ETS table to simulate system issues
      :ets.delete(FeatureFlags)

      # Should fail closed (return disabled)
      result = Ingest.process_event("test_workspace", @valid_params)
      assert result == {:error, :disabled}
    end

    test "handles percentage rollouts correctly" do
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 100)

      # With 100% rollout, should work for any workspace
      result1 = Ingest.process_event("random_workspace_1", @valid_params)
      result2 = Ingest.process_event("random_workspace_2", @valid_params)

      # Both should not return disabled
      refute match?({:error, :disabled}, result1)
      refute match?({:error, :disabled}, result2)

      # Test 0% rollout
      FeatureFlags.enable(:vi_enabled, percentage: 0)
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 0)

      result3 = Ingest.process_event("random_workspace_3", @valid_params)
      assert result3 == {:error, :disabled}
    end

    test "master switch overrides all other flags" do
      # Enable everything
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 100)
      FeatureFlags.enable(:vi_enrichment_enabled, percentage: 100)
      FeatureFlags.enable(:vi_inference_enabled, percentage: 100)

      # Disable master switch
      FeatureFlags.disable(:vi_enabled)

      # Should be disabled despite other flags being enabled
      result = Ingest.process_event("test_workspace", @valid_params)
      assert result == {:error, :disabled}
    end
  end

  describe "session_id namespacing with feature flags" do
    test "feature flags work with both namespaced and non-namespaced session_id" do
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["test_workspace"])
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 0, users: ["test_workspace"])

      # Test with non-namespaced session_id
      params1 = Map.put(@valid_params, "session_id", "simple_session")
      result1 = Ingest.process_event("test_workspace", params1)
      refute match?({:error, :disabled}, result1)

      # Test with already-namespaced session_id
      params2 = Map.put(@valid_params, "session_id", "other_workspace:session_123")
      result2 = Ingest.process_event("test_workspace", params2)
      refute match?({:error, :disabled}, result2)
    end
  end
end
