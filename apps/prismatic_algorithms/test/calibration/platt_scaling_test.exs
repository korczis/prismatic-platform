defmodule PrismaticAlgorithms.Calibration.PlattScalingTest do
  @moduledoc """
  Regression tests for PrismaticAlgorithms.Calibration.platt_scaling/3.

  This is the low-level Platt scaling function. (Its former caller, the retired
  ai_drift adapter tier, has been removed; this module is the canonical owner.)
  The gradient sign bug in compute_platt_derivatives (calibration.ex) caused
  gradient ASCENT instead of descent, producing degenerate parameters on wide
  score ranges.
  """
  use ExUnit.Case, async: true

  alias PrismaticAlgorithms.Calibration

  @moduletag :regression

  describe "platt_scaling/3 gradient sign regression" do
    test "produces valid parameters for narrow [0,1] scores" do
      scores = Nx.tensor(for(i <- 1..50, do: i / 50.0), type: :f64)
      labels = Nx.tensor(for(i <- 1..50, do: if(i > 25, do: 1, else: 0)), type: :s32)

      assert {:ok, %{a: a, b: b}} = Calibration.platt_scaling(scores, labels)

      a_val = Nx.to_number(a)
      b_val = Nx.to_number(b)

      assert is_number(a_val)
      assert is_number(b_val)
      assert abs(a_val) < 1000.0, "Degenerate a=#{a_val}"
      assert abs(b_val) < 1000.0, "Degenerate b=#{b_val}"
    end

    test "produces valid parameters for wide [0,14] score ranges" do
      # This is the exact failure case from AI Drift detection.
      # Before the gradient sign fix, this produced a ≈ 1.9e8.
      no_drift = for(_ <- 1..30, do: 0.31 + :rand.uniform() * 0.04)
      drift = for(_ <- 1..20, do: 1.0 + :rand.uniform() * 13.0)

      scores = Nx.tensor(no_drift ++ drift, type: :f64)
      labels = Nx.tensor(List.duplicate(0, 30) ++ List.duplicate(1, 20), type: :s32)

      assert {:ok, %{a: a, b: b}} = Calibration.platt_scaling(scores, labels)

      a_val = Nx.to_number(a)
      b_val = Nx.to_number(b)

      assert abs(a_val) < 1000.0,
             "Degenerate a=#{a_val}: gradient sign regression on wide scores"

      assert abs(b_val) < 1000.0,
             "Degenerate b=#{b_val}: gradient sign regression on wide scores"
    end

    test "calibrated sigmoid separates classes correctly" do
      # 5 NO_DRIFT (low scores) + 5 DRIFT (high scores)
      scores = Nx.tensor([0.31, 0.32, 0.33, 0.34, 0.35, 2.0, 5.0, 8.0, 11.0, 14.0], type: :f64)
      labels = Nx.tensor([0, 0, 0, 0, 0, 1, 1, 1, 1, 1], type: :s32)

      assert {:ok, %{a: a, b: b}} = Calibration.platt_scaling(scores, labels)

      a_val = Nx.to_number(a)
      b_val = Nx.to_number(b)

      # Apply Platt sigmoid: p = 1/(1+exp(a*s+b))
      apply_platt = fn score ->
        logit = a_val * score + b_val
        1.0 / (1.0 + :math.exp(max(-500.0, min(500.0, logit))))
      end

      no_drift_prob = apply_platt.(0.33)
      drift_prob = apply_platt.(5.0)

      assert no_drift_prob < 0.5,
             "NO_DRIFT score 0.33 → P=#{no_drift_prob}, expected < 0.5"

      assert drift_prob > 0.5,
             "DRIFT score 5.0 → P=#{drift_prob}, expected > 0.5"

      # Monotonicity
      assert apply_platt.(0.3) < apply_platt.(2.0),
             "Not monotonic at low→mid"

      assert apply_platt.(2.0) < apply_platt.(10.0),
             "Not monotonic at mid→high"
    end
  end
end
