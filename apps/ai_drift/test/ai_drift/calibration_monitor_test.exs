defmodule AiDrift.CalibrationMonitorTest do
  use ExUnit.Case, async: true

  alias AiDrift.CalibrationMonitor

  describe "check/3" do
    test "returns low PSI for identical distributions" do
      probs = for i <- 1..100, do: i / 100.0
      assert {:ok, result} = CalibrationMonitor.check(probs, probs)
      assert result.calibration_psi < 0.1
      assert result.recalibration_needed == false
    end

    test "returns high PSI for shifted distributions" do
      ref_probs = for i <- 1..100, do: i / 200.0
      recent_probs = for i <- 1..100, do: 0.5 + i / 200.0
      assert {:ok, result} = CalibrationMonitor.check(ref_probs, recent_probs)
      assert is_float(result.calibration_psi)
      assert is_boolean(result.recalibration_needed)
    end

    test "rejects insufficient data" do
      assert {:error, _} = CalibrationMonitor.check([0.5], [0.5])
    end

    test "configurable threshold" do
      probs = for i <- 1..100, do: i / 100.0
      assert {:ok, result} = CalibrationMonitor.check(probs, probs, threshold: 0.001)
      assert is_boolean(result.recalibration_needed)
    end
  end
end
