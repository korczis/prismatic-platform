defmodule Prismatic.Epistemic.IgnoranceModelTest do
  @moduledoc """
  Tests for STEP 2: Ignorance Model.

  Verifies that the system correctly admits ignorance instead of
  manufacturing "supported" verdicts when it should be uncertain.
  """

  use ExUnit.Case, async: true
  alias Prismatic.Epistemic.{IgnoranceModel, State}

  describe "assess_ignorance/1" do
    test "detects insufficient evidence" do
      verdict_data = %{
        evidence: [%{type: "single_source", data: "weak"}],
        confidence: 0.7,
        sources: ["source1"]
      }

      assessment = IgnoranceModel.assess_ignorance(verdict_data)

      assert assessment.should_be_ignorant == true
      assert assessment.ignorance_type == :insufficient_evidence
      assert assessment.confidence_in_ignorance > 0.9
      assert String.contains?(assessment.reason, "Fewer than 2 evidence sources")
    end

    test "detects low confidence" do
      verdict_data = %{
        evidence: [%{type: "source1"}, %{type: "source2"}],
        confidence: 0.2,
        sources: ["source1", "source2"]
      }

      assessment = IgnoranceModel.assess_ignorance(verdict_data)

      assert assessment.should_be_ignorant == true
      assert assessment.ignorance_type == :low_confidence
      assert String.contains?(assessment.reason, "confidence below acceptable threshold")
    end

    test "detects contradictory evidence" do
      verdict_data = %{
        evidence: [
          %{type: :support, data: "positive"},
          %{type: :refute, data: "negative"}
        ],
        confidence: 0.8,
        sources: ["source1", "source2"]
      }

      assessment = IgnoranceModel.assess_ignorance(verdict_data)

      assert assessment.should_be_ignorant == true
      assert assessment.ignorance_type == :contradictory_evidence
      assert String.contains?(assessment.reason, "conflicting directions")
    end

    test "detects unreliable sources" do
      verdict_data = %{
        evidence: [%{type: "source1"}, %{type: "source2"}],
        confidence: 0.8,
        sources: ["unknown", "test", "mock"]
      }

      assessment = IgnoranceModel.assess_ignorance(verdict_data)

      assert assessment.should_be_ignorant == true
      assert assessment.ignorance_type == :source_unreliability
      assert String.contains?(assessment.reason, "unreliable")
    end

    test "allows proceeding with good evidence" do
      verdict_data = %{
        evidence: [
          %{type: "strong1", data: "good", timestamp: DateTime.utc_now()},
          %{type: "strong2", data: "good", timestamp: DateTime.utc_now()}
        ],
        confidence: 0.85,
        sources: ["reliable1", "reliable2"]
      }

      assessment = IgnoranceModel.assess_ignorance(verdict_data)

      assert assessment.should_be_ignorant == false
      assert assessment.ignorance_type == nil
      assert String.contains?(assessment.reason, "Sufficient evidence")
    end
  end

  describe "ignorance_aware_state/3" do
    test "maps insufficient evidence to :unknown" do
      assessment = %{should_be_ignorant: true, ignorance_type: :insufficient_evidence}

      state = IgnoranceModel.ignorance_aware_state(:accept, 0.9, assessment)

      assert state == :unknown
    end

    test "maps contradictory evidence to :contested" do
      assessment = %{should_be_ignorant: true, ignorance_type: :contradictory_evidence}

      state = IgnoranceModel.ignorance_aware_state(:accept, 0.8, assessment)

      assert state == :contested
    end

    test "maps unreliable sources to :compromised" do
      assessment = %{should_be_ignorant: true, ignorance_type: :source_unreliability}

      state = IgnoranceModel.ignorance_aware_state(:accept, 0.7, assessment)

      assert state == :compromised
    end

    test "uses normal mapping when ignorance not required" do
      assessment = %{should_be_ignorant: false, ignorance_type: nil}

      state = IgnoranceModel.ignorance_aware_state(:accept, 0.9, assessment)

      # Normal high-confidence accept mapping
      assert state == :supported
    end
  end

  describe "check_ignorance_override/3" do
    test "overrides to undecidable for insufficient evidence" do
      verdict_data = %{evidence: [], confidence: 0.8, sources: []}

      {should_override, new_decision, reason} =
        IgnoranceModel.check_ignorance_override(:accept, 0.8, verdict_data)

      assert should_override == true
      assert new_decision == :undecidable
      assert is_binary(reason)
    end

    test "overrides to escalate for contradictory evidence" do
      verdict_data = %{
        evidence: [%{type: :support}, %{type: :refute}],
        confidence: 0.8,
        sources: ["s1", "s2"]
      }

      {should_override, new_decision, _reason} =
        IgnoranceModel.check_ignorance_override(:accept, 0.8, verdict_data)

      assert should_override == true
      assert new_decision == :escalate
    end

    test "allows proceeding when no override needed" do
      verdict_data = %{
        evidence: [%{type: "good1"}, %{type: "good2"}],
        confidence: 0.85,
        sources: ["reliable1", "reliable2"]
      }

      {should_override, new_decision, reason} =
        IgnoranceModel.check_ignorance_override(:accept, 0.85, verdict_data)

      assert should_override == false
      assert new_decision == nil
      assert reason == nil
    end
  end

  describe "adjusted_confidence/2" do
    test "applies penalty when ignorance required" do
      assessment = %{
        should_be_ignorant: true,
        ignorance_type: :insufficient_evidence
      }

      adjusted = IgnoranceModel.adjusted_confidence(0.9, assessment)

      assert adjusted < 0.9
      # Capped at 0.5 when ignorant
      assert adjusted <= 0.5
    end

    test "preserves confidence when ignorance not required" do
      assessment = %{should_be_ignorant: false, ignorance_type: nil}

      adjusted = IgnoranceModel.adjusted_confidence(0.85, assessment)

      assert adjusted == 0.85
    end

    test "applies different penalties for different ignorance types" do
      assessment_insufficient = %{
        should_be_ignorant: true,
        ignorance_type: :insufficient_evidence
      }

      assessment_unreliable = %{should_be_ignorant: true, ignorance_type: :source_unreliability}

      adj1 = IgnoranceModel.adjusted_confidence(0.9, assessment_insufficient)
      adj2 = IgnoranceModel.adjusted_confidence(0.9, assessment_unreliable)

      # Source unreliability should have harsher penalty
      assert adj2 < adj1
    end
  end
end
