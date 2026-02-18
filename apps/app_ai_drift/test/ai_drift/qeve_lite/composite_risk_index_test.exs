defmodule AppAiDrift.QeveLite.CompositeRiskIndexTest do
  use ExUnit.Case, async: true

  alias AppAiDrift.QeveLite.CompositeRiskIndex

  describe "calculate/3 - composite risk index derivation" do
    test "derives correct risk index from component scores" do
      ecs_score = 0.85
      trinity_status = :pass
      uam_score = 0.5

      assert {:ok, {risk_index, components}} =
               CompositeRiskIndex.calculate(ecs_score, trinity_status, uam_score)

      assert risk_index in [:low, :medium, :high, :critical]
      assert is_float(components.composite_score)
      assert components.composite_score >= 0.0
      assert components.composite_score <= 1.0
    end

    test "handles different trinity statuses correctly" do
      ecs_score = 0.8
      uam_score = 0.3

      # Test :pass
      {:ok, {_risk, pass_components}} = CompositeRiskIndex.calculate(ecs_score, :pass, uam_score)
      assert pass_components.tlv_risk == 0.0

      # Test :warn
      {:ok, {_risk, warn_components}} = CompositeRiskIndex.calculate(ecs_score, :warn, uam_score)
      assert warn_components.tlv_risk == 0.4

      # Test :fail
      {:ok, {_risk, fail_components}} = CompositeRiskIndex.calculate(ecs_score, :fail, uam_score)
      assert fail_components.tlv_risk == 1.0
    end
  end

  describe "UAM normalization - mathematical correctness" do
    # Helper to access private normalize_uam_to_risk function via calculate/3
    defp normalize_via_calculate(uam_score) do
      case CompositeRiskIndex.calculate(0.5, :pass, uam_score) do
        {:ok, {_risk, data}} -> {:ok, data.uam_risk}
        {:error, reason} -> {:error, reason}
      end
    end

    test "uam = 0 returns 0.0" do
      {:ok, result} = normalize_via_calculate(0.0)
      assert result == +0.0
    end

    test "uam = cap (2.0) returns 1.0" do
      assert {:ok, 1.0} = normalize_via_calculate(2.0)
    end

    test "uam > cap returns 1.0 (saturation)" do
      assert {:ok, 1.0} = normalize_via_calculate(3.0)
      assert {:ok, 1.0} = normalize_via_calculate(10.0)
      assert {:ok, 1.0} = normalize_via_calculate(100.0)
    end

    test "uam very large finite returns 1.0" do
      assert {:ok, 1.0} = normalize_via_calculate(1.0e100)
      assert {:ok, 1.0} = normalize_via_calculate(1.0e200)
    end

    test "uam = very large value returns 1.0" do
      # Use Float max instead of infinity (which overflows in :math.pow)
      large_val = 1.0e308
      assert {:ok, 1.0} = normalize_via_calculate(large_val)
    end

    test "invalid uam (negative) returns validation error" do
      assert {:error, {:invalid_uam_score, -0.5}} = normalize_via_calculate(-0.5)
      assert {:error, {:invalid_uam_score, -10.0}} = normalize_via_calculate(-10.0)
    end

    test "uam in normal range [0, 2.0] maps linearly" do
      # Linear mapping: f(x) = x / 2.0
      assert {:ok, 0.25} = normalize_via_calculate(0.5)
      assert {:ok, 0.5} = normalize_via_calculate(1.0)
      assert {:ok, 0.75} = normalize_via_calculate(1.5)
    end

    test "monotonicity for finite inputs" do
      {:ok, r1} = normalize_via_calculate(0.5)
      {:ok, r2} = normalize_via_calculate(1.0)
      {:ok, r3} = normalize_via_calculate(1.5)

      assert r1 <= r2
      assert r2 <= r3
    end

    test "output always bounded [0.0, 1.0] for valid inputs" do
      valid_values = [0.0, 0.5, 1.0, 1.5, 2.0, 3.0]

      for val <- valid_values do
        {:ok, result} = normalize_via_calculate(val)
        assert result >= 0.0, "Result #{result} for input #{val} below 0.0"
        assert result <= 1.0, "Result #{result} for input #{val} above 1.0"
      end
    end
  end

  describe "get_thresholds/0" do
    test "returns fixed threshold boundaries" do
      thresholds = CompositeRiskIndex.get_thresholds()

      assert thresholds.low == 0.25
      assert thresholds.medium == 0.50
      assert thresholds.high == 0.75
    end
  end

  describe "risk classification" do
    test "classifies low risk correctly" do
      # High ECS (0.9 = low risk), pass status (0 risk), low UAM (0.1 = low risk)
      {:ok, {risk_index, _}} = CompositeRiskIndex.calculate(0.9, :pass, 0.1)
      assert risk_index == :low
    end

    test "classifies critical risk correctly" do
      # Low ECS (0.1 = high risk), fail status (max risk), high UAM (3.0 = saturated max risk)
      {:ok, {risk_index, _}} = CompositeRiskIndex.calculate(0.1, :fail, 3.0)
      assert risk_index == :critical
    end
  end
end
