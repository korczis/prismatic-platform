defmodule AppAiMetacognitive.BiasDetectionTest do
  use ExUnit.Case, async: true

  alias AppAiMetacognitive.BiasDetection

  @high_confidence_trace %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.95, evidence: ["src1"]},
      %{id: "s2", type: :observation, confidence: 0.92, evidence: ["src2"]},
      %{id: "s3", type: :inference, confidence: 0.93, evidence: ["s1"], depends_on: ["s1"]},
      %{id: "s4", type: :inference, confidence: 0.91, evidence: ["s2"], depends_on: ["s2"]}
    ],
    context: %{domain: :classification},
    metadata: %{}
  }

  @balanced_trace %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.5, evidence: ["a", "b"]},
      %{id: "s2", type: :hypothesis, confidence: 0.6, evidence: ["s1", "c"], depends_on: ["s1"]},
      %{id: "s3", type: :analogy, confidence: 0.55, evidence: ["s2", "d"], depends_on: ["s2"]},
      %{
        id: "s4",
        type: :conclusion,
        confidence: 0.65,
        evidence: ["s3", "e", "f"],
        depends_on: ["s3"]
      }
    ],
    context: %{},
    metadata: %{}
  }

  describe "detect/1" do
    test "detects confirmation bias in high-confidence trace" do
      assert {:ok, biases} = BiasDetection.detect(@high_confidence_trace)
      confirmation = Enum.find(biases, fn b -> b.type == :confirmation_bias end)
      assert confirmation != nil
      assert confirmation.confidence > 0.0
    end

    test "returns empty for balanced trace" do
      assert {:ok, biases} = BiasDetection.detect(@balanced_trace)
      confirmation = Enum.find(biases, fn b -> b.type == :confirmation_bias end)
      assert confirmation == nil
    end

    test "detects overconfidence bias" do
      assert {:ok, biases} = BiasDetection.detect(@high_confidence_trace)
      overconfidence = Enum.find(biases, fn b -> b.type == :overconfidence_bias end)
      assert overconfidence != nil
    end

    test "each bias has required fields" do
      assert {:ok, biases} = BiasDetection.detect(@high_confidence_trace)

      for bias <- biases do
        assert Map.has_key?(bias, :type)
        assert Map.has_key?(bias, :confidence)
        assert Map.has_key?(bias, :severity_weight)
        assert Map.has_key?(bias, :description)
      end
    end

    test "biases are sorted by confidence descending" do
      assert {:ok, biases} = BiasDetection.detect(@high_confidence_trace)

      if length(biases) > 1 do
        confidences = Enum.map(biases, & &1.confidence)
        assert confidences == Enum.sort(confidences, :desc)
      end
    end

    test "returns empty for invalid input" do
      assert {:ok, []} = BiasDetection.detect("not a trace")
    end

    test "handles empty steps" do
      assert {:ok, []} = BiasDetection.detect(%{steps: []})
    end

    test "detects framing bias with uniform step types" do
      uniform_trace = %{
        steps: [
          %{id: "s1", type: :inference, confidence: 0.7, evidence: ["a"]},
          %{id: "s2", type: :inference, confidence: 0.6, evidence: ["b"]},
          %{id: "s3", type: :inference, confidence: 0.65, evidence: ["c"]}
        ],
        context: %{},
        metadata: %{}
      }

      assert {:ok, biases} = BiasDetection.detect(uniform_trace)
      framing = Enum.find(biases, fn b -> b.type == :framing_bias end)
      assert framing != nil
    end
  end

  describe "known_biases/0" do
    test "returns all 8 known biases" do
      biases = BiasDetection.known_biases()
      assert length(biases) == 8
      assert :confirmation_bias in biases
      assert :availability_bias in biases
      assert :anchoring_bias in biases
      assert :framing_bias in biases
      assert :hindsight_bias in biases
      assert :overconfidence_bias in biases
      assert :recency_bias in biases
      assert :survivorship_bias in biases
    end
  end

  describe "severity/1" do
    test "returns 0.0 for empty list" do
      assert BiasDetection.severity([]) == 0.0
    end

    test "computes severity from bias list" do
      biases = [
        %{type: :confirmation_bias, confidence: 0.8, severity_weight: 0.9},
        %{type: :anchoring_bias, confidence: 0.6, severity_weight: 0.7}
      ]

      severity = BiasDetection.severity(biases)
      assert severity > 0.0
      assert severity <= 1.0
    end

    test "severity is bounded at 1.0" do
      biases = [
        %{confidence: 1.0, severity_weight: 1.0},
        %{confidence: 1.0, severity_weight: 1.0},
        %{confidence: 1.0, severity_weight: 1.0}
      ]

      assert BiasDetection.severity(biases) <= 1.0
    end
  end

  describe "mitigate/1" do
    test "provides strategies for detected biases" do
      biases = [
        %{type: :confirmation_bias, confidence: 0.8},
        %{type: :overconfidence_bias, confidence: 0.7}
      ]

      assert {:ok, strategies} = BiasDetection.mitigate(biases)
      assert length(strategies) == 2

      for strategy <- strategies do
        assert Map.has_key?(strategy, :bias_type)
        assert Map.has_key?(strategy, :strategy)
        assert Map.has_key?(strategy, :description)
        assert Map.has_key?(strategy, :effectiveness)
        assert is_number(strategy.effectiveness)
      end
    end

    test "handles empty bias list" do
      assert {:ok, []} = BiasDetection.mitigate([])
    end

    test "provides specific strategy for confirmation bias" do
      biases = [%{type: :confirmation_bias, confidence: 0.8}]
      assert {:ok, [strategy]} = BiasDetection.mitigate(biases)
      assert strategy.strategy == :seek_disconfirming_evidence
    end

    test "provides specific strategy for overconfidence" do
      biases = [%{type: :overconfidence_bias, confidence: 0.7}]
      assert {:ok, [strategy]} = BiasDetection.mitigate(biases)
      assert strategy.strategy == :calibration_training
    end
  end
end
