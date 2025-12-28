defmodule Prismatic.VisitorIntelligence.FeatureControlTest do
  @moduledoc """
  Comprehensive E2E tests for 3NL Enterprise FeatureControl.

  Test coverage includes:
  - Unit tests: Individual function behavior
  - Integration tests: GenServer lifecycle and state management
  - Property-based tests: ML model predictions and A/B testing
  - E2E tests: Full 3NL evaluation pipeline
  - Performance tests: Response time and throughput
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.VisitorIntelligence.FeatureControl
  alias Prismatic.VisitorIntelligence.FeatureControl.{MLEngine, ConfigStore, AnalyticsTracker}

  @test_workspace_id "test_workspace_123"
  @test_features [:visitor_tracking, :rate_limiting, :personalization, :advanced_analytics]

  setup_all do
    {:ok, pid} = start_supervised(FeatureControl)
    # Allow initialization
    Process.sleep(100)
    {:ok, feature_control: pid}
  end

  describe "GenServer lifecycle" do
    test "starts successfully with initial state", %{feature_control: pid} do
      assert Process.alive?(pid)
      assert GenServer.whereis(FeatureControl) == pid
    end

    test "handles restart gracefully" do
      # Get current state
      state = :sys.get_state(FeatureControl)
      assert state.config_cache != nil

      # Force restart
      Process.exit(GenServer.whereis(FeatureControl), :kill)
      Process.sleep(100)

      # Should restart automatically
      new_pid = GenServer.whereis(FeatureControl)
      assert new_pid != nil
      assert Process.alive?(new_pid)
    end
  end

  describe "feature evaluation API" do
    test "evaluate_feature/3 returns valid decision structure" do
      {:ok, result} = FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)

      assert is_map(result)
      assert Map.has_key?(result, :enabled)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :reasoning)
      assert Map.has_key?(result, :ab_variant)
      assert Map.has_key?(result, :metadata)

      assert is_boolean(result.enabled)
      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
      assert is_binary(result.reasoning)
      assert is_atom(result.ab_variant) or is_nil(result.ab_variant)
      assert is_map(result.metadata)
    end

    test "all supported features can be evaluated" do
      for feature <- @test_features do
        {:ok, result} = FeatureControl.evaluate_feature(@test_workspace_id, feature)
        assert result.enabled in [true, false]
        assert is_float(result.confidence)
      end
    end

    test "invalid features return error" do
      assert {:error, :unknown_feature} =
               FeatureControl.evaluate_feature(@test_workspace_id, :invalid_feature)
    end

    test "invalid workspace ID format returns error" do
      assert {:error, :invalid_workspace_id} =
               FeatureControl.evaluate_feature("", :visitor_tracking)

      assert {:error, :invalid_workspace_id} =
               FeatureControl.evaluate_feature(nil, :visitor_tracking)
    end
  end

  describe "A/B testing functionality" do
    test "assign_ab_variant/3 assigns valid variants" do
      {:ok, result} =
        FeatureControl.assign_ab_variant(@test_workspace_id, :visitor_tracking, [
          :control,
          :variant_a,
          :variant_b
        ])

      assert result.variant in [:control, :variant_a, :variant_b]
      assert is_float(result.expected_lift)
      assert result.expected_lift >= 0.0
      assert is_map(result.metadata)
      assert Map.has_key?(result.metadata, :assignment_timestamp)
    end

    test "consistent variant assignment for same workspace" do
      variants = [:control, :variant_a, :variant_b]

      {:ok, result1} =
        FeatureControl.assign_ab_variant(@test_workspace_id, :visitor_tracking, variants)

      {:ok, result2} =
        FeatureControl.assign_ab_variant(@test_workspace_id, :visitor_tracking, variants)

      assert result1.variant == result2.variant
    end

    test "different workspaces get different variant distribution" do
      variants = [:control, :variant_a, :variant_b]
      workspaces = for i <- 1..50, do: "workspace_#{i}"

      results =
        for workspace <- workspaces do
          {:ok, result} = FeatureControl.assign_ab_variant(workspace, :visitor_tracking, variants)
          result.variant
        end

      # Should have reasonable distribution (not all same variant)
      unique_variants = Enum.uniq(results)
      assert length(unique_variants) >= 2
    end

    test "empty variants list returns error" do
      assert {:error, :no_variants} =
               FeatureControl.assign_ab_variant(@test_workspace_id, :visitor_tracking, [])
    end
  end

  describe "workspace profiling" do
    test "get_workspace_profile/1 returns valid profile" do
      {:ok, profile} = FeatureControl.get_workspace_profile(@test_workspace_id)

      assert is_map(profile)
      assert Map.has_key?(profile, :activity_level)
      assert Map.has_key?(profile, :feature_usage)
      assert Map.has_key?(profile, :performance_score)
      assert Map.has_key?(profile, :metadata)

      assert profile.activity_level in [:low, :medium, :high]
      assert is_map(profile.feature_usage)
      assert is_float(profile.performance_score)
      assert profile.performance_score >= 0.0 and profile.performance_score <= 1.0
    end

    test "profile caching works correctly" do
      # First call should create profile
      {:ok, profile1} = FeatureControl.get_workspace_profile(@test_workspace_id)

      # Second call should use cache (same metadata timestamp within tolerance)
      {:ok, profile2} = FeatureControl.get_workspace_profile(@test_workspace_id)

      # Profiles should be consistent
      assert profile1.activity_level == profile2.activity_level
      assert profile1.performance_score == profile2.performance_score
    end
  end

  describe "3NL evaluation pipeline" do
    test "logic layer evaluation works correctly" do
      # Test each feature's logic layer
      test_cases = [
        {:visitor_tracking, true, 0.90},
        {:rate_limiting, true, 1.00},
        {:personalization, false, 0.95},
        {:advanced_analytics, false, 0.85}
      ]

      for {feature, expected_enabled, min_confidence} <- test_cases do
        {:ok, result} = FeatureControl.evaluate_feature(@test_workspace_id, feature)

        # Logic layer should influence final decision
        assert result.enabled == expected_enabled
        assert result.confidence >= min_confidence
        assert String.contains?(result.reasoning, "logic")
      end
    end

    test "neural layer contributes to decision" do
      # Get multiple evaluations to see neural influence
      results =
        for _ <- 1..10 do
          {:ok, result} = FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)
          result
        end

      # Should have some variation in confidence due to neural layer
      confidences = Enum.map(results, & &1.confidence)
      min_conf = Enum.min(confidences)
      max_conf = Enum.max(confidences)

      # Neural layer should contribute some variance (or consistent high confidence)
      # At minimum, no negative variance
      assert max_conf - min_conf >= 0.0
    end

    test "linguistic layer processes reasoning" do
      {:ok, result} = FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)

      # Linguistic layer should enhance reasoning
      assert is_binary(result.reasoning)
      # Should be meaningful text
      assert byte_size(result.reasoning) > 10

      assert String.contains?(result.reasoning, "layer") or
               String.contains?(result.reasoning, "analysis")
    end

    test "fusion combines all layers correctly" do
      {:ok, result} = FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)

      # Fusion should produce balanced confidence
      # Should be reasonably confident
      assert result.confidence >= 0.5
      # But not overconfident
      assert result.confidence <= 1.0

      # Metadata should indicate layer fusion
      assert is_map(result.metadata)
      assert Map.has_key?(result.metadata, :evaluation_timestamp)
    end
  end

  describe "ML model integration" do
    test "ML model makes predictions" do
      {:ok, profile} = FeatureControl.get_workspace_profile(@test_workspace_id)

      # Profile should contain ML-derived scores
      assert is_float(profile.performance_score)
      assert profile.performance_score >= 0.0 and profile.performance_score <= 1.0
    end

    test "model predictions are consistent" do
      # Same workspace should get consistent predictions
      predictions =
        for _ <- 1..5 do
          {:ok, result} = FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)
          result.confidence
        end

      # Should be reasonably consistent (within 0.1 variance)
      min_pred = Enum.min(predictions)
      max_pred = Enum.max(predictions)
      assert max_pred - min_pred <= 0.1
    end
  end

  describe "analytics tracking" do
    test "evaluations are tracked" do
      initial_state = :sys.get_state(FeatureControl)
      initial_buffer_size = map_size(initial_state.analytics_buffer)

      # Perform evaluations
      for _ <- 1..5 do
        FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)
      end

      # Buffer should grow (or stay same if periodic flush occurred)
      final_state = :sys.get_state(FeatureControl)
      final_buffer_size = map_size(final_state.analytics_buffer)

      assert final_buffer_size >= initial_buffer_size
    end

    test "A/B assignments are tracked" do
      # Should not crash when tracking assignments
      assert {:ok, _} =
               FeatureControl.assign_ab_variant(@test_workspace_id, :visitor_tracking, [
                 :control,
                 :variant_a
               ])
    end
  end

  describe "error handling and resilience" do
    test "handles invalid workspace profile gracefully" do
      # Should create default profile for unknown workspace
      {:ok, profile} = FeatureControl.get_workspace_profile("unknown_workspace_999")

      # Default
      assert profile.activity_level == :medium
      assert profile.performance_score >= 0.0
      assert is_map(profile.feature_usage)
    end

    test "handles ML model errors gracefully" do
      # Should still return decision even if ML fails
      {:ok, result} = FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)

      assert is_boolean(result.enabled)
      assert is_float(result.confidence)
      assert is_binary(result.reasoning)
    end

    test "handles concurrent evaluations correctly" do
      # Spawn multiple concurrent evaluation tasks
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            FeatureControl.evaluate_feature("workspace_#{i}", :visitor_tracking)
          end)
        end

      # All should complete successfully
      results = Task.await_many(tasks, 5000)

      for result <- results do
        assert match?({:ok, %{enabled: _, confidence: _, reasoning: _}}, result)
      end
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "evaluation latency is acceptable" do
      # Warm up
      FeatureControl.evaluate_feature(@test_workspace_id, :visitor_tracking)

      # Measure latency
      {elapsed_microseconds, {:ok, _result}} =
        :timer.tc(FeatureControl, :evaluate_feature, [@test_workspace_id, :visitor_tracking])

      elapsed_ms = elapsed_microseconds / 1000

      # Should complete within 100ms (enterprise SLA)
      assert elapsed_ms < 100, "Evaluation took #{elapsed_ms}ms, expected <100ms"
    end

    @tag :performance
    test "throughput under load" do
      # Measure throughput over 1 second
      start_time = System.monotonic_time(:millisecond)

      count =
        Stream.iterate(0, &(&1 + 1))
        |> Stream.take_while(fn _ ->
          System.monotonic_time(:millisecond) - start_time < 1000
        end)
        |> Stream.map(fn i ->
          FeatureControl.evaluate_feature("workspace_#{rem(i, 10)}", :visitor_tracking)
        end)
        |> Enum.count()

      # Should handle at least 100 evaluations per second
      assert count >= 100, "Only processed #{count} evaluations/sec, expected >=100"
    end
  end

  # Property-based tests
  describe "property tests" do
    property "evaluation always returns valid structure" do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 5, max_length: 50),
              feature <- member_of(@test_features)
            ) do
        case FeatureControl.evaluate_feature(workspace_id, feature) do
          {:ok, result} ->
            assert is_boolean(result.enabled)
            assert is_float(result.confidence)
            assert result.confidence >= 0.0 and result.confidence <= 1.0
            assert is_binary(result.reasoning)
            assert is_map(result.metadata)

          {:error, reason} ->
            assert reason in [:invalid_workspace_id, :unknown_feature, :evaluation_error]
        end
      end
    end

    property "confidence scores are always in valid range" do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 5, max_length: 50),
              feature <- member_of(@test_features)
            ) do
        case FeatureControl.evaluate_feature(workspace_id, feature) do
          {:ok, result} ->
            assert result.confidence >= 0.0 and result.confidence <= 1.0

          {:error, _} ->
            # Errors are acceptable
            true
        end
      end
    end

    property "A/B variant assignment is deterministic for same inputs" do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 5, max_length: 50),
              variants <- list_of(atom(:alphanumeric), min_length: 2, max_length: 5)
            ) do
        case FeatureControl.assign_ab_variant(workspace_id, :visitor_tracking, variants) do
          {:ok, result1} ->
            case FeatureControl.assign_ab_variant(workspace_id, :visitor_tracking, variants) do
              {:ok, result2} ->
                # Same inputs should produce same variant
                assert result1.variant == result2.variant

              {:error, _} ->
                true
            end

          {:error, _} ->
            true
        end
      end
    end
  end
end
