defmodule PrismaticDd.Capital.FrameTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Capital.Frame

  @sample_frame %Frame{
    case_id: "case-001",
    generated_at: ~U[2026-02-16 22:00:00Z],
    engine_version: "1.0.0",
    scoring_hash: "test-scoring-hash",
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

  @osint_frame %Frame{
    case_id: "case-osint",
    generated_at: ~U[2026-02-16 23:00:00Z],
    engine_version: "1.0.0",
    scoring_hash: "test-scoring-hash",
    inputs_hash: "osint-hash-789",
    structural_fragility_score: 65,
    reputational_instability_score: 55,
    capital_exposure_summary: "OSINT-enhanced summary.",
    conflict_vector_map: [],
    scenarios: [],
    red_flags: [],
    recommendation: :halt,
    insufficiency: false,
    insufficiency_reasons: [],
    osint_enhanced: true,
    findings_hash: "findings-hash-abc",
    osint_findings_summary: %{total_findings: 3, by_category: %{legal: 2, reputation: 1}}
  }

  # ── struct defaults ──────────────────────────────────────────────────

  describe "struct defaults" do
    test "conflict_vector_map defaults to empty list" do
      frame = %Frame{
        case_id: "c",
        generated_at: ~U[2026-01-01 00:00:00Z],
        engine_version: "1.0.0",
        scoring_hash: "s",
        inputs_hash: "i",
        structural_fragility_score: 0,
        reputational_instability_score: 0,
        capital_exposure_summary: "",
        insufficiency_reasons: []
      }

      assert frame.conflict_vector_map == []
      assert frame.scenarios == []
      assert frame.red_flags == []
      assert frame.recommendation == :halt
      assert frame.insufficiency == false
      assert frame.insufficiency_reasons == []
      assert frame.osint_enhanced == false
      assert frame.findings_hash == nil
      assert frame.osint_findings_summary == nil
    end
  end

  # ── to_map/1 ─────────────────────────────────────────────────────────

  describe "to_map/1" do
    test "serializes all core fields" do
      map = Frame.to_map(@sample_frame)

      assert map.case_id == "case-001"
      assert map.generated_at == "2026-02-16T22:00:00Z"
      assert map.engine_version == "1.0.0"
      assert map.scoring_hash == "test-scoring-hash"
      assert map.inputs_hash == "abc123def456"
      assert map.structural_fragility_score == 45
      assert map.reputational_instability_score == 30
      assert map.recommendation == "proceed_with_conditions"
      assert map.insufficiency == false
      assert map.insufficiency_reasons == []
      assert map.osint_enhanced == false
    end

    test "recommendation atom is serialized to string" do
      for rec <- [:proceed, :proceed_with_conditions, :halt] do
        frame = %{@sample_frame | recommendation: rec}
        map = Frame.to_map(frame)
        assert map.recommendation == to_string(rec)
      end
    end

    test "generated_at DateTime is serialized to ISO 8601" do
      map = Frame.to_map(@sample_frame)
      assert map.generated_at == "2026-02-16T22:00:00Z"
      assert {:ok, _, _} = DateTime.from_iso8601(map.generated_at)
    end

    test "preserves conflict_vector_map structure" do
      map = Frame.to_map(@sample_frame)
      assert length(map.conflict_vector_map) == 1
      [vector] = map.conflict_vector_map
      assert vector.source == "timeline"
      assert vector.target == "thoroughness"
    end

    test "preserves scenarios structure" do
      map = Frame.to_map(@sample_frame)
      assert length(map.scenarios) == 3
    end

    test "preserves red_flags structure" do
      map = Frame.to_map(@sample_frame)
      assert length(map.red_flags) == 1
      [flag] = map.red_flags
      assert flag.name == "Compressed Timeline"
    end

    test "omits findings_hash when nil" do
      map = Frame.to_map(@sample_frame)
      refute Map.has_key?(map, :findings_hash)
    end

    test "omits osint_findings_summary when nil" do
      map = Frame.to_map(@sample_frame)
      refute Map.has_key?(map, :osint_findings_summary)
    end

    test "includes findings_hash when present" do
      map = Frame.to_map(@osint_frame)
      assert map.findings_hash == "findings-hash-abc"
    end

    test "includes osint_findings_summary when present" do
      map = Frame.to_map(@osint_frame)
      assert map.osint_findings_summary == %{total_findings: 3, by_category: %{legal: 2, reputation: 1}}
    end

    test "osint_enhanced is included in all frames" do
      non_osint = Frame.to_map(@sample_frame)
      assert non_osint.osint_enhanced == false

      osint = Frame.to_map(@osint_frame)
      assert osint.osint_enhanced == true
    end

    test "serializes empty lists correctly" do
      frame = %{@sample_frame | conflict_vector_map: [], scenarios: [], red_flags: [], insufficiency_reasons: []}
      map = Frame.to_map(frame)

      assert map.conflict_vector_map == []
      assert map.scenarios == []
      assert map.red_flags == []
      assert map.insufficiency_reasons == []
    end

    test "capital_exposure_summary preserved as string" do
      map = Frame.to_map(@sample_frame)
      assert is_binary(map.capital_exposure_summary)
      assert map.capital_exposure_summary =~ "Acquisition targeting Acme"
    end
  end

  # ── from_map/1 ───────────────────────────────────────────────────────

  describe "from_map/1" do
    test "round-trip with atom keys preserves all fields" do
      map = Frame.to_map(@sample_frame)
      restored = Frame.from_map(map)

      assert restored.case_id == @sample_frame.case_id
      assert restored.engine_version == @sample_frame.engine_version
      assert restored.scoring_hash == @sample_frame.scoring_hash
      assert restored.inputs_hash == @sample_frame.inputs_hash
      assert restored.structural_fragility_score == @sample_frame.structural_fragility_score
      assert restored.reputational_instability_score == @sample_frame.reputational_instability_score
      assert restored.recommendation == @sample_frame.recommendation
      assert restored.insufficiency == @sample_frame.insufficiency
      assert restored.insufficiency_reasons == @sample_frame.insufficiency_reasons
      assert restored.osint_enhanced == @sample_frame.osint_enhanced
      assert restored.generated_at == @sample_frame.generated_at
    end

    test "round-trip with OSINT frame preserves osint fields" do
      map = Frame.to_map(@osint_frame)
      restored = Frame.from_map(map)

      assert restored.osint_enhanced == true
      assert restored.findings_hash == "findings-hash-abc"
      assert restored.osint_findings_summary == %{total_findings: 3, by_category: %{legal: 2, reputation: 1}}
    end

    test "handles string keys" do
      map = %{
        "case_id" => "case-002",
        "generated_at" => "2026-02-16T22:00:00Z",
        "engine_version" => "1.0.0",
        "scoring_hash" => "abc123",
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
      assert frame.engine_version == "1.0.0"
      assert frame.scoring_hash == "abc123"
      assert frame.recommendation == :halt
      assert frame.insufficiency == true
      assert frame.insufficiency_reasons == ["Missing data"]
    end

    test "defaults engine_version to 0.0.0 for legacy data" do
      map = %{
        "case_id" => "legacy-001",
        "generated_at" => "2026-01-01T00:00:00Z",
        "inputs_hash" => "legacy-hash",
        "structural_fragility_score" => 50,
        "reputational_instability_score" => 50,
        "capital_exposure_summary" => "Legacy",
        "recommendation" => "halt",
        "insufficiency" => false,
        "insufficiency_reasons" => []
      }

      frame = Frame.from_map(map)
      assert frame.engine_version == "0.0.0"
    end

    test "defaults scoring_hash to unknown for legacy data" do
      map = %{
        "case_id" => "legacy-002",
        "generated_at" => "2026-01-01T00:00:00Z",
        "inputs_hash" => "hash",
        "structural_fragility_score" => 50,
        "reputational_instability_score" => 50,
        "recommendation" => "proceed"
      }

      frame = Frame.from_map(map)
      assert frame.scoring_hash == "unknown"
    end

    test "defaults capital_exposure_summary to empty string" do
      map = %{case_id: "c", generated_at: "2026-01-01T00:00:00Z", inputs_hash: "h", structural_fragility_score: 0, reputational_instability_score: 0}
      frame = Frame.from_map(map)
      assert frame.capital_exposure_summary == ""
    end

    test "defaults list fields to empty lists when missing" do
      map = %{
        case_id: "c",
        generated_at: "2026-01-01T00:00:00Z",
        inputs_hash: "h",
        structural_fragility_score: 0,
        reputational_instability_score: 0
      }

      frame = Frame.from_map(map)
      assert frame.conflict_vector_map == []
      assert frame.scenarios == []
      assert frame.red_flags == []
      assert frame.insufficiency_reasons == []
    end

    test "defaults boolean fields to false when missing" do
      map = %{
        case_id: "c",
        generated_at: "2026-01-01T00:00:00Z",
        inputs_hash: "h",
        structural_fragility_score: 0,
        reputational_instability_score: 0
      }

      frame = Frame.from_map(map)
      assert frame.insufficiency == false
      assert frame.osint_enhanced == false
    end

    test "defaults nil fields when absent" do
      map = %{
        case_id: "c",
        generated_at: "2026-01-01T00:00:00Z",
        inputs_hash: "h",
        structural_fragility_score: 0,
        reputational_instability_score: 0
      }

      frame = Frame.from_map(map)
      assert frame.findings_hash == nil
      assert frame.osint_findings_summary == nil
    end

    test "parses DateTime from ISO 8601 string" do
      map = %{
        case_id: "c",
        generated_at: "2026-03-15T14:30:00Z",
        inputs_hash: "h",
        structural_fragility_score: 0,
        reputational_instability_score: 0
      }

      frame = Frame.from_map(map)
      assert frame.generated_at == ~U[2026-03-15 14:30:00Z]
    end

    test "passes through existing DateTime structs" do
      dt = ~U[2026-06-01 12:00:00Z]

      map = %{
        case_id: "c",
        generated_at: dt,
        inputs_hash: "h",
        structural_fragility_score: 0,
        reputational_instability_score: 0
      }

      frame = Frame.from_map(map)
      assert frame.generated_at == dt
    end

    test "handles nil generated_at" do
      map = %{
        case_id: "c",
        generated_at: nil,
        inputs_hash: "h",
        structural_fragility_score: 0,
        reputational_instability_score: 0
      }

      frame = Frame.from_map(map)
      assert frame.generated_at == nil
    end

    test "handles invalid ISO 8601 string for generated_at" do
      map = %{
        case_id: "c",
        generated_at: "not-a-date",
        inputs_hash: "h",
        structural_fragility_score: 0,
        reputational_instability_score: 0
      }

      frame = Frame.from_map(map)
      assert frame.generated_at == nil
    end

    test "parses recommendation from valid string" do
      for rec <- ["proceed", "proceed_with_conditions", "halt"] do
        map = %{
          case_id: "c",
          generated_at: "2026-01-01T00:00:00Z",
          inputs_hash: "h",
          structural_fragility_score: 0,
          reputational_instability_score: 0,
          recommendation: rec
        }

        frame = Frame.from_map(map)
        assert frame.recommendation == String.to_existing_atom(rec)
      end
    end

    test "defaults recommendation to :halt for invalid string" do
      map = %{
        case_id: "c",
        generated_at: "2026-01-01T00:00:00Z",
        inputs_hash: "h",
        structural_fragility_score: 0,
        reputational_instability_score: 0,
        recommendation: "nonexistent_atom_value_xyz_123"
      }

      frame = Frame.from_map(map)
      assert frame.recommendation == :halt
    end

    test "defaults recommendation to :halt when nil" do
      map = %{
        case_id: "c",
        generated_at: "2026-01-01T00:00:00Z",
        inputs_hash: "h",
        structural_fragility_score: 0,
        reputational_instability_score: 0,
        recommendation: nil
      }

      frame = Frame.from_map(map)
      assert frame.recommendation == :halt
    end

    test "passes through valid recommendation atoms directly" do
      for rec <- [:proceed, :proceed_with_conditions, :halt] do
        map = %{
          case_id: "c",
          generated_at: "2026-01-01T00:00:00Z",
          inputs_hash: "h",
          structural_fragility_score: 0,
          reputational_instability_score: 0,
          recommendation: rec
        }

        frame = Frame.from_map(map)
        assert frame.recommendation == rec
      end
    end
  end

  # ── recommendations/0 ───────────────────────────────────────────────

  describe "recommendations/0" do
    test "returns list of three atoms" do
      recs = Frame.recommendations()
      assert length(recs) == 3
      assert :proceed in recs
      assert :proceed_with_conditions in recs
      assert :halt in recs
    end

    test "returns atoms not strings" do
      for rec <- Frame.recommendations() do
        assert is_atom(rec)
      end
    end
  end

  # ── recommendation_label/1 ──────────────────────────────────────────

  describe "recommendation_label/1" do
    test "returns Proceed for :proceed" do
      assert Frame.recommendation_label(:proceed) == "Proceed"
    end

    test "returns Proceed with Conditions for :proceed_with_conditions" do
      assert Frame.recommendation_label(:proceed_with_conditions) == "Proceed with Conditions"
    end

    test "returns Halt for :halt" do
      assert Frame.recommendation_label(:halt) == "Halt"
    end

    test "returns non-empty string for all valid recommendations" do
      for rec <- Frame.recommendations() do
        label = Frame.recommendation_label(rec)
        assert is_binary(label)
        assert byte_size(label) > 0
      end
    end
  end

  # ── full round-trip ─────────────────────────────────────────────────

  describe "full serialization round-trip" do
    test "non-osint frame survives to_map -> from_map" do
      map = Frame.to_map(@sample_frame)
      restored = Frame.from_map(map)

      assert restored.case_id == @sample_frame.case_id
      assert restored.engine_version == @sample_frame.engine_version
      assert restored.scoring_hash == @sample_frame.scoring_hash
      assert restored.inputs_hash == @sample_frame.inputs_hash
      assert restored.structural_fragility_score == @sample_frame.structural_fragility_score
      assert restored.reputational_instability_score == @sample_frame.reputational_instability_score
      assert restored.recommendation == @sample_frame.recommendation
      assert restored.insufficiency == @sample_frame.insufficiency
      assert restored.insufficiency_reasons == @sample_frame.insufficiency_reasons
      assert restored.osint_enhanced == @sample_frame.osint_enhanced
      assert restored.findings_hash == nil
      assert restored.osint_findings_summary == nil
    end

    test "osint frame survives to_map -> from_map" do
      map = Frame.to_map(@osint_frame)
      restored = Frame.from_map(map)

      assert restored.case_id == @osint_frame.case_id
      assert restored.osint_enhanced == true
      assert restored.findings_hash == @osint_frame.findings_hash
      assert restored.osint_findings_summary == @osint_frame.osint_findings_summary
    end

    test "double round-trip produces stable results" do
      map1 = Frame.to_map(@sample_frame)
      restored1 = Frame.from_map(map1)
      map2 = Frame.to_map(restored1)
      restored2 = Frame.from_map(map2)

      assert restored1.case_id == restored2.case_id
      assert restored1.recommendation == restored2.recommendation
      assert restored1.structural_fragility_score == restored2.structural_fragility_score
    end
  end
end
