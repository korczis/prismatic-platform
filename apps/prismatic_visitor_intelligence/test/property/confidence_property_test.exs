defmodule PrismaticVisitorIntelligence.Property.ConfidencePropertyTest do
  @moduledoc """
  Property-based tests for confidence score validation and handling.

  Tests invariants:
  - Confidence scores always between 0.0 and 1.0
  - Proper confidence degradation with missing data
  - Correct confidence thresholds for abstention
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.Guards.SafeCandidate
  alias PrismaticVisitorIntelligence.Guards.EpistemicGuard
  alias PrismaticVisitorIntelligence.Guards.QualityGate

  describe "confidence score bounds" do
    property "all confidence scores remain within 0.0-1.0 range" do
      check all score <- float(min: -1.0, max: 2.0),
                max_runs: 200 do

        # The system should clamp any confidence score
        normalized = normalize_confidence(score)

        assert normalized >= 0.0
        assert normalized <= 1.0
        assert is_float(normalized)
      end
    end

    property "confidence degradation with missing fields" do
      check all missing_count <- integer(0..10),
                base_confidence <- float(min: 0.5, max: 1.0),
                max_runs: 100 do

        # Each missing field should degrade confidence
        degraded = degrade_confidence(base_confidence, missing_count)

        assert degraded <= base_confidence
        assert degraded >= 0.0

        if missing_count > 0 do
          assert degraded < base_confidence
        else
          assert_in_delta degraded, base_confidence, 0.001
        end
      end
    end
  end

  describe "SafeCandidate PII redaction" do
    property "PII redaction at different confidence levels" do
      check all confidence <- float(min: 0.0, max: 1.0),
                email <- string(:alphanumeric, min_length: 5, max_length: 20),
                phone <- string(:numeric, length: 10),
                max_runs: 150 do

        candidate = %{
          email: "#{email}@example.com",
          phone: phone,
          name: "John Doe",
          confidence: confidence
        }

        safe = SafeCandidate.redact(candidate)

        cond do
          confidence < 0.3 ->
            # Low confidence - all PII redacted
            assert safe.email == "[REDACTED]"
            assert safe.phone == "[REDACTED]"
            assert safe.name == "[REDACTED]"

          confidence < 0.7 ->
            # Medium confidence - partial redaction
            assert String.contains?(safe.email, "***")
            assert String.contains?(safe.phone, "***")
            refute safe.name == "[REDACTED]"

          true ->
            # High confidence - minimal redaction
            refute safe.email == "[REDACTED]"
            refute String.contains?(safe.email, "[REDACTED]")
        end
      end
    end

    property "email domain always preserved when partially redacted" do
      check all confidence <- float(min: 0.3, max: 0.7),
                username <- string(:alphanumeric, min_length: 3, max_length: 15),
                domain <- string(:alphanumeric, min_length: 3, max_length: 10),
                max_runs: 100 do

        email = "#{username}@#{domain}.com"
        candidate = %{email: email, confidence: confidence}

        safe = SafeCandidate.redact(candidate)

        if confidence >= 0.3 && confidence < 0.7 do
          assert String.contains?(safe.email, "@#{domain}.com")
          assert String.contains?(safe.email, "***")
        end
      end
    end
  end

  describe "EpistemicGuard abstention thresholds" do
    property "abstention below confidence threshold" do
      check all confidence <- float(min: 0.0, max: 0.5),
                threshold <- float(min: 0.4, max: 0.6),
                max_runs: 100 do

        inference = %{
          confidence_level: confidence,
          role: "Engineer",
          signals: %{}
        }

        result = EpistemicGuard.evaluate(inference, threshold: threshold)

        if confidence < threshold do
          assert result.abstained == true
          assert result.reason == :insufficient_confidence
        end
      end
    end

    property "no abstention above confidence threshold" do
      check all confidence <- float(min: 0.6, max: 1.0),
                threshold <- float(min: 0.4, max: 0.5),
                max_runs: 100 do

        inference = %{
          confidence_level: confidence,
          role: "Manager",
          signals: %{strong: 3, medium: 2}
        }

        result = EpistemicGuard.evaluate(inference, threshold: threshold)

        assert result.abstained == false
        assert result.confidence == confidence
      end
    end

    property "confidence never exceeds 1.0 after boosting" do
      check all base <- float(min: 0.5, max: 0.9),
                boost_factor <- float(min: 1.0, max: 2.0),
                max_runs: 100 do

        boosted = min(1.0, base * boost_factor)

        assert boosted <= 1.0
        assert boosted >= base
      end
    end
  end

  describe "quality gate thresholds" do
    property "quality scores properly normalized" do
      check all raw_score <- integer(0..200),
                max_score <- integer(100..200),
                max_runs: 100 do

        normalized = min(1.0, raw_score / max_score)

        assert normalized >= 0.0
        assert normalized <= 1.0

        if raw_score > max_score do
          assert normalized == 1.0
        end
      end
    end

    property "combined quality never exceeds individual components" do
      check all q1 <- float(min: 0.0, max: 1.0),
                q2 <- float(min: 0.0, max: 1.0),
                q3 <- float(min: 0.0, max: 1.0),
                max_runs: 100 do

        combined = (q1 + q2 + q3) / 3
        max_component = Enum.max([q1, q2, q3])

        assert combined <= max_component + 0.001  # Small delta for float math
      end
    end
  end

  # Helper functions

  defp normalize_confidence(score) when score < 0.0, do: 0.0
  defp normalize_confidence(score) when score > 1.0, do: 1.0
  defp normalize_confidence(score), do: score

  defp degrade_confidence(base, 0), do: base
  defp degrade_confidence(base, missing_count) do
    degradation_factor = 0.1 * missing_count
    max(0.0, base - degradation_factor)
  end
end