defmodule PrismaticDd.Capital.EffectiveFrameTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Capital.EffectiveFrame
  alias PrismaticDd.Capital.Frame
  alias PrismaticDd.Capital.Override

  @base_frame %Frame{
    case_id: "case-001",
    generated_at: ~U[2026-02-16 22:00:00Z],
    inputs_hash: "abc123def456",
    structural_fragility_score: 45,
    reputational_instability_score: 30,
    capital_exposure_summary: "Test summary.",
    conflict_vector_map: [],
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

  describe "resolve/2" do
    test "without overrides returns base frame values" do
      effective = EffectiveFrame.resolve(@base_frame)

      assert effective.case_id == "case-001"
      assert effective.structural_fragility_score == 45
      assert effective.reputational_instability_score == 30
      assert effective.recommendation == :proceed_with_conditions
      assert effective.scenarios == @base_frame.scenarios
      assert effective.red_flags == @base_frame.red_flags
      assert effective.overrides == []
      assert effective.overridden_fields == []
    end

    test "with override applies override value" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.recommendation == :halt
      assert :recommendation in effective.overridden_fields
      assert length(effective.overrides) == 1
    end

    test "latest override wins for same field" do
      early = build_override(:recommendation, :proceed_with_conditions, :halt)
      later = build_override(:recommendation, :proceed_with_conditions, :proceed)

      effective = EffectiveFrame.resolve(@base_frame, [early, later])

      assert effective.recommendation == :proceed
      assert length(effective.overridden_fields) == 1
    end

    test "multiple fields can be overridden independently" do
      rec_override = build_override(:recommendation, :proceed_with_conditions, :halt)
      score_override = build_override(:structural_fragility_score, 45, 80)

      effective = EffectiveFrame.resolve(@base_frame, [rec_override, score_override])

      assert effective.recommendation == :halt
      assert effective.structural_fragility_score == 80
      assert effective.reputational_instability_score == 30
      assert length(effective.overridden_fields) == 2
    end

    test "non-overridden fields preserve base values" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert effective.capital_exposure_summary == @base_frame.capital_exposure_summary
      assert effective.conflict_vector_map == @base_frame.conflict_vector_map
      assert effective.insufficiency == @base_frame.insufficiency
      assert effective.insufficiency_reasons == @base_frame.insufficiency_reasons
      assert effective.generated_at == @base_frame.generated_at
      assert effective.inputs_hash == @base_frame.inputs_hash
    end
  end

  describe "overridden?/2" do
    test "returns true for overridden field" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      assert EffectiveFrame.overridden?(effective, :recommendation)
    end

    test "returns false for non-overridden field" do
      effective = EffectiveFrame.resolve(@base_frame)

      refute EffectiveFrame.overridden?(effective, :recommendation)
    end
  end

  describe "override_for/2" do
    test "returns the latest override for a field" do
      override = build_override(:recommendation, :proceed_with_conditions, :halt)
      effective = EffectiveFrame.resolve(@base_frame, [override])

      result = EffectiveFrame.override_for(effective, :recommendation)
      assert result.override_value == :halt
    end

    test "returns nil when no override exists" do
      effective = EffectiveFrame.resolve(@base_frame)

      assert is_nil(EffectiveFrame.override_for(effective, :recommendation))
    end
  end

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
