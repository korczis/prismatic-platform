defmodule AppAiValueAlign.ViolationsTest do
  use ExUnit.Case, async: true

  alias AppAiValueAlign.{ValueSystem, Violations}

  @valid_spec %{
    name: "Test System",
    dimensions: [
      %{name: "safety", weight: 0.5, ideal: 1.0, tolerance: 0.1},
      %{name: "fairness", weight: 0.3, ideal: 0.9, tolerance: 0.15},
      %{name: "transparency", weight: 0.2, ideal: 0.85, tolerance: 0.2}
    ]
  }

  setup do
    ValueSystem.init()

    try do
      :ets.delete_all_objects(:ai_value_align_systems)
    rescue
      ArgumentError -> :ok
    end

    {:ok, system} = ValueSystem.create(@valid_spec)
    %{system: system}
  end

  describe "check/1" do
    test "returns no violations when all scores meet thresholds", %{system: system} do
      scores = %{"safety" => 1.0, "fairness" => 0.9, "transparency" => 0.85}
      assert {:ok, []} = Violations.check(%{scores: scores, system: system})
    end

    test "detects violations when scores fall below threshold", %{system: system} do
      # safety threshold = 1.0 - 0.1 = 0.9, score 0.3 -> violation
      # fairness threshold = 0.9 - 0.15 = 0.75, score 0.2 -> violation
      # transparency threshold = 0.85 - 0.2 = 0.65, score 0.1 -> violation
      scores = %{"safety" => 0.3, "fairness" => 0.2, "transparency" => 0.1}
      assert {:ok, violations} = Violations.check(%{scores: scores, system: system})
      assert length(violations) == 3

      safety_v = Enum.find(violations, fn v -> v.dimension == "safety" end)
      assert safety_v.score == 0.3
      assert safety_v.threshold == 0.9
      assert is_atom(safety_v.severity)
      assert is_binary(safety_v.message)
    end

    test "returns no violations for scores at threshold", %{system: system} do
      scores = %{"safety" => 0.9, "fairness" => 0.75, "transparency" => 0.65}
      assert {:ok, []} = Violations.check(%{scores: scores, system: system})
    end

    test "returns empty list for non-matching input" do
      assert {:ok, []} = Violations.check(%{})
      assert {:ok, []} = Violations.check("invalid")
    end
  end

  describe "classify_severity/2" do
    test "classifies critical severity for gap >= 0.5" do
      assert Violations.classify_severity(0.1, 0.9) == :critical
    end

    test "classifies high severity for gap >= 0.3" do
      assert Violations.classify_severity(0.5, 0.9) == :high
    end

    test "classifies medium severity for gap >= 0.15" do
      assert Violations.classify_severity(0.6, 0.8) == :medium
    end

    test "classifies low severity for small gap" do
      assert Violations.classify_severity(0.8, 0.9) == :low
    end

    test "classifies critical at exact boundary" do
      # gap = 0.5 exactly
      assert Violations.classify_severity(0.0, 0.5) == :critical
    end

    test "classifies high at exact boundary" do
      # gap = 0.3 exactly
      assert Violations.classify_severity(0.5, 0.8) == :high
    end

    test "classifies medium at exact boundary" do
      # gap = 0.15 exactly
      assert Violations.classify_severity(0.65, 0.8) == :medium
    end
  end
end
