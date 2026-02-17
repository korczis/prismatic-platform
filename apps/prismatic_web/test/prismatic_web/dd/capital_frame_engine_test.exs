defmodule PrismaticWeb.DD.CapitalFrameEngineTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.DD.Capital.CapitalCase
  alias PrismaticWeb.DD.Capital.CapitalFrame
  alias PrismaticWeb.DD.Capital.CapitalIntake
  alias PrismaticWeb.DD.Capital.EvidenceRef
  alias PrismaticWeb.DD.CapitalFrameEngine

  describe "generate/1" do
    test "generates deterministic frame from capital case" do
      case = create_test_case()

      assert {:ok, frame1} = CapitalFrameEngine.generate(case)
      assert {:ok, frame2} = CapitalFrameEngine.generate(case)

      # Deterministic: same inputs produce identical results
      assert frame1.inputs_hash == frame2.inputs_hash
      assert frame1.structural_fragility_score == frame2.structural_fragility_score
      assert frame1.reputational_instability_score == frame2.reputational_instability_score
      assert frame1.recommendation == frame2.recommendation
      assert length(frame1.scenarios) == length(frame2.scenarios)
      assert length(frame1.red_flags) == length(frame2.red_flags)
    end

    test "different inputs produce different frames" do
      case1 = create_test_case()
      case2 = create_test_case(%{target_entity: "Different Company"})

      assert {:ok, frame1} = CapitalFrameEngine.generate(case1)
      assert {:ok, frame2} = CapitalFrameEngine.generate(case2)

      # Different inputs produce different hashes and potentially different scores
      assert frame1.inputs_hash != frame2.inputs_hash
    end

    test "generates frame with all required fields" do
      case = create_test_case()

      assert {:ok, frame} = CapitalFrameEngine.generate(case)

      assert frame.case_id == case.id
      assert %DateTime{} = frame.generated_at
      assert is_binary(frame.inputs_hash)
      assert frame.structural_fragility_score in 0..100
      assert frame.reputational_instability_score in 0..100
      assert is_map(frame.conflict_vector_map)
      assert length(frame.scenarios) == 3
      assert is_list(frame.red_flags)
      assert frame.recommendation in [:proceed, :proceed_with_conditions, :halt]
      assert is_boolean(frame.insufficiency)
      assert is_list(frame.insufficiency_reasons)
    end

    test "generates three scenarios with correct types" do
      case = create_test_case()

      assert {:ok, frame} = CapitalFrameEngine.generate(case)

      scenario_types = Enum.map(frame.scenarios, & &1.type)
      assert :conservative in scenario_types
      assert :realistic in scenario_types
      assert :stress in scenario_types
    end

    test "each scenario has required fields" do
      case = create_test_case()

      assert {:ok, frame} = CapitalFrameEngine.generate(case)

      for scenario <- frame.scenarios do
        assert scenario.type in [:conservative, :realistic, :stress]
        assert is_binary(scenario.title)
        assert is_list(scenario.bullets)
        assert length(scenario.bullets) > 0
        # probability_hint is optional
      end
    end

    test "red flags have required structure" do
      # Create case likely to generate red flags
      case =
        create_test_case(%{
          # Should trigger red flag
          key_people: [],
          # Should trigger red flag
          urgency_level: :critical,
          # Too short, should trigger red flag
          risk_hypothesis: "Short"
        })

      assert {:ok, frame} = CapitalFrameEngine.generate(case)

      for red_flag <- frame.red_flags do
        assert is_binary(red_flag.name)
        assert red_flag.severity in 1..5
        assert is_list(red_flag.evidence_refs)
        assert length(red_flag.evidence_refs) > 0
      end
    end

    test "structural fragility scoring heuristics" do
      # Test various scenarios that should affect structural scoring
      base_case = create_test_case()
      {:ok, base_frame} = CapitalFrameEngine.generate(base_case)

      # No key people should increase structural risk
      no_people_case = create_test_case(%{key_people: []})
      {:ok, no_people_frame} = CapitalFrameEngine.generate(no_people_case)
      assert no_people_frame.structural_fragility_score > base_frame.structural_fragility_score

      # Critical urgency should increase structural risk
      critical_case = create_test_case(%{urgency_level: :critical})
      {:ok, critical_frame} = CapitalFrameEngine.generate(critical_case)
      assert critical_frame.structural_fragility_score > base_frame.structural_fragility_score

      # Large deal size should increase structural risk
      large_deal_case = create_test_case(%{deal_size_range: :over_50m})
      {:ok, large_deal_frame} = CapitalFrameEngine.generate(large_deal_case)
      assert large_deal_frame.structural_fragility_score > base_frame.structural_fragility_score
    end

    test "reputational instability scoring heuristics" do
      base_case = create_test_case()
      {:ok, base_frame} = CapitalFrameEngine.generate(base_case)

      # "Other" deal type should increase reputational risk
      other_deal_case = create_test_case(%{deal_type: :other})
      {:ok, other_deal_frame} = CapitalFrameEngine.generate(other_deal_case)
      assert other_deal_frame.reputational_instability_score > base_frame.reputational_instability_score

      # Reputation-related keywords in risk hypothesis should increase risk
      reputation_case =
        create_test_case(%{
          risk_hypothesis:
            "This transaction poses significant reputational risks due to potential public media attention and stakeholder concerns."
        })

      {:ok, reputation_frame} = CapitalFrameEngine.generate(reputation_case)
      assert reputation_frame.reputational_instability_score > base_frame.reputational_instability_score
    end

    test "recommendation logic based on scores" do
      # Low risk case should recommend proceed
      low_risk_case =
        create_test_case(%{
          urgency_level: :low,
          deal_size_range: :range_1_10m,
          key_people: ["John Doe", "Jane Smith"],
          risk_hypothesis:
            "This is a straightforward transaction with well-understood risks and established stakeholders."
        })

      {:ok, low_risk_frame} = CapitalFrameEngine.generate(low_risk_case)
      assert low_risk_frame.recommendation in [:proceed, :proceed_with_conditions]

      # High risk case should recommend halt
      high_risk_case =
        create_test_case(%{
          deal_type: :other,
          urgency_level: :critical,
          key_people: [],
          jurisdiction: "offshore",
          risk_hypothesis: "Critical reputational and structural concerns with significant media attention."
        })

      {:ok, high_risk_frame} = CapitalFrameEngine.generate(high_risk_case)
      assert high_risk_frame.recommendation in [:proceed_with_conditions, :halt]
    end

    test "insufficiency detection" do
      # Case with minimal information should be marked as insufficient
      insufficient_case =
        create_test_case(%{
          key_people: [],
          jurisdiction: "",
          risk_hypothesis: "Too short"
        })

      assert {:ok, frame} = CapitalFrameEngine.generate(insufficient_case)
      assert frame.insufficiency
      assert length(frame.insufficiency_reasons) > 0
    end

    test "conflict vectors generation" do
      # Should generate stakeholder_opacity
      case = create_test_case(%{key_people: []})

      assert {:ok, frame} = CapitalFrameEngine.generate(case)
      assert is_map(frame.conflict_vector_map)
      # Should have detected stakeholder opacity due to no key people
      assert Map.has_key?(frame.conflict_vector_map, :stakeholder_opacity)
    end

    test "handles edge case inputs gracefully" do
      # Test with extreme values
      edge_case =
        create_test_case(%{
          deal_type: :acquisition,
          deal_size_range: :over_50m,
          jurisdiction: "",
          target_entity: "A",
          key_people: [""],
          # Very long
          risk_hypothesis: String.duplicate("A", 500),
          urgency_level: :critical,
          contact_email: "test@example.com"
        })

      # Should not crash and should return valid frame
      assert {:ok, frame} = CapitalFrameEngine.generate(edge_case)
      assert is_binary(frame.inputs_hash)
      assert frame.structural_fragility_score in 0..100
      assert frame.reputational_instability_score in 0..100
    end
  end

  # Helper functions

  defp create_test_case(overrides \\ %{}) do
    {:ok, evidence_ref} = EvidenceRef.new(:dd_case, "test", "intake")

    default_intake = %CapitalIntake{
      deal_type: :acquisition,
      deal_size_range: :range_10_50m,
      jurisdiction: "Czech Republic",
      target_entity: "Test Company s.r.o.",
      key_people: ["Jan Novák", "Marie Svobodová"],
      risk_hypothesis:
        "This acquisition poses potential integration risks due to different corporate cultures and overlapping product lines. Key concerns include customer retention post-acquisition and potential conflicts between management teams. We need to assess governance structures and dependency risks.",
      urgency_level: :medium,
      contact_email: "test@example.com",
      consent_checkbox: true,
      evidence_ref: evidence_ref
    }

    # Apply overrides
    intake =
      Enum.reduce(overrides, default_intake, fn {key, value}, acc ->
        Map.put(acc, key, value)
      end)

    CapitalCase.new(intake, :public)
  end
end
