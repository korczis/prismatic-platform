defmodule PrismaticDd.DDLevel.GateTest do
  use ExUnit.Case, async: true
  doctest PrismaticDd.DDLevel.Gate

  alias PrismaticDd.DDLevel.Gate
  alias PrismaticOsintCore.Schemas.Finding

  defp f(attrs) do
    Finding.new(
      [title: "t", category: :legal, risk_level: :low, confidence: 0.9] |> Keyword.merge(attrs)
    )
  end

  describe "apply/3 at L5 (cross-validated)" do
    test "single-source claim FAILS L5 (needs ≥2 sources)" do
      findings = [f(source_type: :registry, confidence: 0.9)]
      result = Gate.filter(5, findings, entity_id: "e1")
      assert result.passing == []
      assert length(result.failing) == 1
    end

    test "two sources same category, high confidence, agreeing risk → PASSES L5" do
      findings = [
        f(source_type: :registry, confidence: 0.9, risk_level: :low),
        f(source_type: :court, confidence: 0.8, risk_level: :low)
      ]
      result = Gate.filter(5, findings, entity_id: "e1")
      assert length(result.passing) == 1
      assert result.passing |> hd() |> Map.get(:source_types) |> Enum.sort() == [:court, :registry]
    end

    test "two sources, confidence below 0.7 → FAILS L5" do
      findings = [
        f(source_type: :registry, confidence: 0.6),
        f(source_type: :court, confidence: 0.5)
      ]
      result = Gate.filter(5, findings, entity_id: "e1")
      assert result.passing == []
      assert length(result.failing) == 1
    end

    test "two sources of same source_type count as one (not independent)" do
      findings = [
        f(source_type: :registry, confidence: 0.9),
        f(source_type: :registry, confidence: 0.95)
      ]
      result = Gate.filter(5, findings, entity_id: "e1")
      assert result.passing == []
      assert length(result.failing) == 1
    end

    test "contradicting risk levels (low vs critical) flagged, not passed" do
      findings = [
        f(source_type: :registry, confidence: 0.9, risk_level: :low),
        f(source_type: :court, confidence: 0.8, risk_level: :critical)
      ]
      result = Gate.filter(5, findings, entity_id: "e1")
      assert result.passing == []
      assert result.failing == []
      assert length(result.contradictions) == 1
      assert result.contradictions |> hd() |> Map.get(:risk_levels) |> Enum.sort() == [:critical, :low]
    end

    test "low + medium are same family, not a contradiction" do
      findings = [
        f(source_type: :registry, confidence: 0.9, risk_level: :low),
        f(source_type: :court, confidence: 0.8, risk_level: :medium)
      ]
      result = Gate.filter(5, findings, entity_id: "e1")
      assert length(result.passing) == 1
      assert result.contradictions == []
    end
  end

  describe "apply/3 at L3 (NABLA plurality)" do
    test "2 sources, 0.4 confidence → PASSES L3 but would FAIL L5" do
      findings = [
        f(source_type: :registry, confidence: 0.4),
        f(source_type: :court, confidence: 0.4)
      ]
      assert length(Gate.filter(3, findings, entity_id: "e1").passing) == 1
      assert length(Gate.filter(5, findings, entity_id: "e1").passing) == 0
    end

    test "L3 does NOT flag contradictions (only L5+)" do
      findings = [
        f(source_type: :registry, confidence: 0.4, risk_level: :low),
        f(source_type: :court, confidence: 0.4, risk_level: :critical)
      ]
      result = Gate.filter(3, findings, entity_id: "e1")
      assert result.contradictions == []
    end
  end

  describe "apply/3 at L1 (single-source)" do
    test "single low-confidence finding passes L1" do
      findings = [f(source_type: :registry, confidence: 0.1)]
      assert length(Gate.filter(1, findings, entity_id: "e1").passing) == 1
    end
  end

  describe "apply/3 grouping" do
    test "findings in different categories form separate claims" do
      findings = [
        f(category: :legal, source_type: :registry, confidence: 0.9),
        f(category: :legal, source_type: :court, confidence: 0.9),
        f(category: :financial, source_type: :registry, confidence: 0.9)
      ]
      result = Gate.filter(5, findings, entity_id: "e1")
      assert length(result.passing) == 1
      assert length(result.failing) == 1
    end
  end

  describe "apply/3 invalid level" do
    test "raises on unknown level" do
      assert_raise ArgumentError, fn -> Gate.filter(42, []) end
    end
  end

  describe "apply_to_investigation/2" do
    test "aggregates per-entity gate results" do
      results = %{
        "e1" => %{
          findings: [
            f(source_type: :registry, confidence: 0.9),
            f(source_type: :court, confidence: 0.8)
          ]
        },
        "e2" => %{
          findings: [f(source_type: :registry, confidence: 0.9)]
        }
      }

      out = Gate.filter_investigation(5, results)
      assert out.level == 5
      assert out.aggregate.passing_count == 1
      assert out.aggregate.failing_count == 1
      assert Map.has_key?(out.per_entity, "e1")
      assert Map.has_key?(out.per_entity, "e2")
    end

    test "handles empty findings" do
      results = %{"e1" => %{findings: []}}
      out = Gate.filter_investigation(5, results)
      assert out.aggregate.passing_count == 0
      assert out.aggregate.failing_count == 0
      assert out.aggregate.contradiction_count == 0
    end
  end
end
