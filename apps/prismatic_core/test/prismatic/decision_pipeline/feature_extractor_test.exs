defmodule Prismatic.DecisionPipeline.FeatureExtractorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.FeatureExtractor

  test "name/0 returns canonical atom" do
    assert FeatureExtractor.name() == :feature_extractor
  end

  describe "extract/1" do
    test "counts signals, evidence, and hypotheses" do
      normalized = %{
        signals: [%{}, %{}, %{}],
        evidence: [%{}],
        hypotheses: [%{}, %{}]
      }

      features = FeatureExtractor.extract(normalized)

      assert features.signal_count == 3
      assert features.evidence_count == 1
      assert features.hypothesis_count == 2
    end

    test "computes mean of signal strengths" do
      normalized = %{
        signals: [
          %{strength: 0.4},
          %{strength: 0.6},
          %{strength: 0.8}
        ]
      }

      features = FeatureExtractor.extract(normalized)
      assert_in_delta features.signal_strength_mean, 0.6, 0.001
    end

    test "ignores signals without numeric strength" do
      normalized = %{signals: [%{strength: "high"}, %{}]}
      features = FeatureExtractor.extract(normalized)
      assert features.signal_strength_mean == 0.0
    end

    test "computes polarity balance from direction flags" do
      normalized = %{
        signals: [
          %{direction: :supports},
          %{direction: :supports},
          %{direction: :refutes}
        ]
      }

      features = FeatureExtractor.extract(normalized)
      assert features.signal_polarity_balance == 1
    end

    test "flags has_priors? when priors map is non-empty" do
      assert %{has_priors?: false} = FeatureExtractor.extract(%{priors: %{}})
      assert %{has_priors?: true} = FeatureExtractor.extract(%{priors: %{h1: 0.5}})
    end

    test "passes domain through" do
      assert %{domain: :due_diligence} = FeatureExtractor.extract(%{domain: :due_diligence})
    end
  end

  describe "run/2" do
    test "writes to :features slot" do
      decision = %Decision{
        id: "test-id",
        input: %{},
        normalized: %{signals: [], evidence: [], hypotheses: []}
      }

      assert {:ok, %Decision{features: features}} = FeatureExtractor.run(decision, [])
      assert features.signal_count == 0
    end
  end
end
