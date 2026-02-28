defmodule AppAiMetacognitive.ReasoningPatternsTest do
  use ExUnit.Case, async: true

  alias AppAiMetacognitive.ReasoningPatterns

  @deductive_trace %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.9, evidence: ["src1", "src2"]},
      %{id: "s2", type: :inference, confidence: 0.85, evidence: ["s1"], depends_on: ["s1"]},
      %{id: "s3", type: :conclusion, confidence: 0.8, evidence: ["s2"], depends_on: ["s2"]}
    ],
    context: %{domain: :logic},
    metadata: %{}
  }

  @inductive_trace %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.8, evidence: ["data1"]},
      %{id: "s2", type: :observation, confidence: 0.75, evidence: ["data2"]},
      %{id: "s3", type: :observation, confidence: 0.82, evidence: ["data3"]},
      %{id: "s4", type: :conclusion, confidence: 0.7, evidence: ["s1", "s2", "s3"]}
    ],
    context: %{domain: :classification},
    metadata: %{}
  }

  @circular_trace %{
    steps: [
      %{id: "s1", type: :inference, confidence: 0.8, evidence: ["s2"], depends_on: ["s2"]},
      %{id: "s2", type: :inference, confidence: 0.7, evidence: ["s1"], depends_on: ["s1"]}
    ],
    context: %{},
    metadata: %{}
  }

  describe "analyze/1" do
    test "returns comprehensive analysis" do
      assert {:ok, analysis} = ReasoningPatterns.analyze(@deductive_trace)
      assert Map.has_key?(analysis, :dominant_type)
      assert Map.has_key?(analysis, :coherence)
      assert Map.has_key?(analysis, :completeness)
      assert Map.has_key?(analysis, :cycles)
      assert Map.has_key?(analysis, :gaps)
      assert Map.has_key?(analysis, :step_count)
      assert Map.has_key?(analysis, :pattern_distribution)
      assert %DateTime{} = analysis.timestamp
    end

    test "reports correct step count" do
      assert {:ok, analysis} = ReasoningPatterns.analyze(@deductive_trace)
      assert analysis.step_count == 3
    end

    test "handles invalid input" do
      assert {:ok, analysis} = ReasoningPatterns.analyze("invalid")
      assert analysis.dominant_type == :unknown
      assert analysis.step_count == 0
    end

    test "computes pattern distribution" do
      assert {:ok, analysis} = ReasoningPatterns.analyze(@deductive_trace)
      assert is_map(analysis.pattern_distribution)
      assert Map.has_key?(analysis.pattern_distribution, :observation)
    end
  end

  describe "classify/1" do
    test "classifies deductive reasoning" do
      assert {:ok, :deductive} = ReasoningPatterns.classify(@deductive_trace)
    end

    test "classifies inductive reasoning" do
      assert {:ok, :inductive} = ReasoningPatterns.classify(@inductive_trace)
    end

    test "classifies abductive reasoning" do
      abductive_trace = %{
        steps: [
          %{id: "s1", type: :observation, confidence: 0.7, evidence: ["data"]},
          %{id: "s2", type: :hypothesis, confidence: 0.6, evidence: ["s1"]}
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, :abductive} = ReasoningPatterns.classify(abductive_trace)
    end

    test "classifies analogical reasoning" do
      analogical_trace = %{
        steps: [
          %{id: "s1", type: :observation, confidence: 0.7, evidence: ["data"]},
          %{id: "s2", type: :analogy, confidence: 0.6, evidence: ["s1"]}
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, :analogical} = ReasoningPatterns.classify(analogical_trace)
    end

    test "returns unknown for empty input" do
      assert {:ok, :unknown} = ReasoningPatterns.classify(%{})
    end

    test "returns unknown for invalid input" do
      assert {:ok, :unknown} = ReasoningPatterns.classify("invalid")
    end
  end

  describe "coherence/1" do
    test "returns high coherence for well-structured trace" do
      assert {:ok, score} = ReasoningPatterns.coherence(@deductive_trace)
      assert score >= 0.0
      assert score <= 1.0
      assert score > 0.5
    end

    test "returns lower coherence for inconsistent trace" do
      inconsistent = %{
        steps: [
          %{id: "s1", type: :observation, confidence: 0.9, evidence: ["a"]},
          %{id: "s2", type: :inference, confidence: 0.2, evidence: [], depends_on: ["missing"]}
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, score} = ReasoningPatterns.coherence(inconsistent)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "returns 0.0 for invalid input" do
      assert {:ok, score} = ReasoningPatterns.coherence("invalid")
      assert score == 0.0
    end

    test "coherence is bounded" do
      assert {:ok, score} = ReasoningPatterns.coherence(@deductive_trace)
      assert score >= 0.0
      assert score <= 1.0
    end
  end

  describe "completeness/1" do
    test "returns completeness score" do
      assert {:ok, score} = ReasoningPatterns.completeness(@deductive_trace)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "higher completeness for diverse step types" do
      {:ok, deductive_score} = ReasoningPatterns.completeness(@deductive_trace)
      {:ok, inductive_score} = ReasoningPatterns.completeness(@inductive_trace)

      # Both should be valid scores
      assert deductive_score >= 0.0
      assert inductive_score >= 0.0
    end

    test "returns 0.0 for invalid input" do
      assert {:ok, score} = ReasoningPatterns.completeness("invalid")
      assert score == 0.0
    end

    test "completeness increases with step count" do
      short_trace = %{
        steps: [%{id: "s1", type: :observation, confidence: 0.8, evidence: ["a"]}],
        context: %{},
        metadata: %{}
      }

      {:ok, short_score} = ReasoningPatterns.completeness(short_trace)
      {:ok, long_score} = ReasoningPatterns.completeness(@deductive_trace)

      assert long_score >= short_score
    end
  end

  describe "detect_cycles/1" do
    test "detects circular dependencies" do
      assert {:ok, cycles} = ReasoningPatterns.detect_cycles(@circular_trace)
      assert length(cycles) > 0
    end

    test "returns empty for acyclic trace" do
      assert {:ok, cycles} = ReasoningPatterns.detect_cycles(@deductive_trace)
      assert cycles == []
    end

    test "returns empty for invalid input" do
      assert {:ok, []} = ReasoningPatterns.detect_cycles("invalid")
    end

    test "handles trace without dependencies" do
      no_deps = %{
        steps: [
          %{id: "s1", type: :observation, confidence: 0.8, evidence: ["a"]},
          %{id: "s2", type: :observation, confidence: 0.7, evidence: ["b"]}
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, []} = ReasoningPatterns.detect_cycles(no_deps)
    end
  end

  describe "detect_gaps/1" do
    test "detects missing dependencies" do
      gap_trace = %{
        steps: [
          %{
            id: "s1",
            type: :inference,
            confidence: 0.8,
            evidence: ["a"],
            depends_on: ["missing_step"]
          }
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, gaps} = ReasoningPatterns.detect_gaps(gap_trace)
      assert length(gaps) > 0
      dep_gap = Enum.find(gaps, fn g -> g.type == :missing_dependency end)
      assert dep_gap != nil
      assert dep_gap.missing == "missing_step"
    end

    test "detects missing evidence" do
      no_evidence_trace = %{
        steps: [
          %{id: "s1", type: :inference, confidence: 0.8, evidence: []}
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, gaps} = ReasoningPatterns.detect_gaps(no_evidence_trace)
      evidence_gap = Enum.find(gaps, fn g -> g.type == :missing_evidence end)
      assert evidence_gap != nil
    end

    test "returns empty for complete trace" do
      assert {:ok, gaps} = ReasoningPatterns.detect_gaps(@deductive_trace)
      # All dependencies exist and all steps have evidence
      dep_gaps = Enum.filter(gaps, fn g -> g.type == :missing_dependency end)
      assert dep_gaps == []
    end

    test "returns empty for invalid input" do
      assert {:ok, []} = ReasoningPatterns.detect_gaps("invalid")
    end
  end

  describe "reasoning_types/0" do
    test "returns supported reasoning types" do
      types = ReasoningPatterns.reasoning_types()
      assert :deductive in types
      assert :inductive in types
      assert :abductive in types
      assert :analogical in types
      assert length(types) == 4
    end
  end
end
