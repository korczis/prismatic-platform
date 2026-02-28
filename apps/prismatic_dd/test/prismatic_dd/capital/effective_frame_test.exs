defmodule PrismaticDd.Capital.EffectiveFrameTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Capital.EffectiveFrame
  alias PrismaticDd.Capital.Frame
  alias PrismaticDd.Capital.Override

  @base_frame %Frame{
    case_id: "case-001",
    generated_at: ~U[2026-02-16 22:00:00Z],
    engine_version: "1.0.0",
    scoring_hash: "test-scoring-hash",
    inputs_hash: "abc123def456",
    structural_fragility_score: 45,
    reputational_instability_score: 30,
    capital_exposure_summary: "Test summary.",
    conflict_vector_map: [
      %{source: "timeline", target: "thoroughness", type: "resource_constraint", severity: :medium}
    ],
    scenarios: [
      %{type: :conservative, title: "Conservative", probability_hint: "Base", bullets: ["A"]},
      %{type: :realistic, title: "Realistic", probability_hint: "Most likely", bullets: ["B"]},
      %{type: :stress, title: "Stress", probability_hint: "Adverse", bullets: ["C"]}
    ],
    red_flags: [
      %{name: "Flag 1", severity: :medium, evidence_refs: ["ref1"]}
    ],
    recommendation: :proceed_with_conditions,
    insufficiency: false,
    insufficiency_reasons: []
  }

  # ── resolve/2 without overrides ──────────────────────────────────────

  describe "resolve/2 without overrides" do
    test "returns base frame values when no overrides given" do
      effective = EffectiveFrame.resolve(@base_frame)

      assert effective.case_id == "case-001"
      assert effective.inputs_hash == "abc123def456"
      assert effective.generated_at == ~U[2026-02-16 22:00:00Z]
      assert effective.structural_fragility_score == 45
      assert effective.reputational_instability_score == 30
      assert effective.recommendation == :proceed_with_conditions
      assert effective.scenarios == @base_frame.scenarios
      assert effective.red_flags == @base_frame.red_flags
      assert effective.overrides == []
      assert effective.overridden_fields == []
    end

    test "returns base frame values when explicit empty list" do
      effective = EffectiveFrame.resolve(@base_frame, [])

      assert effective.case_id == @base_frame.case_id
      assert effective.overrides == []
      assert effective.overridden_fields == []
    end

    test "preserves non-overridable fields" do
      effective = EffectiveFrame.resolve(@base_frame)

      assert effective.capital_exposure_summary == @base_frame.capital_exposure_summary
      assert effective.conflict_vector_map == @base_frame.conflict_vector_map
      assert effective.insufficiency == @base_frame.insufficiency
      assert effective.insufficiency_reasons == @base_frame.insufficiency_reasons
    end
  end

  # ── resolve/2 with single override ──────────────────────────────────

  describe "resolve/2 with single override" do
    test "applies recommendation override" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.recommendation == :halt
      assert :recommendation in effective.overridden_fields
      assert length(effective.overrides) == 1
    end

    test "applies structural_fragility_score override" do
      override = build_override(:structural_fragility_score, 45, 90)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.structural_fragility_score == 90
      assert :structural_fragility_score in effective.overridden_fields
    end

    test "applies reputational_instability_score override" do
      override = build_override(:reputational_instability_score, 30, 75)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.reputational_instability_score == 75
      assert :reputational_instability_score in effective.overridden_fields
    end

    test "applies red_flags override" do
      new_flags = [
        %{name: "Manual Flag", severity: :critical, evidence_refs: ["analyst review"]}
      ]

      override = build_override(:red_flags, @base_frame.red_flags, new_flags)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.red_flags == new_flags
      assert :red_flags in effective.overridden_fields
    end

    test "applies scenarios override" do
      new_scenarios = [
        %{type: :custom, title: "Custom", probability_hint: "Analyst", bullets: ["Custom bullet"]}
      ]

      override = build_override(:scenarios, @base_frame.scenarios, new_scenarios)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.scenarios == new_scenarios
      assert :scenarios in effective.overridden_fields
    end

    test "non-overridden fields preserve base values" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.structural_fragility_score == @base_frame.structural_fragility_score
      assert effective.reputational_instability_score == @base_frame.reputational_instability_score
      assert effective.scenarios == @base_frame.scenarios
      assert effective.red_flags == @base_frame.red_flags
      assert effective.capital_exposure_summary == @base_frame.capital_exposure_summary
      assert effective.conflict_vector_map == @base_frame.conflict_vector_map
      assert effective.insufficiency == @base_frame.insufficiency
      assert effective.insufficiency_reasons == @base_frame.insufficiency_reasons
    end
  end

  # ── resolve/2 with multiple overrides ───────────────────────────────

  describe "resolve/2 with multiple overrides" do
    test "latest override wins for same field" do
      early = build_override(:recommendation, :proceed_with_conditions, :halt)
      later = build_override(:recommendation, :proceed_with_conditions, :proceed)

      effective = EffectiveFrame.resolve(@base_frame, [early, later])

      assert effective.recommendation == :proceed
      assert length(effective.overridden_fields) == 1
      assert length(effective.overrides) == 2
    end

    test "multiple fields can be overridden independently" do
      rec_override = build_override(:recommendation, :proceed_with_conditions, :halt)
      score_override = build_override(:structural_fragility_score, 45, 80)
      rep_override = build_override(:reputational_instability_score, 30, 60)

      effective = EffectiveFrame.resolve(@base_frame, [rec_override, score_override, rep_override])

      assert effective.recommendation == :halt
      assert effective.structural_fragility_score == 80
      assert effective.reputational_instability_score == 60
      assert length(effective.overridden_fields) == 3
      assert :recommendation in effective.overridden_fields
      assert :structural_fragility_score in effective.overridden_fields
      assert :reputational_instability_score in effective.overridden_fields
    end

    test "all five overridable fields can be overridden simultaneously" do
      overrides = [
        build_override(:recommendation, :proceed_with_conditions, :halt),
        build_override(:structural_fragility_score, 45, 90),
        build_override(:reputational_instability_score, 30, 85),
        build_override(:red_flags, @base_frame.red_flags, []),
        build_override(:scenarios, @base_frame.scenarios, [%{type: :custom, title: "X", probability_hint: "Y", bullets: []}])
      ]

      effective = EffectiveFrame.resolve(@base_frame, overrides)

      assert effective.recommendation == :halt
      assert effective.structural_fragility_score == 90
      assert effective.reputational_instability_score == 85
      assert effective.red_flags == []
      assert length(effective.scenarios) == 1
      assert length(effective.overridden_fields) == 5
    end

    test "three overrides for same field: last one wins" do
      o1 = build_override(:structural_fragility_score, 45, 50)
      o2 = build_override(:structural_fragility_score, 45, 60)
      o3 = build_override(:structural_fragility_score, 45, 99)

      effective = EffectiveFrame.resolve(@base_frame, [o1, o2, o3])

      assert effective.structural_fragility_score == 99
      assert length(effective.overrides) == 3
      assert length(effective.overridden_fields) == 1
    end

    test "overrides for different fields plus multiple for one field" do
      rec1 = build_override(:recommendation, :proceed_with_conditions, :halt)
      rec2 = build_override(:recommendation, :proceed_with_conditions, :proceed)
      score = build_override(:structural_fragility_score, 45, 70)

      effective = EffectiveFrame.resolve(@base_frame, [rec1, rec2, score])

      assert effective.recommendation == :proceed
      assert effective.structural_fragility_score == 70
      assert length(effective.overridden_fields) == 2
      assert length(effective.overrides) == 3
    end
  end

  # ── overridden?/2 ───────────────────────────────────────────────────

  describe "overridden?/2" do
    test "returns true for overridden field" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert EffectiveFrame.overridden?(effective, :recommendation) == true
    end

    test "returns false for non-overridden field" do
      effective = EffectiveFrame.resolve(@base_frame)

      assert EffectiveFrame.overridden?(effective, :recommendation) == false
      assert EffectiveFrame.overridden?(effective, :structural_fragility_score) == false
      assert EffectiveFrame.overridden?(effective, :reputational_instability_score) == false
      assert EffectiveFrame.overridden?(effective, :red_flags) == false
      assert EffectiveFrame.overridden?(effective, :scenarios) == false
    end

    test "returns false for field not in override list even when others are overridden" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      refute EffectiveFrame.overridden?(effective, :structural_fragility_score)
      refute EffectiveFrame.overridden?(effective, :reputational_instability_score)
      refute EffectiveFrame.overridden?(effective, :red_flags)
      refute EffectiveFrame.overridden?(effective, :scenarios)
    end

    test "correctly reports multiple overridden fields" do
      overrides = [
        build_override(:recommendation, :proceed_with_conditions, :halt),
        build_override(:structural_fragility_score, 45, 80),
        build_override(:red_flags, @base_frame.red_flags, [])
      ]

      effective = EffectiveFrame.resolve(@base_frame, overrides)

      assert EffectiveFrame.overridden?(effective, :recommendation)
      assert EffectiveFrame.overridden?(effective, :structural_fragility_score)
      assert EffectiveFrame.overridden?(effective, :red_flags)
      refute EffectiveFrame.overridden?(effective, :reputational_instability_score)
      refute EffectiveFrame.overridden?(effective, :scenarios)
    end
  end

  # ── override_for/2 ──────────────────────────────────────────────────

  describe "override_for/2" do
    test "returns the latest override for a field" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      result = EffectiveFrame.override_for(effective, :recommendation)
      assert result.override_value == :halt
      assert result.field == :recommendation
    end

    test "returns nil when no override exists for field" do
      effective = EffectiveFrame.resolve(@base_frame)

      assert is_nil(EffectiveFrame.override_for(effective, :recommendation))
      assert is_nil(EffectiveFrame.override_for(effective, :structural_fragility_score))
    end

    test "returns nil for non-overridden field even when others are overridden" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert is_nil(EffectiveFrame.override_for(effective, :structural_fragility_score))
    end

    test "returns latest when multiple overrides exist for same field" do
      early = build_override(:recommendation, :proceed_with_conditions, :halt)
      later = build_override(:recommendation, :proceed_with_conditions, :proceed)

      effective = EffectiveFrame.resolve(@base_frame, [early, later])

      result = EffectiveFrame.override_for(effective, :recommendation)
      assert result.override_value == :proceed
    end

    test "returns correct override when multiple fields are overridden" do
      rec_override = build_override(:recommendation, :proceed_with_conditions, :halt)
      score_override = build_override(:structural_fragility_score, 45, 80)

      effective = EffectiveFrame.resolve(@base_frame, [rec_override, score_override])

      rec_result = EffectiveFrame.override_for(effective, :recommendation)
      assert rec_result.override_value == :halt

      score_result = EffectiveFrame.override_for(effective, :structural_fragility_score)
      assert score_result.override_value == 80
    end

    test "returned override has correct struct fields" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      result = EffectiveFrame.override_for(effective, :recommendation)
      assert %Override{} = result
      assert result.case_id == "case-001"
      assert result.author == "analyst@example.com"
      assert is_binary(result.justification)
    end
  end

  # ── struct shape ────────────────────────────────────────────────────

  describe "struct shape" do
    test "effective frame has all expected fields" do
      effective = EffectiveFrame.resolve(@base_frame)

      assert Map.has_key?(effective, :case_id)
      assert Map.has_key?(effective, :inputs_hash)
      assert Map.has_key?(effective, :generated_at)
      assert Map.has_key?(effective, :structural_fragility_score)
      assert Map.has_key?(effective, :reputational_instability_score)
      assert Map.has_key?(effective, :capital_exposure_summary)
      assert Map.has_key?(effective, :conflict_vector_map)
      assert Map.has_key?(effective, :scenarios)
      assert Map.has_key?(effective, :red_flags)
      assert Map.has_key?(effective, :recommendation)
      assert Map.has_key?(effective, :insufficiency)
      assert Map.has_key?(effective, :insufficiency_reasons)
      assert Map.has_key?(effective, :overrides)
      assert Map.has_key?(effective, :overridden_fields)
    end

    test "effective frame is the correct struct type" do
      effective = EffectiveFrame.resolve(@base_frame)
      assert %EffectiveFrame{} = effective
    end
  end

  # ── edge cases ──────────────────────────────────────────────────────

  describe "edge cases" do
    test "override to same value as base still marks field as overridden" do
      # Overriding to the same value should still be tracked
      override = build_override(:recommendation, :proceed_with_conditions, :proceed_with_conditions)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.recommendation == :proceed_with_conditions
      assert EffectiveFrame.overridden?(effective, :recommendation)
    end

    test "override with empty list for red_flags" do
      override = build_override(:red_flags, @base_frame.red_flags, [])
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.red_flags == []
      assert EffectiveFrame.overridden?(effective, :red_flags)
    end

    test "override with empty list for scenarios" do
      override = build_override(:scenarios, @base_frame.scenarios, [])
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.scenarios == []
      assert EffectiveFrame.overridden?(effective, :scenarios)
    end

    test "override score to 0" do
      override = build_override(:structural_fragility_score, 45, 0)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.structural_fragility_score == 0
    end

    test "override score to 100" do
      override = build_override(:structural_fragility_score, 45, 100)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.structural_fragility_score == 100
    end

    test "base frame with empty lists resolves correctly" do
      empty_frame = %Frame{
        case_id: "case-empty",
        generated_at: ~U[2026-01-01 00:00:00Z],
        engine_version: "1.0.0",
        scoring_hash: "hash",
        inputs_hash: "hash",
        structural_fragility_score: 0,
        reputational_instability_score: 0,
        capital_exposure_summary: "",
        conflict_vector_map: [],
        scenarios: [],
        red_flags: [],
        recommendation: :proceed,
        insufficiency: true,
        insufficiency_reasons: ["Everything missing"]
      }

      effective = EffectiveFrame.resolve(empty_frame)

      assert effective.structural_fragility_score == 0
      assert effective.reputational_instability_score == 0
      assert effective.scenarios == []
      assert effective.red_flags == []
      assert effective.recommendation == :proceed
      assert effective.insufficiency == true
      assert effective.insufficiency_reasons == ["Everything missing"]
    end
  end

  # ── helper ──────────────────────────────────────────────────────────

  defp build_override(field, original, value) do
    %Override{
      id: "override-#{:erlang.unique_integer([:positive])}",
      case_id: "case-001",
      inputs_hash: "abc123def456",
      author: "analyst@example.com",
      field: field,
      original_value: original,
      override_value: value,
      justification: "Override justification for testing purposes with adequate length.",
      created_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end
end
