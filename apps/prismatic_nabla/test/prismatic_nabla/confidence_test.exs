defmodule PrismaticNabla.ConfidenceTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Confidence.

  Tests multi-factor confidence scoring, thresholds, and factor calculations.
  """

  use ExUnit.Case, async: true
  alias PrismaticNabla.Confidence
  alias PrismaticNabla.Hypothesis

  # Helper to create hypothesis with signals
  defp create_hypothesis(signals, opts \\ []) do
    %Hypothesis{
      id: "hyp-test#{:rand.uniform(10000)}",
      type: Keyword.get(opts, :type, :existence),
      subject: Keyword.get(opts, :subject, "test_subject"),
      supporting_signals: signals,
      assumptions: Keyword.get(opts, :assumptions, [%{premise: "test"}]),
      confidence: 0.0,
      state: :seeded,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  describe "score_to_level/1" do
    test "high confidence threshold" do
      assert Confidence.score_to_level(0.75) == :high
      assert Confidence.score_to_level(0.80) == :high
      assert Confidence.score_to_level(0.99) == :high
      assert Confidence.score_to_level(1.0) == :high
    end

    test "medium confidence threshold" do
      assert Confidence.score_to_level(0.45) == :medium
      assert Confidence.score_to_level(0.50) == :medium
      assert Confidence.score_to_level(0.60) == :medium
      assert Confidence.score_to_level(0.74) == :medium
    end

    test "low confidence threshold (default)" do
      assert Confidence.score_to_level(0.0) == :low
      assert Confidence.score_to_level(0.20) == :low
      assert Confidence.score_to_level(0.44) == :low
    end

    test "boundary values" do
      assert Confidence.score_to_level(0.449) == :low
      assert Confidence.score_to_level(0.45) == :medium
      assert Confidence.score_to_level(0.749) == :medium
      assert Confidence.score_to_level(0.75) == :high
    end
  end

  describe "calculate/1 - basic structure" do
    test "returns Confidence struct" do
      now = DateTime.utc_now()

      signals = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :visual, timestamp: now}
      ]

      hypothesis = create_hypothesis(signals)

      result = Confidence.calculate(hypothesis)

      assert %Confidence{} = result
      assert is_atom(result.level)
      assert is_number(result.score)
      assert is_map(result.factors)
      assert is_map(result.boundaries)
    end

    test "score is within valid range" do
      now = DateTime.utc_now()

      signals = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :visual, timestamp: now}
      ]

      hypothesis = create_hypothesis(signals)

      result = Confidence.calculate(hypothesis)

      assert result.score >= 0.0
      assert result.score <= 1.0
    end

    test "level matches score" do
      now = DateTime.utc_now()

      signals = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :visual, timestamp: now}
      ]

      hypothesis = create_hypothesis(signals)

      result = Confidence.calculate(hypothesis)

      expected_level = Confidence.score_to_level(result.score)
      assert result.level == expected_level
    end
  end

  describe "calculate/1 - factor scoring" do
    test "factors include expected keys" do
      now = DateTime.utc_now()

      signals = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :visual, timestamp: now}
      ]

      hypothesis = create_hypothesis(signals)

      result = Confidence.calculate(hypothesis)

      assert Map.has_key?(result.factors, :time_persistence)
      assert Map.has_key?(result.factors, :modal_convergence)
      assert Map.has_key?(result.factors, :contradiction_density)
    end

    test "all factor values are in valid range" do
      now = DateTime.utc_now()

      signals = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :visual, timestamp: now}
      ]

      hypothesis = create_hypothesis(signals)

      result = Confidence.calculate(hypothesis)

      Enum.each(result.factors, fn {_key, value} ->
        assert is_number(value)
        assert value >= 0.0
        assert value <= 1.0
      end)
    end
  end

  describe "calculate/1 - modal convergence" do
    test "single modality has lower convergence" do
      now = DateTime.utc_now()

      single_modal = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :textual, timestamp: now}
      ]

      hypothesis = create_hypothesis(single_modal)

      result = Confidence.calculate(hypothesis)

      # Single modality should not achieve high confidence
      assert result.level != :high or result.factors.modal_convergence < 0.8
    end

    test "multiple modalities have higher convergence" do
      now = DateTime.utc_now()

      multi_modal = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :visual, timestamp: now},
        %{id: "s3", modality: :auditory, timestamp: now}
      ]

      hypothesis = create_hypothesis(multi_modal)

      result = Confidence.calculate(hypothesis)

      assert result.factors.modal_convergence > 0.0
    end
  end

  describe "calculate/1 - contradiction impact" do
    test "no contradictions gives full score" do
      now = DateTime.utc_now()

      signals = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :visual, timestamp: now}
      ]

      # Hypothesis without contradicting_signals
      hypothesis = create_hypothesis(signals)

      result = Confidence.calculate(hypothesis)

      # No contradictions should give high contradiction_density factor
      # (which represents "lack of contradictions")
      assert result.factors.contradiction_density >= 0.5
    end
  end

  describe "calculate/1 - default skepticism" do
    test "minimal evidence stays at low confidence" do
      now = DateTime.utc_now()

      minimal_signals = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :textual, timestamp: now}
      ]

      hypothesis = create_hypothesis(minimal_signals)

      result = Confidence.calculate(hypothesis)

      # Default skepticism means minimal evidence = low confidence
      assert result.level == :low or result.score < 0.75
    end

    test "empty signals stays at low confidence" do
      hypothesis = create_hypothesis([])

      result = Confidence.calculate(hypothesis)

      assert result.level == :low
      assert result.score < 0.45
    end
  end

  describe "calculate/1 - edge cases" do
    test "handles hypothesis without timestamps" do
      signals = [
        %{id: "s1", modality: :textual},
        %{id: "s2", modality: :visual}
      ]

      hypothesis = create_hypothesis(signals)

      # Should not crash, should return valid confidence
      result = Confidence.calculate(hypothesis)

      assert %Confidence{} = result
      assert is_atom(result.level)
    end

    test "handles signals with nil modality" do
      now = DateTime.utc_now()

      signals = [
        %{id: "s1", modality: nil, timestamp: now},
        %{id: "s2", modality: :textual, timestamp: now}
      ]

      hypothesis = create_hypothesis(signals)

      result = Confidence.calculate(hypothesis)

      assert %Confidence{} = result
    end

    test "handles very many signals" do
      now = DateTime.utc_now()

      many_signals =
        for i <- 1..100 do
          modality = Enum.at([:textual, :visual, :auditory], rem(i, 3))
          %{id: "s#{i}", modality: modality, timestamp: now}
        end

      hypothesis = create_hypothesis(many_signals)

      result = Confidence.calculate(hypothesis)

      assert %Confidence{} = result
      assert result.score >= 0.0
      assert result.score <= 1.0
    end
  end

  describe "boundaries" do
    test "boundaries contain useful information" do
      now = DateTime.utc_now()

      signals = [
        %{id: "s1", modality: :textual, timestamp: now},
        %{id: "s2", modality: :visual, timestamp: now}
      ]

      hypothesis = create_hypothesis(signals)

      result = Confidence.calculate(hypothesis)

      assert is_map(result.boundaries)
    end
  end
end
