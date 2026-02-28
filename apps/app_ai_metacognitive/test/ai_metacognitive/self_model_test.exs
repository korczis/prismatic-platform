defmodule AppAiMetacognitive.SelfModelTest do
  use ExUnit.Case, async: true

  alias AppAiMetacognitive.SelfModel

  @trace_with_strengths %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.9, evidence: ["src1", "src2"]},
      %{id: "s2", type: :observation, confidence: 0.85, evidence: ["src3", "src4"]},
      %{
        id: "s3",
        type: :inference,
        confidence: 0.8,
        evidence: ["s1", "s2"],
        depends_on: ["s1", "s2"]
      },
      %{id: "s4", type: :conclusion, confidence: 0.85, evidence: ["s3"], depends_on: ["s3"]}
    ],
    context: %{domain: :classification},
    metadata: %{}
  }

  @trace_with_weaknesses %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.3, evidence: []},
      %{id: "s2", type: :inference, confidence: 0.4, evidence: []},
      %{id: "s3", type: :inference, confidence: 0.35, evidence: []}
    ],
    context: %{domain: :unknown},
    metadata: %{}
  }

  describe "build/1" do
    test "builds model from traces with strengths" do
      assert {:ok, model} = SelfModel.build([@trace_with_strengths])
      assert :pattern_recognition in model.strengths
      assert :evidence_gathering in model.strengths
      assert :deductive_reasoning in model.strengths
      assert is_number(model.awareness_score)
      assert model.awareness_score > 0.0
    end

    test "builds model from traces with weaknesses" do
      assert {:ok, model} = SelfModel.build([@trace_with_weaknesses])
      assert :evidence_insufficiency in model.weaknesses
      assert :low_confidence_reasoning in model.weaknesses
    end

    test "builds model from multiple traces" do
      assert {:ok, model} = SelfModel.build([@trace_with_strengths, @trace_with_weaknesses])
      assert length(model.strengths) > 0
      assert length(model.weaknesses) > 0
    end

    test "builds empty model from empty list" do
      assert {:ok, model} = SelfModel.build([])
      assert model.strengths == []
      assert :insufficient_data in model.weaknesses
      assert model.awareness_score == 0.0
    end

    test "builds model with calibration data" do
      assert {:ok, model} = SelfModel.build([@trace_with_strengths])
      assert is_map(model.calibration)
      assert Map.has_key?(model.calibration, :predicted)
      assert Map.has_key?(model.calibration, :actual)
    end

    test "builds model with patterns" do
      assert {:ok, model} = SelfModel.build([@trace_with_strengths])
      assert is_list(model.patterns)
      assert :sequential in model.patterns
      assert :evidence_based in model.patterns
    end

    test "builds model with bias detection" do
      assert {:ok, model} = SelfModel.build([@trace_with_strengths])
      assert is_list(model.biases_detected)
    end

    test "includes timestamp" do
      assert {:ok, model} = SelfModel.build([@trace_with_strengths])
      assert %DateTime{} = model.updated_at
    end

    test "handles non-list input" do
      assert {:ok, model} = SelfModel.build(:invalid)
      assert model.awareness_score == 0.0
    end
  end

  describe "update/2" do
    test "updates model with new trace" do
      {:ok, model} = SelfModel.build([@trace_with_strengths])
      {:ok, updated} = SelfModel.update(model, @trace_with_weaknesses)

      assert length(updated.strengths) >= length(model.strengths)
      assert length(updated.weaknesses) >= length(model.weaknesses)
    end

    test "preserves existing data on invalid trace" do
      {:ok, model} = SelfModel.build([@trace_with_strengths])
      {:ok, updated} = SelfModel.update(model, :invalid)
      assert updated == model
    end

    test "updates timestamp" do
      {:ok, model} = SelfModel.build([@trace_with_strengths])
      Process.sleep(1)
      {:ok, updated} = SelfModel.update(model, @trace_with_weaknesses)
      assert DateTime.compare(updated.updated_at, model.updated_at) in [:gt, :eq]
    end
  end

  describe "query/2" do
    test "identifies a strength" do
      {:ok, model} = SelfModel.build([@trace_with_strengths])
      {:ok, result} = SelfModel.query(model, :pattern_recognition)
      assert result.classification == :strength
      assert result.in_strengths == true
    end

    test "identifies a weakness" do
      {:ok, model} = SelfModel.build([@trace_with_weaknesses])
      {:ok, result} = SelfModel.query(model, :evidence_insufficiency)
      assert result.classification == :weakness
      assert result.in_weaknesses == true
    end

    test "identifies neutral capability" do
      {:ok, model} = SelfModel.build([@trace_with_strengths])
      {:ok, result} = SelfModel.query(model, :quantum_computing)
      assert result.classification == :neutral
      assert result.in_strengths == false
      assert result.in_weaknesses == false
    end
  end

  describe "strengths/1" do
    test "returns strengths list" do
      {:ok, model} = SelfModel.build([@trace_with_strengths])
      result = SelfModel.strengths(model)
      assert is_list(result)
      assert length(result) > 0
    end
  end

  describe "weaknesses/1" do
    test "returns weaknesses list" do
      {:ok, model} = SelfModel.build([@trace_with_weaknesses])
      result = SelfModel.weaknesses(model)
      assert is_list(result)
      assert length(result) > 0
    end
  end

  describe "awareness_score/1" do
    test "returns score between 0 and 1" do
      {:ok, model} = SelfModel.build([@trace_with_strengths])
      score = SelfModel.awareness_score(model)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "returns 0 for empty model" do
      {:ok, model} = SelfModel.build([])
      assert SelfModel.awareness_score(model) == 0.0
    end

    test "higher awareness with more identified patterns and weaknesses" do
      {:ok, strong_model} = SelfModel.build([@trace_with_strengths])
      {:ok, combined_model} = SelfModel.build([@trace_with_strengths, @trace_with_weaknesses])

      # Combined model should have higher awareness due to more patterns and weaknesses
      assert SelfModel.awareness_score(combined_model) >= SelfModel.awareness_score(strong_model)
    end
  end
end
