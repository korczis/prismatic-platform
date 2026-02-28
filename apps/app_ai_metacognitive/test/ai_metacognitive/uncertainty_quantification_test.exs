defmodule AppAiMetacognitive.UncertaintyQuantificationTest do
  use ExUnit.Case, async: true

  alias AppAiMetacognitive.UncertaintyQuantification

  @high_confidence_trace %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.95, evidence: ["a", "b", "c"]},
      %{
        id: "s2",
        type: :inference,
        confidence: 0.9,
        evidence: ["s1", "d", "e"],
        depends_on: ["s1"]
      },
      %{id: "s3", type: :conclusion, confidence: 0.92, evidence: ["s2", "f"], depends_on: ["s2"]}
    ],
    context: %{domain: :classification},
    metadata: %{}
  }

  @low_confidence_trace %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.3, evidence: []},
      %{id: "s2", type: :inference, confidence: 0.2, evidence: [], depends_on: ["s1"]},
      %{id: "s3", type: :conclusion, confidence: 0.4, evidence: [], depends_on: ["s2"]}
    ],
    context: %{domain: :unknown},
    metadata: %{}
  }

  @mixed_trace %{
    steps: [
      %{id: "s1", type: :observation, confidence: 0.9, evidence: ["a", "b"]},
      %{id: "s2", type: :inference, confidence: 0.3, evidence: [], depends_on: ["s1"]}
    ],
    context: %{},
    metadata: %{}
  }

  describe "quantify/1" do
    test "returns total uncertainty for high-confidence trace" do
      assert {:ok, result} = UncertaintyQuantification.quantify(@high_confidence_trace)
      assert result.total >= 0.0
      assert result.total <= 1.0
      assert is_number(result.epistemic)
      assert is_number(result.aleatoric)
      assert is_list(result.sources)
      assert %DateTime{} = result.timestamp
    end

    test "returns higher uncertainty for low-confidence trace" do
      {:ok, high} = UncertaintyQuantification.quantify(@high_confidence_trace)
      {:ok, low} = UncertaintyQuantification.quantify(@low_confidence_trace)
      assert low.total > high.total
    end

    test "total is bounded between 0 and 1" do
      assert {:ok, result} = UncertaintyQuantification.quantify(@mixed_trace)
      assert result.total >= 0.0
      assert result.total <= 1.0
    end

    test "returns default for invalid input" do
      assert {:ok, result} = UncertaintyQuantification.quantify("invalid")
      assert result.total == 1.0
    end
  end

  describe "epistemic/1" do
    test "returns low epistemic uncertainty with good evidence" do
      {:ok, value} = UncertaintyQuantification.epistemic(@high_confidence_trace)
      assert value >= 0.0
      assert value <= 1.0
      assert value < 0.5
    end

    test "returns high epistemic uncertainty with poor evidence" do
      {:ok, value} = UncertaintyQuantification.epistemic(@low_confidence_trace)
      assert value >= 0.0
      assert value <= 1.0
      assert value > 0.5
    end

    test "returns default for invalid input" do
      {:ok, value} = UncertaintyQuantification.epistemic(:invalid)
      assert value == 0.5
    end

    test "epistemic uncertainty is bounded" do
      {:ok, value} = UncertaintyQuantification.epistemic(@mixed_trace)
      assert value >= 0.0
      assert value <= 1.0
    end
  end

  describe "aleatoric/1" do
    test "returns low aleatoric for consistent confidence" do
      {:ok, value} = UncertaintyQuantification.aleatoric(@high_confidence_trace)
      assert value >= 0.0
      assert value <= 1.0
    end

    test "returns higher aleatoric for inconsistent confidence" do
      {:ok, value} = UncertaintyQuantification.aleatoric(@mixed_trace)
      assert value >= 0.0
      assert value <= 1.0
    end

    test "returns default for invalid input" do
      {:ok, value} = UncertaintyQuantification.aleatoric(:invalid)
      assert value == 0.5
    end

    test "high variance leads to higher aleatoric uncertainty" do
      {:ok, consistent} = UncertaintyQuantification.aleatoric(@high_confidence_trace)
      {:ok, varied} = UncertaintyQuantification.aleatoric(@mixed_trace)
      assert varied >= consistent
    end
  end

  describe "calibrate/2" do
    test "calibrates predictions against actuals" do
      predictions = [
        %{predicted: 0.9, actual: 0.85},
        %{predicted: 0.8, actual: 0.82},
        %{predicted: 0.7, actual: 0.68}
      ]

      assert {:ok, result} = UncertaintyQuantification.calibrate(predictions)
      assert is_number(result.calibration_error)
      assert result.calibration_error >= 0.0
      assert is_number(result.overconfidence)
      assert is_number(result.underconfidence)
      assert result.sample_size == 3
      assert is_boolean(result.well_calibrated)
    end

    test "well calibrated for close predictions" do
      predictions = [
        %{predicted: 0.8, actual: 0.79},
        %{predicted: 0.9, actual: 0.91}
      ]

      assert {:ok, result} = UncertaintyQuantification.calibrate(predictions)
      assert result.well_calibrated == true
    end

    test "handles empty predictions" do
      assert {:ok, result} = UncertaintyQuantification.calibrate([])
      assert result.calibration_error == 0.0
      assert result.sample_size == 0
      assert result.well_calibrated == true
    end

    test "detects overconfidence" do
      predictions = [
        %{predicted: 0.95, actual: 0.70},
        %{predicted: 0.90, actual: 0.65}
      ]

      assert {:ok, result} = UncertaintyQuantification.calibrate(predictions)
      assert result.overconfidence > 0.0
    end
  end

  describe "sources/1" do
    test "identifies evidence gaps" do
      {:ok, srcs} = UncertaintyQuantification.sources(@low_confidence_trace)
      assert :evidence_gaps in srcs
    end

    test "identifies low confidence steps" do
      {:ok, srcs} = UncertaintyQuantification.sources(@low_confidence_trace)
      assert :low_confidence_steps in srcs
    end

    test "identifies confidence variance" do
      {:ok, srcs} = UncertaintyQuantification.sources(@mixed_trace)
      assert :confidence_variance in srcs
    end

    test "returns insufficient data for invalid input" do
      {:ok, srcs} = UncertaintyQuantification.sources(:invalid)
      assert :insufficient_data in srcs
    end

    test "returns list of atoms" do
      {:ok, srcs} = UncertaintyQuantification.sources(@high_confidence_trace)
      assert is_list(srcs)
      assert Enum.all?(srcs, &is_atom/1)
    end
  end
end
