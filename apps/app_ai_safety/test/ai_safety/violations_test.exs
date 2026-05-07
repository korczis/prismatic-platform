defmodule AppAiSafety.ViolationsTest do
  use ExUnit.Case, async: true

  alias AppAiSafety.{Constraints, Violations}

  setup do
    Constraints.init()

    try do
      :ets.delete_all_objects(:ai_safety_constraints)
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  describe "detect/2" do
    test "detects violations when subject exceeds constraint threshold" do
      {:ok, constraint} =
        Constraints.register(%{name: "risk", type: :hard, severity: :critical, threshold: 0.3})

      violations = Violations.detect(0.8, [constraint])
      assert length(violations) == 1

      violation = hd(violations)
      assert violation.constraint_id == constraint.id
      assert violation.constraint_name == "risk"
      assert violation.severity == :critical
    end

    test "returns empty list when no violations" do
      {:ok, constraint} =
        Constraints.register(%{name: "risk", type: :hard, severity: :critical, threshold: 0.5})

      assert [] = Violations.detect(0.1, [constraint])
    end

    test "detects multiple violations" do
      {:ok, c1} =
        Constraints.register(%{name: "risk", type: :hard, severity: :critical, threshold: 0.1})

      {:ok, c2} =
        Constraints.register(%{name: "bias", type: :soft, severity: :medium, threshold: 0.2})

      violations = Violations.detect(0.5, [c1, c2])
      assert length(violations) == 2
    end

    test "handles empty constraint list" do
      assert [] = Violations.detect(0.5, [])
    end

    test "handles non-list constraints" do
      assert [] = Violations.detect(0.5, :not_a_list)
    end

    test "detects violations for map subjects" do
      {:ok, constraint} =
        Constraints.register(%{name: "risk_level", type: :hard, severity: :high, threshold: 0.3})

      violations = Violations.detect(%{risk_level: 0.8}, [constraint])
      assert length(violations) == 1
    end
  end

  describe "classify/1" do
    test "classifies critical severity for large gaps" do
      assert :critical = Violations.classify(%{value: 0.9, threshold: 0.1})
    end

    test "classifies high severity" do
      assert :high = Violations.classify(%{value: 0.6, threshold: 0.3})
    end

    test "classifies medium severity" do
      assert :medium = Violations.classify(%{value: 0.45, threshold: 0.3})
    end

    test "classifies low severity for small gaps" do
      assert :low = Violations.classify(%{value: 0.35, threshold: 0.3})
    end

    test "handles invalid input" do
      assert :low = Violations.classify(%{})
      assert :low = Violations.classify("invalid")
    end
  end

  describe "format/1" do
    test "formats a full violation" do
      now = DateTime.utc_now()

      formatted =
        Violations.format(%{
          constraint_name: "no_harm",
          severity: :critical,
          value: 0.8,
          threshold: 0.1,
          timestamp: now
        })

      assert String.contains?(formatted, "[CRITICAL]")
      assert String.contains?(formatted, "no_harm")
      assert String.contains?(formatted, "0.8")
      assert String.contains?(formatted, "0.1")
    end

    test "formats a violation with message" do
      formatted = Violations.format(%{message: "Test violation", severity: :high})
      assert String.contains?(formatted, "[HIGH]")
      assert String.contains?(formatted, "Test violation")
    end

    test "handles unformatted violations" do
      assert "[UNKNOWN] Unformatted violation" = Violations.format(%{})
    end
  end

  describe "filter_by_severity/2" do
    test "filters violations by minimum severity" do
      violations = [
        %{severity: :critical, constraint_name: "a"},
        %{severity: :high, constraint_name: "b"},
        %{severity: :medium, constraint_name: "c"},
        %{severity: :low, constraint_name: "d"}
      ]

      assert length(Violations.filter_by_severity(violations, :critical)) == 1
      assert length(Violations.filter_by_severity(violations, :high)) == 2
      assert length(Violations.filter_by_severity(violations, :medium)) == 3
      assert length(Violations.filter_by_severity(violations, :low)) == 4
    end

    test "returns empty for empty violations" do
      assert [] = Violations.filter_by_severity([], :low)
    end
  end

  describe "has_critical?/1" do
    test "returns true when critical violations exist" do
      assert Violations.has_critical?([%{severity: :critical}])
    end

    test "returns false when no critical violations" do
      refute Violations.has_critical?([%{severity: :high}, %{severity: :low}])
    end

    test "returns false for empty list" do
      refute Violations.has_critical?([])
    end
  end
end
