defmodule AiDrift.InvariantGatesTest do
  use ExUnit.Case, async: true

  alias AiDrift.{Decision, InvariantGates}

  defp valid_decision(overrides \\ %{}) do
    base = %Decision{
      detected: true,
      probability: 0.7,
      threshold: 0.5,
      policy_version: "1.0.0",
      ensemble: %{scores: [%{test: :ks, detected: true, magnitude: 0.5, confidence: 0.7}]}
    }

    struct!(base, Map.to_list(overrides))
  end

  describe "check/1" do
    test "passes for valid decision" do
      assert {:ok, :all_passed} = InvariantGates.check(valid_decision())
    end

    test "fails on decision inconsistency" do
      # detected=true but probability < threshold
      decision = valid_decision(%{detected: true, probability: 0.3, threshold: 0.5})
      assert {:error, reasons} = InvariantGates.check(decision)
      assert Enum.any?(reasons, &String.contains?(&1, "decision consistency"))
    end

    test "fails on probability out of bounds" do
      decision = valid_decision(%{detected: true, probability: 1.5, threshold: 0.5})
      assert {:error, reasons} = InvariantGates.check(decision)
      assert Enum.any?(reasons, &String.contains?(&1, "probability bounds"))
    end

    test "fails on threshold out of bounds" do
      decision = valid_decision(%{detected: false, probability: 0.3, threshold: 0.0})
      assert {:error, reasons} = InvariantGates.check(decision)
      assert Enum.any?(reasons, &String.contains?(&1, "threshold bounds"))
    end

    test "passes for not-detected decision" do
      decision = valid_decision(%{detected: false, probability: 0.3, threshold: 0.5})
      assert {:ok, :all_passed} = InvariantGates.check(decision)
    end

    test "passes for decision at exact threshold" do
      decision = valid_decision(%{detected: true, probability: 0.5, threshold: 0.5})
      assert {:ok, :all_passed} = InvariantGates.check(decision)
    end
  end

  describe "always_true_guard/2" do
    test "passes when batch is small" do
      decisions = for _ <- 1..10, do: valid_decision()
      assert :pass = InvariantGates.always_true_guard(decisions, 50)
    end

    test "fails when all detected in large batch" do
      decisions = for _ <- 1..60, do: valid_decision(%{detected: true, probability: 0.7, threshold: 0.5})
      assert {:fail, reason} = InvariantGates.always_true_guard(decisions, 50)
      assert String.contains?(reason, "always-true")
    end

    test "passes when not all detected in large batch" do
      detected = for _ <- 1..50, do: valid_decision(%{detected: true, probability: 0.7, threshold: 0.5})
      not_detected = [valid_decision(%{detected: false, probability: 0.3, threshold: 0.5})]
      decisions = detected ++ not_detected
      assert :pass = InvariantGates.always_true_guard(decisions, 50)
    end
  end

  describe "always_false_guard/2" do
    test "passes when batch is small" do
      decisions = for _ <- 1..10, do: valid_decision(%{detected: false, probability: 0.3, threshold: 0.5})
      assert :pass = InvariantGates.always_false_guard(decisions, 50)
    end

    test "fails when none detected in large batch" do
      decisions = for _ <- 1..60, do: valid_decision(%{detected: false, probability: 0.3, threshold: 0.5})
      assert {:fail, reason} = InvariantGates.always_false_guard(decisions, 50)
      assert String.contains?(reason, "always-false")
    end
  end
end
