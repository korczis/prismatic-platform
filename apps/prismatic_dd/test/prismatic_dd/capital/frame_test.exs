defmodule PrismaticDd.Capital.FrameTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Capital.Frame

  @sample_frame %Frame{
    case_id: "case-001",
    generated_at: ~U[2026-02-16 22:00:00Z],
    inputs_hash: "abc123def456",
    structural_fragility_score: 45,
    reputational_instability_score: 30,
    capital_exposure_summary: "Acquisition targeting Acme in Czech Republic at 10M-50M range.",
    conflict_vector_map: [
      %{source: "timeline", target: "thoroughness", type: "resource_constraint", severity: :medium}
    ],
    scenarios: [
      %{type: :conservative, title: "Conservative", probability_hint: "Base", bullets: ["A"]},
      %{type: :realistic, title: "Realistic", probability_hint: "Most likely", bullets: ["B"]},
      %{type: :stress, title: "Stress", probability_hint: "Adverse", bullets: ["C"]}
    ],
    red_flags: [
      %{name: "Compressed Timeline", severity: :medium, evidence_refs: ["urgency: urgent"]}
    ],
    recommendation: :proceed_with_conditions,
    insufficiency: false,
    insufficiency_reasons: []
  }

  describe "to_map/1" do
    test "serializes all fields" do
      map = Frame.to_map(@sample_frame)

      assert map.case_id == "case-001"
      assert map.generated_at == "2026-02-16T22:00:00Z"
      assert map.inputs_hash == "abc123def456"
      assert map.structural_fragility_score == 45
      assert map.reputational_instability_score == 30
      assert map.recommendation == "proceed_with_conditions"
      assert map.insufficiency == false
      assert map.insufficiency_reasons == []
      assert is_binary(map.capital_exposure_summary)
      assert is_list(map.conflict_vector_map)
      assert is_list(map.scenarios)
      assert is_list(map.red_flags)
    end
  end

  describe "from_map/1" do
    test "deserializes back to struct" do
      map = Frame.to_map(@sample_frame)
      restored = Frame.from_map(map)

      assert restored.case_id == @sample_frame.case_id
      assert restored.inputs_hash == @sample_frame.inputs_hash
      assert restored.structural_fragility_score == @sample_frame.structural_fragility_score
      assert restored.reputational_instability_score == @sample_frame.reputational_instability_score
      assert restored.recommendation == @sample_frame.recommendation
      assert restored.insufficiency == @sample_frame.insufficiency
    end

    test "handles string keys" do
      map = %{
        "case_id" => "case-002",
        "generated_at" => "2026-02-16T22:00:00Z",
        "inputs_hash" => "xyz789",
        "structural_fragility_score" => 60,
        "reputational_instability_score" => 40,
        "capital_exposure_summary" => "Test",
        "conflict_vector_map" => [],
        "scenarios" => [],
        "red_flags" => [],
        "recommendation" => "halt",
        "insufficiency" => true,
        "insufficiency_reasons" => ["Missing data"]
      }

      frame = Frame.from_map(map)
      assert frame.case_id == "case-002"
      assert frame.recommendation == :halt
      assert frame.insufficiency == true
    end
  end

  describe "recommendations/0" do
    test "returns valid recommendation atoms" do
      recs = Frame.recommendations()
      assert :proceed in recs
      assert :proceed_with_conditions in recs
      assert :halt in recs
    end
  end

  describe "recommendation_label/1" do
    test "returns labels for all recommendations" do
      for rec <- Frame.recommendations() do
        label = Frame.recommendation_label(rec)
        assert is_binary(label)
        assert label != ""
      end
    end
  end
end
