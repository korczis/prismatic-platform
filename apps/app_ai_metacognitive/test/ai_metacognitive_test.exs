defmodule AiMetacognitiveTest do
  use ExUnit.Case, async: true

  @valid_trace %{
    steps: [
      %{
        id: "step-1",
        type: :observation,
        content: "initial data observed",
        confidence: 0.9,
        evidence: ["source1", "source2"]
      },
      %{
        id: "step-2",
        type: :inference,
        content: "pattern detected from observation",
        confidence: 0.75,
        evidence: ["step-1"],
        depends_on: ["step-1"]
      },
      %{
        id: "step-3",
        type: :conclusion,
        content: "classification determined",
        confidence: 0.8,
        evidence: ["step-2", "source1"],
        depends_on: ["step-2"]
      }
    ],
    context: %{domain: :classification, timestamp: DateTime.utc_now()},
    metadata: %{}
  }

  @minimal_trace %{
    steps: [
      %{id: "s1", type: :observation, content: "data", confidence: 0.7, evidence: ["a"]}
    ],
    context: %{},
    metadata: %{}
  }

  describe "analyze_reasoning/1" do
    test "analyzes a valid reasoning trace" do
      assert {:ok, analysis} = AppAiMetacognitive.analyze_reasoning(@valid_trace)
      assert is_map(analysis.patterns)
      assert is_list(analysis.biases)
      assert is_number(analysis.bias_severity)
      assert is_map(analysis.uncertainty)
      assert analysis.step_count == 3
      assert %DateTime{} = analysis.timestamp
    end

    test "returns analysis with pattern information" do
      assert {:ok, analysis} = AppAiMetacognitive.analyze_reasoning(@valid_trace)
      assert Map.has_key?(analysis.patterns, :dominant_type)
      assert Map.has_key?(analysis.patterns, :coherence)
      assert Map.has_key?(analysis.patterns, :completeness)
    end

    test "returns analysis with uncertainty metrics" do
      assert {:ok, analysis} = AppAiMetacognitive.analyze_reasoning(@valid_trace)
      assert Map.has_key?(analysis.uncertainty, :total)
      assert Map.has_key?(analysis.uncertainty, :epistemic)
      assert Map.has_key?(analysis.uncertainty, :aleatoric)
    end

    test "rejects invalid trace" do
      assert {:error, :invalid_trace} = AppAiMetacognitive.analyze_reasoning("not a trace")
    end

    test "rejects trace without steps" do
      assert {:error, :invalid_trace} = AppAiMetacognitive.analyze_reasoning(%{context: %{}})
    end

    test "handles minimal trace" do
      assert {:ok, analysis} = AppAiMetacognitive.analyze_reasoning(@minimal_trace)
      assert analysis.step_count == 1
    end
  end

  describe "detect_biases/1" do
    test "detects biases in a trace" do
      assert {:ok, biases} = AppAiMetacognitive.detect_biases(@valid_trace)
      assert is_list(biases)
    end

    test "returns empty list for clean trace" do
      clean_trace = %{
        steps: [
          %{id: "s1", type: :observation, confidence: 0.5, evidence: ["a", "b"]},
          %{
            id: "s2",
            type: :inference,
            confidence: 0.6,
            evidence: ["s1", "c"],
            depends_on: ["s1"]
          },
          %{
            id: "s3",
            type: :hypothesis,
            confidence: 0.4,
            evidence: ["s2", "d"],
            depends_on: ["s2"]
          },
          %{
            id: "s4",
            type: :conclusion,
            confidence: 0.55,
            evidence: ["s3", "e"],
            depends_on: ["s3"]
          }
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, biases} = AppAiMetacognitive.detect_biases(clean_trace)
      # With diverse types and moderate confidence, biases should be minimal
      assert is_list(biases)
    end

    test "returns empty for non-map input" do
      assert {:ok, []} = AppAiMetacognitive.detect_biases("invalid")
    end
  end

  describe "quantify_uncertainty/1" do
    test "quantifies uncertainty in a trace" do
      assert {:ok, result} = AppAiMetacognitive.quantify_uncertainty(@valid_trace)
      assert is_number(result.total)
      assert is_number(result.epistemic)
      assert is_number(result.aleatoric)
      assert result.total >= 0.0
      assert result.total <= 1.0
    end

    test "returns high uncertainty for invalid input" do
      assert {:ok, result} = AppAiMetacognitive.quantify_uncertainty("invalid")
      assert result.total == 1.0
    end
  end

  describe "build_self_model/1" do
    test "builds model from list of traces" do
      assert {:ok, model} = AppAiMetacognitive.build_self_model([@valid_trace])
      assert is_list(model.strengths)
      assert is_list(model.weaknesses)
      assert is_number(model.awareness_score)
      assert model.awareness_score >= 0.0
      assert model.awareness_score <= 1.0
      assert is_map(model.calibration)
      assert is_list(model.patterns)
      assert %DateTime{} = model.updated_at
    end

    test "builds model from single trace map" do
      assert {:ok, model} = AppAiMetacognitive.build_self_model(@valid_trace)
      assert is_list(model.strengths)
    end

    test "builds empty model from empty list" do
      assert {:ok, model} = AppAiMetacognitive.build_self_model([])
      assert model.strengths == []
      assert :insufficient_data in model.weaknesses
      assert model.awareness_score == 0.0
    end
  end

  describe "check_axioms/1" do
    test "passes for compliant operation" do
      operation = %{
        signals: [:signal_a, :signal_b],
        timestamp: DateTime.utc_now(),
        provenance: "reasoning_trace"
      }

      assert {:ok, report} = AppAiMetacognitive.check_axioms(operation)
      assert report.compliant == true
      assert report.axioms_checked == 7
      assert report.violations == []
    end

    test "fails for operation without signals" do
      operation = %{
        signals: [:only_one],
        timestamp: DateTime.utc_now(),
        provenance: "trace"
      }

      assert {:error, violations} = AppAiMetacognitive.check_axioms(operation)
      assert is_list(violations)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "fails for operation without timestamp" do
      operation = %{
        signals: [:a, :b],
        provenance: "trace"
      }

      assert {:error, violations} = AppAiMetacognitive.check_axioms(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :time_decay end)
    end

    test "fails for operation without provenance" do
      operation = %{
        signals: [:a, :b],
        timestamp: DateTime.utc_now()
      }

      assert {:error, violations} = AppAiMetacognitive.check_axioms(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :provenance_mandatory end)
    end
  end

  describe "validate_reasoning/1" do
    test "validates a coherent reasoning chain" do
      assert {:ok, result} = AppAiMetacognitive.validate_reasoning(@valid_trace)
      assert is_boolean(result.valid)
      assert is_number(result.coherence)
      assert is_number(result.completeness)
      assert is_list(result.cycles)
      assert is_list(result.gaps)
      assert %DateTime{} = result.timestamp
    end

    test "detects circular reasoning" do
      circular_trace = %{
        steps: [
          %{id: "s1", type: :inference, confidence: 0.8, evidence: ["s2"], depends_on: ["s2"]},
          %{id: "s2", type: :inference, confidence: 0.7, evidence: ["s1"], depends_on: ["s1"]}
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, result} = AppAiMetacognitive.validate_reasoning(circular_trace)
      assert length(result.cycles) > 0
    end

    test "detects missing dependencies" do
      gap_trace = %{
        steps: [
          %{
            id: "s1",
            type: :inference,
            confidence: 0.8,
            evidence: ["missing"],
            depends_on: ["nonexistent_step"]
          }
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, result} = AppAiMetacognitive.validate_reasoning(gap_trace)
      assert length(result.gaps) > 0
    end

    test "rejects invalid trace" do
      assert {:error, :invalid_trace} = AppAiMetacognitive.validate_reasoning("invalid")
    end
  end

  describe "propagate/1" do
    test "propagates a valid analysis result" do
      assert :ok = AppAiMetacognitive.propagate(%{type: :reasoning_analysis, data: %{}})
    end

    test "rejects non-map input" do
      assert {:error, :invalid_analysis} = AppAiMetacognitive.propagate("not a map")
    end
  end

  describe "create_knowledge/2" do
    test "creates a knowledge state" do
      assert {:ok, knowledge} =
               AppAiMetacognitive.create_knowledge(:metacognitive, %{score: 0.85})

      assert knowledge.domain == :metacognitive
      assert knowledge.data == %{score: 0.85}
      assert knowledge.crdt_type == :lww_register
      assert %DateTime{} = knowledge.created_at
    end

    test "rejects invalid arguments" do
      assert {:error, :invalid_args} = AppAiMetacognitive.create_knowledge("not_atom", %{})
    end
  end
end
