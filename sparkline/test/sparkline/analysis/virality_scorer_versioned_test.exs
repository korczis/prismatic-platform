defmodule Sparkline.Analysis.ViralityScorerVersionedTest do
  use ExUnit.Case, async: false

  alias Sparkline.Analysis.{ViralityScorerVersioned, ViralityScorerConfig}

  setup do
    # Save original config
    original_version = Application.get_env(:sparkline, :virality_scorer_version)
    original_kill_switch = Application.get_env(:sparkline, :virality_scorer_kill_switch)

    on_exit(fn ->
      # Restore original config
      if original_version do
        Application.put_env(:sparkline, :virality_scorer_version, original_version)
      else
        Application.delete_env(:sparkline, :virality_scorer_version)
      end

      if original_kill_switch do
        Application.put_env(:sparkline, :virality_scorer_kill_switch, original_kill_switch)
      else
        Application.delete_env(:sparkline, :virality_scorer_kill_switch)
      end

      # Clean up kill switch state
      Application.delete_env(:sparkline, :virality_scorer_kill_switch_reason)
      Application.delete_env(:sparkline, :virality_scorer_kill_switch_timestamp)
    end)

    :ok
  end

  describe "Version Routing" do
    test "defaults to v1 when no configuration" do
      Application.delete_env(:sparkline, :virality_scorer_version)
      Application.delete_env(:sparkline, :virality_scorer_kill_switch)

      modalities = %{emotional_contagion: 0.5}
      result = ViralityScorerVersioned.score(modalities)

      # V1 doesn't have these fields
      refute Map.has_key?(result, :signal_density)
      refute Map.has_key?(result, :coherence_factor)
      refute Map.has_key?(result, :calibration_method)
    end

    test "respects configured version" do
      ViralityScorerConfig.set_version(:v2)

      modalities = %{emotional_contagion: 0.5}
      result = ViralityScorerVersioned.score(modalities)

      # V2 has these fields
      assert Map.has_key?(result, :signal_density)
      assert Map.has_key?(result, :coherence_factor)
      assert result.version == "viral_potential_v2"
    end

    test "version option overrides configuration" do
      ViralityScorerConfig.set_version(:v1)

      modalities = %{emotional_contagion: 0.5}
      result = ViralityScorerVersioned.score(modalities, version: :v2)

      # Should use V2 despite config
      assert result.version == "viral_potential_v2"
      assert Map.has_key?(result, :signal_density)
    end
  end

  describe "Shadow Mode" do
    test "runs both versions and returns primary with metadata" do
      ViralityScorerConfig.set_version(:v1)

      modalities = %{
        emotional_contagion: 0.6,
        social_initiation: 0.4
      }

      result = ViralityScorerVersioned.score(modalities, shadow: true)

      # Should have shadow metadata
      assert Map.has_key?(result, :_shadow_mode)
      assert result._shadow_mode.primary_version == :v1
      assert Map.has_key?(result._shadow_mode, :v1_score)
      assert Map.has_key?(result._shadow_mode, :v2_score)
      assert Map.has_key?(result._shadow_mode, :difference)
      assert Map.has_key?(result._shadow_mode, :percentage_diff)

      # Primary result should be V1 (no V2-specific fields)
      refute Map.has_key?(result, :signal_density)
    end

    test "shadow mode with v2 as primary" do
      ViralityScorerConfig.set_version(:v2)

      modalities = %{
        emotional_contagion: 0.6,
        social_initiation: 0.4
      }

      result = ViralityScorerVersioned.score(modalities, shadow: true)

      # Should have shadow metadata
      assert result._shadow_mode.primary_version == :v2

      # Primary result should be V2
      assert Map.has_key?(result, :signal_density)
      assert result.version == "viral_potential_v2"
    end

    test "shadow mode calculates accurate differences" do
      modalities = %{
        emotional_contagion: 0.8,
        social_initiation: 0.2,
        storytelling: 0.6
      }

      result = ViralityScorerVersioned.score(modalities, shadow: true)

      # Verify difference calculation
      expected_diff = abs(result._shadow_mode.v1_score - result._shadow_mode.v2_score)
      assert_in_delta result._shadow_mode.difference, expected_diff, 0.001

      # Verify percentage calculation
      expected_pct = (expected_diff / max(result._shadow_mode.v1_score, 0.001)) * 100
      assert_in_delta result._shadow_mode.percentage_diff, expected_pct, 0.1
    end

    test "shadow mode works with score_from_traits" do
      traits = %{
        neuroticism: 0.6,
        openness: 0.7,
        extraversion: 0.5
      }

      result = ViralityScorerVersioned.score_from_traits(traits, shadow: true)

      assert Map.has_key?(result, :_shadow_mode)
      assert Map.has_key?(result._shadow_mode, :v1_score)
      assert Map.has_key?(result._shadow_mode, :v2_score)
    end
  end

  describe "Kill Switch" do
    test "kill switch forces v1 regardless of configuration" do
      # Set to V2
      ViralityScorerConfig.set_version(:v2)

      # Activate kill switch
      ViralityScorerConfig.activate_kill_switch("Test kill switch")

      modalities = %{emotional_contagion: 0.5}
      result = ViralityScorerVersioned.score(modalities)

      # Should use V1 despite V2 config
      refute Map.has_key?(result, :signal_density)
      refute Map.has_key?(result, :calibration_method)
    end

    test "kill switch deactivation restores normal operation" do
      # Set to V2
      ViralityScorerConfig.set_version(:v2)

      # Activate then deactivate
      ViralityScorerConfig.activate_kill_switch("Test")
      ViralityScorerConfig.deactivate_kill_switch()

      modalities = %{emotional_contagion: 0.5}
      result = ViralityScorerVersioned.score(modalities)

      # Should use V2 again
      assert Map.has_key?(result, :signal_density)
      assert result.version == "viral_potential_v2"
    end

    test "kill switch status includes details" do
      ViralityScorerConfig.activate_kill_switch("Format bias detected")

      status = ViralityScorerConfig.kill_switch_status()

      assert status.active == true
      assert status.reason == "Format bias detected"
      assert status.timestamp != nil
    end
  end

  describe "Configuration" do
    test "set_version validates input" do
      assert :ok = ViralityScorerConfig.set_version(:v1)
      assert :ok = ViralityScorerConfig.set_version(:v2)

      assert {:error, _} = ViralityScorerConfig.set_version(:v3)
      assert {:error, _} = ViralityScorerConfig.set_version("v1")
    end

    test "get_config provides full configuration" do
      config = ViralityScorerConfig.get_config()

      assert Map.has_key?(config, :current_version)
      assert Map.has_key?(config, :available_versions)
      assert Map.has_key?(config, :kill_switch)
      assert Map.has_key?(config, :thresholds)
      assert Map.has_key?(config, :environment)

      assert config.available_versions == [:v1, :v2]
      assert config.thresholds.format_bias == 0.15
      assert config.thresholds.variance == 0.40
    end

    test "dual_score provides side-by-side comparison" do
      modalities = %{
        emotional_contagion: 0.7,
        social_initiation: 0.3
      }

      comparison = ViralityScorerConfig.dual_score(modalities)

      assert Map.has_key?(comparison, :v1)
      assert Map.has_key?(comparison, :v2)
      assert Map.has_key?(comparison, :difference)
      assert Map.has_key?(comparison, :percentage_change)

      # V1 result structure
      refute Map.has_key?(comparison.v1, :signal_density)

      # V2 result structure
      assert Map.has_key?(comparison.v2, :signal_density)
      assert comparison.v2.version == "viral_potential_v2"
    end
  end

  describe "Monitoring Triggers" do
    test "format bias detection activates kill switch" do
      # This simulates detection of format bias
      result = ViralityScorerConfig.record_format_bias(0.20, "test context")

      assert result == :deprecated
      assert ViralityScorerConfig.kill_switch_active?() == true

      status = ViralityScorerConfig.kill_switch_status()
      assert status.reason =~ "Format bias detected"
    end

    test "format bias within tolerance doesn't trigger" do
      result = ViralityScorerConfig.record_format_bias(0.10, "test context")

      assert result == :ok
      assert ViralityScorerConfig.kill_switch_active?() == false
    end

    test "variance exceedance activates kill switch" do
      result = ViralityScorerConfig.record_variance(0.45, "test context")

      assert result == :deprecated
      assert ViralityScorerConfig.kill_switch_active?() == true

      status = ViralityScorerConfig.kill_switch_status()
      assert status.reason =~ "Variance exceeded"
    end

    test "variance within tolerance doesn't trigger" do
      result = ViralityScorerConfig.record_variance(0.35, "test context")

      assert result == :ok
      assert ViralityScorerConfig.kill_switch_active?() == false
    end
  end

  describe "Generate Insights Routing" do
    test "routes to correct version based on result metadata" do
      # V1 result
      v1_result = %{
        viral_potential: 0.6,
        subscores: %{},
        version: "virality_v1"
      }

      insights = ViralityScorerVersioned.generate_insights(v1_result)
      assert is_list(insights)

      # V2 result
      v2_result = %{
        viral_potential: 0.6,
        subscores: %{},
        signal_density: 0.5,
        version: "viral_potential_v2"
      }

      insights = ViralityScorerVersioned.generate_insights(v2_result)
      assert is_list(insights)
      # V2 insights may include calibration info
    end
  end

  describe "Info and Metadata" do
    test "get_info provides module information" do
      info = ViralityScorerVersioned.get_info()

      assert info.module == ViralityScorerVersioned
      assert info.v1_module == Sparkline.Analysis.ViralityScorer
      assert info.v2_module == Sparkline.Analysis.ViralityScorerV2
      assert info.shadow_mode_available == true
      assert Map.has_key?(info, :current_version)
    end
  end

  describe "Integration Tests" do
    test "V1 and V2 produce reasonable divergence for stable signals" do
      # Stable, balanced signals
      stable = %{
        emotional_contagion: 0.6,
        social_initiation: 0.6,
        storytelling: 0.6,
        question_formulation: 0.6
      }

      comparison = ViralityScorerConfig.dual_score(stable)

      # For stable signals, V1 and V2 should be relatively close
      assert comparison.difference < 0.2
    end

    test "V1 and V2 diverge appropriately for unstable signals" do
      # Highly variable signals
      unstable = %{
        emotional_contagion: 1.0,
        social_initiation: 0.0,
        storytelling: 1.0,
        question_formulation: 0.0
      }

      comparison = ViralityScorerConfig.dual_score(unstable)

      # V2 should penalize variance more
      assert comparison.v2.viral_potential <= comparison.v1.viral_potential
    end
  end
end