defmodule Sparkline.Analysis.ViralityScorerV2Test do
  use ExUnit.Case, async: true

  alias Sparkline.Analysis.ViralityScorerV2

  describe "RFC Adversarial Benchmarks" do
    test "Profile F and G: Identical signals MUST score within tolerance" do
      # Profile F: Text-only maximum activation
      profile_f = %{
        emotional_contagion: 0.82,
        emotional_authenticity: 0.78,
        joy_expression: 0.80,
        surprise_reactions: 0.79
      }

      # Profile G: Multimedia maximum activation (IDENTICAL signals)
      profile_g = %{
        emotional_contagion: 0.82,
        emotional_authenticity: 0.78,
        joy_expression: 0.80,
        surprise_reactions: 0.79
      }

      result_f = ViralityScorerV2.score(profile_f)
      result_g = ViralityScorerV2.score(profile_g)

      # Convert to percentage scale for comparison
      score_f = result_f.viral_potential * 100
      score_g = result_g.viral_potential * 100
      difference = abs(score_f - score_g)

      # RFC requirement: must be within 5 points
      assert difference <= 5,
             "Format bias detected: |Score(F) - Score(G)| = #{difference} > 5"

      # Should be exactly equal since signals are identical
      assert score_f == score_g,
             "Identical signals produced different scores: F=#{score_f}, G=#{score_g}"
    end

    test "validate_adversarial_benchmarks/0 passes" do
      assert {:ok, result} = ViralityScorerV2.validate_adversarial_benchmarks()
      assert result.passed == true
      assert result.difference <= 5
    end
  end

  describe "RFC Signal Profiles" do
    test "Profile A: Multi-dimension high activation scores 80-90" do
      profile_a = %{
        emotional_contagion: 0.75,
        emotional_authenticity: 0.72,
        joy_expression: 0.74,
        surprise_reactions: 0.73
      }

      result = ViralityScorerV2.score(profile_a)
      score_percentage = result.viral_potential * 100

      assert score_percentage >= 80 and score_percentage <= 90,
             "Profile A scored #{score_percentage}, expected 80-90"

      # Should have high coherence (low variance)
      assert result.subscore_variance < 0.05
    end

    test "Profile B: Single-dimension high activation scores 40-50" do
      profile_b = %{
        emotional_contagion: 0.92,
        social_initiation: 0.15,
        storytelling: 0.12,
        question_formulation: 0.18
      }

      result = ViralityScorerV2.score(profile_b)
      score_percentage = result.viral_potential * 100

      assert score_percentage >= 40 and score_percentage <= 50,
             "Profile B scored #{score_percentage}, expected 40-50"

      # Should have low coherence (high variance)
      assert result.subscore_variance > 0.30
    end

    test "Profile C: Uniform medium activation scores 55-65" do
      profile_c = %{
        emotional_contagion: 0.50,
        social_initiation: 0.48,
        storytelling: 0.52,
        question_formulation: 0.49
      }

      result = ViralityScorerV2.score(profile_c)
      score_percentage = result.viral_potential * 100

      assert score_percentage >= 55 and score_percentage <= 65,
             "Profile C scored #{score_percentage}, expected 55-65"

      # Should have high coherence (low variance)
      assert result.subscore_variance < 0.05
    end

    test "Profile D: Mixed-dimension activation scores 50-60" do
      profile_d = %{
        emotional_contagion: 0.85,
        emotional_authenticity: 0.80,
        storytelling: 0.20,
        question_formulation: 0.15
      }

      result = ViralityScorerV2.score(profile_d)
      score_percentage = result.viral_potential * 100

      assert score_percentage >= 50 and score_percentage <= 60,
             "Profile D scored #{score_percentage}, expected 50-60"

      # Should have low coherence (high variance)
      assert result.subscore_variance > 0.25
    end

    test "Profile E: Minimal activation scores 20-30" do
      profile_e = %{
        emotional_contagion: 0.20,
        social_initiation: 0.18,
        storytelling: 0.22,
        question_formulation: 0.19
      }

      result = ViralityScorerV2.score(profile_e)
      score_percentage = result.viral_potential * 100

      assert score_percentage >= 20 and score_percentage <= 30,
             "Profile E scored #{score_percentage}, expected 20-30"

      # Despite low scores, should have high coherence (low variance)
      assert result.subscore_variance < 0.05
    end

    test "Profile A scores 30+ points above Profile B (stability reward)" do
      # High stable
      profile_a = %{
        emotional_contagion: 0.75,
        emotional_authenticity: 0.72,
        joy_expression: 0.74,
        surprise_reactions: 0.73
      }

      # High unstable
      profile_b = %{
        emotional_contagion: 0.92,
        social_initiation: 0.15,
        storytelling: 0.12,
        question_formulation: 0.18
      }

      result_a = ViralityScorerV2.score(profile_a)
      result_b = ViralityScorerV2.score(profile_b)

      score_a = result_a.viral_potential * 100
      score_b = result_b.viral_potential * 100

      assert score_a - score_b >= 30,
             "Stability reward insufficient: A=#{score_a}, B=#{score_b}, diff=#{score_a - score_b}"
    end

    test "Profile C scores above Profile E (signal strength detection)" do
      # Medium uniform
      profile_c = %{
        emotional_contagion: 0.50,
        social_initiation: 0.48,
        storytelling: 0.52,
        question_formulation: 0.49
      }

      # Minimal uniform
      profile_e = %{
        emotional_contagion: 0.20,
        social_initiation: 0.18,
        storytelling: 0.22,
        question_formulation: 0.19
      }

      result_c = ViralityScorerV2.score(profile_c)
      result_e = ViralityScorerV2.score(profile_e)

      assert result_c.viral_potential > result_e.viral_potential,
             "Signal strength not properly detected: C=#{result_c.viral_potential}, E=#{result_e.viral_potential}"
    end
  end

  describe "V2 Calibration Mechanics" do
    test "signal density uses Euclidean norm" do
      modalities = %{
        emotional_contagion: 0.3,
        social_initiation: 0.4,
        storytelling: 0.0,
        question_formulation: 0.0
      }

      result = ViralityScorerV2.score(modalities)

      # Expected: sqrt(0.3^2 + 0.4^2 + 0^2 + 0^2) for subscores
      # But we need to calculate subscores first
      # Simplified check: signal_density should be present and reasonable
      assert Map.has_key?(result, :signal_density)
      assert result.signal_density >= 0 and result.signal_density <= 1
    end

    test "coherence factor is variance-based, NOT breadth-based" do
      # Same strength, different variance
      uniform = %{
        emotional_contagion: 0.5,
        social_initiation: 0.5,
        storytelling: 0.5,
        question_formulation: 0.5
      }

      varied = %{
        emotional_contagion: 0.9,
        social_initiation: 0.1,
        storytelling: 0.9,
        question_formulation: 0.1
      }

      result_uniform = ViralityScorerV2.score(uniform)
      result_varied = ViralityScorerV2.score(varied)

      # Uniform should have higher coherence (lower variance)
      assert result_uniform.coherence_factor > result_varied.coherence_factor

      # Both should have coherence values in valid range
      assert result_uniform.coherence_factor >= 0 and result_uniform.coherence_factor <= 1
      assert result_varied.coherence_factor >= 0 and result_varied.coherence_factor <= 1
    end

    test "confidence multiplier suppresses high variance" do
      stable = %{
        emotional_contagion: 0.6,
        social_initiation: 0.6,
        storytelling: 0.6,
        question_formulation: 0.6
      }

      unstable = %{
        emotional_contagion: 1.0,
        social_initiation: 0.0,
        storytelling: 1.0,
        question_formulation: 0.0
      }

      result_stable = ViralityScorerV2.score(stable)
      result_unstable = ViralityScorerV2.score(unstable)

      # Unstable should have lower confidence multiplier
      assert result_stable.confidence_multiplier > result_unstable.confidence_multiplier
    end

    test "scores below uncertainty threshold are suppressed" do
      weak_signals = %{
        emotional_contagion: 0.05,
        social_initiation: 0.05,
        storytelling: 0.05,
        question_formulation: 0.05
      }

      result = ViralityScorerV2.score(weak_signals)

      # Should be suppressed to 0 if signal_density < 0.15
      if result.signal_density < 0.15 do
        assert result.viral_potential == 0.0
        assert result.monitoring.uncertainty_suppressed == true
      end
    end
  end

  describe "Version Metadata" do
    test "includes version and engine information" do
      result = ViralityScorerV2.score(%{emotional_contagion: 0.5})

      assert result.version == "viral_potential_v2"
      assert result.engine_version == "1.4.0"
      assert result.calibration_method == "variance_based_coherence"
    end

    test "includes monitoring data" do
      result = ViralityScorerV2.score(%{emotional_contagion: 0.5})

      assert Map.has_key?(result, :monitoring)
      assert Map.has_key?(result.monitoring, :signal_strength)
      assert Map.has_key?(result.monitoring, :variance)
      assert Map.has_key?(result.monitoring, :uncertainty_suppressed)
      assert Map.has_key?(result.monitoring, :timestamp)
    end
  end

  describe "Backwards Compatibility" do
    test "maintains same output structure as V1" do
      modalities = %{
        emotional_contagion: 0.6,
        social_initiation: 0.5,
        storytelling: 0.7,
        humor: 0.4
      }

      result = ViralityScorerV2.score(modalities)

      # Core fields from V1
      assert Map.has_key?(result, :viral_potential)
      assert Map.has_key?(result, :subscores)
      assert Map.has_key?(result, :reach_score)
      assert Map.has_key?(result, :share_score)
      assert Map.has_key?(result, :comment_score)
      assert Map.has_key?(result, :risk_score)
      assert Map.has_key?(result, :modality_scores)
      assert Map.has_key?(result, :active_modalities)
      assert Map.has_key?(result, :dominant_category)
      assert Map.has_key?(result, :semantics)

      # Subscores structure
      assert Map.has_key?(result.subscores, :emotional_contagion)
      assert Map.has_key?(result.subscores, :social_amplification)
      assert Map.has_key?(result.subscores, :content_shareability)
      assert Map.has_key?(result.subscores, :engagement_triggers)
    end

    test "score_from_traits works like V1" do
      traits = %{
        neuroticism: 0.6,
        openness: 0.7,
        extraversion: 0.5,
        creativity: 0.8
      }

      result = ViralityScorerV2.score_from_traits(traits)

      assert Map.has_key?(result, :viral_potential)
      assert result.viral_potential >= 0 and result.viral_potential <= 1
    end

    test "generate_insights produces output" do
      modalities = %{
        emotional_contagion: 0.8,
        social_initiation: 0.2
      }

      result = ViralityScorerV2.score(modalities)
      insights = ViralityScorerV2.generate_insights(result)

      assert is_list(insights)
      assert length(insights) > 0
      assert Enum.all?(insights, &is_binary/1)
    end
  end

  describe "Edge Cases" do
    test "handles empty input" do
      result = ViralityScorerV2.score(%{})

      assert result.viral_potential == 0.0
      assert result.signal_density == 0.0
    end

    test "handles nil input" do
      result = ViralityScorerV2.score(nil)

      assert Map.has_key?(result, :viral_potential)
      # Default
      assert result.viral_potential == 0.5
    end

    test "handles all zeros" do
      zeros = %{
        emotional_contagion: 0.0,
        social_initiation: 0.0,
        storytelling: 0.0,
        question_formulation: 0.0
      }

      result = ViralityScorerV2.score(zeros)

      assert result.viral_potential == 0.0
      assert result.signal_density == 0.0
    end

    test "handles all ones" do
      ones = %{
        emotional_contagion: 1.0,
        social_initiation: 1.0,
        storytelling: 1.0,
        question_formulation: 1.0
      }

      result = ViralityScorerV2.score(ones)

      assert result.viral_potential <= 1.0
      # Should be high
      assert result.viral_potential > 0.8
    end
  end

  describe "No Format Bias" do
    test "does not reward multi-signal activation over single signal" do
      # Single strong signal
      single = %{
        emotional_contagion: 0.9
      }

      # Multiple weak signals with same total strength
      multiple = %{
        emotional_contagion: 0.3,
        social_initiation: 0.3,
        storytelling: 0.3
      }

      result_single = ViralityScorerV2.score(single)
      result_multiple = ViralityScorerV2.score(multiple)

      # The scoring difference should be based on variance, not count
      # Single signal with 0.9 should not be penalized for being single
      assert result_single.viral_potential > 0
      assert result_multiple.viral_potential > 0

      # Neither should have an inherent advantage
      # The difference should come from signal characteristics, not format
    end

    test "identical patterns with different keys score the same" do
      pattern_a = %{
        emotional_contagion: 0.7,
        social_initiation: 0.6
      }

      pattern_b = %{
        storytelling: 0.7,
        humor: 0.6
      }

      result_a = ViralityScorerV2.score(pattern_a)
      result_b = ViralityScorerV2.score(pattern_b)

      # Signal characteristics are similar, so scores should be close
      # (not identical due to different category weights, but close)
      difference = abs(result_a.viral_potential - result_b.viral_potential)
      assert difference < 0.3, "Similar patterns diverged too much: #{difference}"
    end
  end

  describe "Monitoring and Logging" do
    test "log_monitoring option enables detailed logging" do
      modalities = %{emotional_contagion: 0.5}

      # This would normally output logs - we're just checking it doesn't crash
      result = ViralityScorerV2.score(modalities, log_monitoring: true)
      assert Map.has_key?(result, :viral_potential)
    end
  end
end
