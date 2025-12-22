defmodule Prismatic.VisitorIntelligence.Broadway.StagesFeatureFlagsTest do
  use ExUnit.Case, async: false

  alias Prismatic.VisitorIntelligence.Broadway.Stages
  alias Prismatic.VisitorIntelligence.FeatureControl
  alias Prismatic.FeatureFlags
  alias Prismatic.VisitorIntelligence.Broadway.CircuitBreaker

  # Simple mock context - doesn't need to support actual enrichment
  @mock_context %{
    config: %{},
    telemetry_metadata: %{},
    enrichment_adapters: [],
    inference_adapters: [],
    circuit_breakers: %{
      rb2b: CircuitBreaker.new(:rb2b)  # Mock circuit breaker for RB2B service
    }
  }

  # Mock event structure used by Broadway
  @base_event %{
    session_id: "workspace_123:session_abc",
    event_type: "pageview",
    timestamp: "2025-12-22T10:00:00Z",
    page_url: "https://example.com/pricing",
    metadata: %{
      source: "ingest"
    }
  }

  setup do
    # Initialize ETS table for each test
    FeatureFlags.init_table()

    # Clean up any existing flags
    :ets.delete_all_objects(FeatureFlags)

    :ok
  end

  describe "Enrichment.process/2 with feature flags" do
    # Note: We can't easily test the "enabled" case without full Broadway context,
    # so we focus on testing the "disabled" (skip) behavior which is the critical safety feature

    test "skips processing when vi_enabled is false" do
      # vi_enabled defaults to false
      FeatureFlags.enable(:vi_enrichment_enabled)

      # Process event
      {:ok, result} = Stages.Enrichment.process(@base_event, @mock_context)

      # Should be skipped due to master flag
      assert result.enrichment_skipped == true
      assert get_in(result, [:metadata, :enrichment_disabled]) == true

      # Should NOT have enrichment metadata
      refute Map.has_key?(result, :enrichment_metadata)
    end

    test "skips processing when vi_enrichment_enabled is false" do
      # Enable master flag but leave enrichment disabled
      FeatureFlags.enable(:vi_enabled)
      # vi_enrichment_enabled defaults to false

      # Process event
      {:ok, result} = Stages.Enrichment.process(@base_event, @mock_context)

      # Should be skipped due to enrichment flag
      assert result.enrichment_skipped == true
      assert get_in(result, [:metadata, :enrichment_disabled]) == true

      # Should NOT have enrichment metadata
      refute Map.has_key?(result, :enrichment_metadata)
    end

    test "respects per-workspace flag overrides" do
      # Enable for specific workspace only
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["workspace_123"])
      FeatureFlags.enable(:vi_enrichment_enabled, percentage: 0, users: ["workspace_123"])

      # Event with workspace_123 should NOT be skipped (we can't test full processing)
      {:ok, result} = Stages.Enrichment.process(@base_event, @mock_context)
      # It might still fail due to missing context, but it shouldn't have skip flags
      refute Map.get(result, :enrichment_skipped, false)

      # Event with different workspace should be skipped
      other_event = %{@base_event | session_id: "workspace_456:session_xyz"}
      {:ok, result2} = Stages.Enrichment.process(other_event, @mock_context)
      assert result2.enrichment_skipped == true
    end

    test "preserves original event data when skipped" do
      # Flags disabled
      FeatureFlags.disable(:vi_enabled)
      FeatureFlags.disable(:vi_enrichment_enabled)

      {:ok, result} = Stages.Enrichment.process(@base_event, @mock_context)

      # Original event data should be preserved
      assert result.session_id == @base_event.session_id
      assert result.event_type == @base_event.event_type
      assert result.timestamp == @base_event.timestamp
      assert result.page_url == @base_event.page_url

      # Should have skip flags but preserve other metadata
      assert result.enrichment_skipped == true
      assert get_in(result, [:metadata, :enrichment_disabled]) == true
      assert get_in(result, [:metadata, :source]) == "ingest"  # preserved
    end
  end

  describe "Inference.process/1 with feature flags" do
    # Note: We can't easily test the "enabled" case without full Broadway context,
    # so we focus on testing the "disabled" (skip) behavior which is the critical safety feature

    test "skips processing when vi_enabled is false" do
      # vi_enabled defaults to false
      FeatureFlags.enable(:vi_inference_enabled)

      # Process event
      {:ok, result} = Stages.Inference.process(@base_event)

      # Should be skipped due to master flag
      assert result.inference_skipped == true
      assert get_in(result, [:metadata, :inference_disabled]) == true

      # Should NOT have inference metadata
      refute Map.has_key?(result, :inference_metadata)
    end

    test "skips processing when vi_inference_enabled is false" do
      # Enable master flag but leave inference disabled
      FeatureFlags.enable(:vi_enabled)
      # vi_inference_enabled defaults to false

      # Process event
      {:ok, result} = Stages.Inference.process(@base_event)

      # Should be skipped due to inference flag
      assert result.inference_skipped == true
      assert get_in(result, [:metadata, :inference_disabled]) == true

      # Should NOT have inference metadata
      refute Map.has_key?(result, :inference_metadata)
    end

    test "respects per-workspace flag overrides" do
      # Enable for specific workspace only
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["workspace_123"])
      FeatureFlags.enable(:vi_inference_enabled, percentage: 0, users: ["workspace_123"])

      # Event with workspace_123 should process
      {:ok, result} = Stages.Inference.process(@base_event)
      refute Map.has_key?(result, :inference_skipped)

      # Event with different workspace should be skipped
      other_event = %{@base_event | session_id: "workspace_456:session_xyz"}
      {:ok, result2} = Stages.Inference.process(other_event)
      assert result2.inference_skipped == true
    end

    test "handles malformed session_id gracefully" do
      FeatureFlags.enable(:vi_enabled)
      FeatureFlags.enable(:vi_inference_enabled)

      # Test with various malformed session_id values
      test_cases = [
        nil,                           # nil session_id
        123,                           # non-string session_id
        "",                            # empty string
        "single_part",                 # no colon separator
        ":missing_workspace",          # empty workspace part
        "workspace:",                  # empty session part
        "too:many:colons:here"         # multiple colons (should take first)
      ]

      for session_id <- test_cases do
        event = %{@base_event | session_id: session_id}
        {:ok, result} = Stages.Inference.process(event)

        # Should process (defaults to "default" workspace)
        refute Map.has_key?(result, :inference_skipped),
          "Failed for session_id: #{inspect(session_id)}"
      end
    end

    test "preserves original event data when skipped" do
      # Flags disabled
      FeatureFlags.disable(:vi_enabled)
      FeatureFlags.disable(:vi_inference_enabled)

      {:ok, result} = Stages.Inference.process(@base_event)

      # Original event data should be preserved
      assert result.session_id == @base_event.session_id
      assert result.event_type == @base_event.event_type
      assert result.timestamp == @base_event.timestamp
      assert result.page_url == @base_event.page_url

      # Should have skip flags but preserve other metadata
      assert result.inference_skipped == true
      assert get_in(result, [:metadata, :inference_disabled]) == true
      assert get_in(result, [:metadata, :source]) == "ingest"  # preserved
    end
  end

  describe "pipeline safety with disabled stages" do
    test "events flow through pipeline even when all stages disabled" do
      # Disable all VI flags
      FeatureFlags.disable(:vi_enabled)
      FeatureFlags.disable(:vi_ingest_enabled)
      FeatureFlags.disable(:vi_enrichment_enabled)
      FeatureFlags.disable(:vi_inference_enabled)

      # Simulate full pipeline flow
      {:ok, enriched} = Stages.Enrichment.process(@base_event, @mock_context)
      {:ok, inferred} = Stages.Inference.process(enriched)

      # Event should flow through without errors
      assert enriched.enrichment_skipped == true
      assert inferred.inference_skipped == true

      # Original data preserved throughout
      assert inferred.session_id == @base_event.session_id
      assert inferred.event_type == @base_event.event_type
      assert inferred.timestamp == @base_event.timestamp
      assert inferred.page_url == @base_event.page_url

      # Both skip flags present
      assert get_in(inferred, [:metadata, :enrichment_disabled]) == true
      assert get_in(inferred, [:metadata, :inference_disabled]) == true
    end

    test "no crashes or exceptions when stages disabled" do
      # Disable flags
      FeatureFlags.disable(:vi_enabled)

      # Should not raise any exceptions
      assert {:ok, _result} = Stages.Enrichment.process(@base_event, @mock_context)
      assert {:ok, _result} = Stages.Inference.process(@base_event)
    end

    test "master switch disables all stages" do
      # Enable all stage flags but disable master
      FeatureFlags.disable(:vi_enabled)
      FeatureFlags.enable(:vi_ingest_enabled)
      FeatureFlags.enable(:vi_enrichment_enabled)
      FeatureFlags.enable(:vi_inference_enabled)

      # All stages should be disabled due to master switch
      {:ok, enriched} = Stages.Enrichment.process(@base_event, @mock_context)
      {:ok, inferred} = Stages.Inference.process(@base_event)

      assert enriched.enrichment_skipped == true
      assert inferred.inference_skipped == true
    end

    test "gradual rollout scenario works" do
      # Enable VI globally but enrichment/inference for pilot workspaces only
      FeatureFlags.enable(:vi_enabled, percentage: 100)
      FeatureFlags.enable(:vi_ingest_enabled, percentage: 100)
      FeatureFlags.enable(:vi_enrichment_enabled, percentage: 0, users: ["workspace_pilot"])
      FeatureFlags.enable(:vi_inference_enabled, percentage: 0, users: ["workspace_pilot"])

      # Pilot workspace gets full processing
      pilot_event = %{@base_event | session_id: "workspace_pilot:session_123"}
      {:ok, enriched_pilot} = Stages.Enrichment.process(pilot_event, @mock_context)
      {:ok, inferred_pilot} = Stages.Inference.process(enriched_pilot)

      refute Map.has_key?(enriched_pilot, :enrichment_skipped)
      refute Map.has_key?(inferred_pilot, :inference_skipped)

      # Regular workspace gets basic ingest only (stages skipped)
      regular_event = %{@base_event | session_id: "workspace_regular:session_456"}
      {:ok, enriched_regular} = Stages.Enrichment.process(regular_event, @mock_context)
      {:ok, inferred_regular} = Stages.Inference.process(enriched_regular)

      assert enriched_regular.enrichment_skipped == true
      assert inferred_regular.inference_skipped == true
    end
  end

  describe "workspace extraction edge cases" do
    test "extract_workspace_id handles various formats" do
      # Test the private extract_workspace_id function behavior
      # by observing flag checks on different session_id formats

      # Enable flags only for "workspace_test"
      FeatureFlags.enable(:vi_enabled, percentage: 0, users: ["workspace_test"])
      FeatureFlags.enable(:vi_enrichment_enabled, percentage: 0, users: ["workspace_test"])

      test_cases = [
        {"workspace_test:session_123", false},      # should work (not skipped)
        {"workspace_other:session_123", true},     # should be skipped
        {"workspace_test", true},                  # no colon, defaults to "default"
        {"", true},                                # empty string
        {nil, true}                                # nil (handled by extract_workspace_id)
      ]

      for {session_id, should_skip} <- test_cases do
        event = Map.put(@base_event, :session_id, session_id)
        {:ok, result} = Stages.Enrichment.process(event, @mock_context)

        if should_skip do
          assert Map.has_key?(result, :enrichment_skipped),
            "Expected skip for session_id: #{inspect(session_id)}"
        else
          refute Map.has_key?(result, :enrichment_skipped),
            "Expected no skip for session_id: #{inspect(session_id)}"
        end
      end
    end
  end
end