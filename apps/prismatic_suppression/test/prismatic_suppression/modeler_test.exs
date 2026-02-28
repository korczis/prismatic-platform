defmodule PrismaticSuppression.ModelerTest do
  use ExUnit.Case, async: true

  alias PrismaticSuppression.Modeler

  defp base_system do
    %{
      interpretations: [%{id: "i1"}, %{id: "i2"}],
      bifurcations: [%{id: "b1"}],
      narratives: [%{id: "n1", strength: 1.0}]
    }
  end

  # ---------------------------------------------------------------------------
  # supported_scenarios/0
  # ---------------------------------------------------------------------------

  describe "supported_scenarios/0" do
    test "returns a list of atoms" do
      scenarios = Modeler.supported_scenarios()
      assert is_list(scenarios)
      assert Enum.all?(scenarios, &is_atom/1)
    end

    test "includes all eight known scenarios" do
      scenarios = Modeler.supported_scenarios()
      assert :visibility_reduction in scenarios
      assert :narrative_monopoly in scenarios
      assert :bifurcation_erasure in scenarios
      assert :plurality_collapse in scenarios
      assert :normalization_pressure in scenarios
      assert :consensus_manufacturing in scenarios
      assert :overton_manipulation in scenarios
      assert :alternative_hiding in scenarios
    end
  end

  # ---------------------------------------------------------------------------
  # model/3
  # ---------------------------------------------------------------------------

  describe "model/3" do
    test "succeeds for each supported scenario" do
      for scenario <- Modeler.supported_scenarios() do
        assert {:ok, result} = Modeler.model(base_system(), scenario)
        assert result.scenario == scenario
        assert is_list(result.pathways)
        assert is_map(result.impact_assessment)
        assert is_list(result.counterfactuals)
        assert is_list(result.defense_strategies)
      end
    end

    test "returns error for unsupported scenario" do
      assert {:error, {:unsupported_scenario, :nonexistent}} =
               Modeler.model(base_system(), :nonexistent)
    end

    test "marks metadata as research_only with system_modified false" do
      assert {:ok, result} = Modeler.model(base_system(), :narrative_monopoly)
      assert result.metadata.mode == :research_only
      assert result.metadata.system_modified == false
    end

    test "includes depth in metadata" do
      assert {:ok, result} = Modeler.model(base_system(), :visibility_reduction, depth: :deep)
      assert result.metadata.depth == :deep
    end

    test "can disable pathways" do
      assert {:ok, result} = Modeler.model(base_system(), :narrative_monopoly, pathways: false)
      assert result.pathways == []
    end

    test "can disable counterfactuals" do
      assert {:ok, result} =
               Modeler.model(base_system(), :narrative_monopoly, counterfactuals: false)

      assert result.counterfactuals == []
    end

    test "can disable defenses" do
      assert {:ok, result} = Modeler.model(base_system(), :narrative_monopoly, defenses: false)
      assert result.defense_strategies == []
    end

    test "counterfactuals include four standard scenarios" do
      assert {:ok, result} = Modeler.model(base_system(), :visibility_reduction)
      cf_ids = Enum.map(result.counterfactuals, & &1.id)
      assert "cf_early_detection" in cf_ids
      assert "cf_mid_intervention" in cf_ids
      assert "cf_late_detection" in cf_ids
      assert "cf_no_intervention" in cf_ids
    end

    test "defense strategies include at least monitoring and diversity protection" do
      assert {:ok, result} = Modeler.model(base_system(), :visibility_reduction)
      def_ids = Enum.map(result.defense_strategies, & &1.id)
      assert "def_monitoring" in def_ids
      assert "def_diversity_protection" in def_ids
      assert "def_transparency" in def_ids
    end

    test "narrative_monopoly scenario includes extra narrative diversity defense" do
      assert {:ok, result} = Modeler.model(base_system(), :narrative_monopoly)
      def_ids = Enum.map(result.defense_strategies, & &1.id)
      assert "def_narrative_diversity" in def_ids
    end

    test "bifurcation_erasure scenario includes bifurcation preservation defense" do
      assert {:ok, result} = Modeler.model(base_system(), :bifurcation_erasure)
      def_ids = Enum.map(result.defense_strategies, & &1.id)
      assert "def_bifurcation_preservation" in def_ids
    end

    test "does not mutate the original system" do
      system = base_system()
      original_keys = Map.keys(system)
      assert {:ok, _} = Modeler.model(system, :visibility_reduction)
      assert Map.keys(system) == original_keys
    end
  end

  # ---------------------------------------------------------------------------
  # analyze_pathways/3
  # ---------------------------------------------------------------------------

  describe "analyze_pathways/3" do
    test "returns pathways for valid scenario" do
      assert {:ok, pathways} = Modeler.analyze_pathways(base_system(), :visibility_reduction)
      assert is_list(pathways)
      assert length(pathways) > 0
    end

    test "pathways have correct scenario field" do
      assert {:ok, pathways} = Modeler.analyze_pathways(base_system(), :narrative_monopoly)

      for pathway <- pathways do
        assert pathway.scenario == :narrative_monopoly
      end
    end

    test "visibility_reduction deep pathway has five stages" do
      assert {:ok, pathways} =
               Modeler.analyze_pathways(base_system(), :visibility_reduction, depth: :deep)

      pathway = hd(pathways)
      assert length(pathway.stages) == 5
    end

    test "visibility_reduction standard pathway has three stages" do
      assert {:ok, pathways} =
               Modeler.analyze_pathways(base_system(), :visibility_reduction, depth: :standard)

      pathway = hd(pathways)
      assert length(pathway.stages) == 3
    end

    test "visibility_reduction surface pathway has one stage" do
      assert {:ok, pathways} =
               Modeler.analyze_pathways(base_system(), :visibility_reduction, depth: :surface)

      pathway = hd(pathways)
      assert length(pathway.stages) == 1
    end

    test "returns error for unsupported scenario" do
      assert {:error, {:unsupported_scenario, :fake}} =
               Modeler.analyze_pathways(base_system(), :fake)
    end

    test "all pathways include detection_points and intervention_opportunities" do
      for scenario <- Modeler.supported_scenarios() do
        assert {:ok, pathways} = Modeler.analyze_pathways(base_system(), scenario)

        for pathway <- pathways do
          assert Map.has_key?(pathway, :detection_points)
          assert Map.has_key?(pathway, :intervention_opportunities)
          assert is_list(pathway.detection_points)
          assert is_list(pathway.intervention_opportunities)
        end
      end
    end
  end

  # ---------------------------------------------------------------------------
  # simulate_impact/3
  # ---------------------------------------------------------------------------

  describe "simulate_impact/3" do
    test "returns impact assessment for valid scenario" do
      assert {:ok, impact} = Modeler.simulate_impact(base_system(), :narrative_monopoly)
      assert is_map(impact)
      assert Map.has_key?(impact, :severity)
      assert Map.has_key?(impact, :affected_entities)
      assert Map.has_key?(impact, :projected_outcomes)
    end

    test "plurality_collapse has critical severity" do
      assert {:ok, impact} = Modeler.simulate_impact(base_system(), :plurality_collapse)
      assert impact.severity == :critical
    end

    test "bifurcation_erasure has high severity" do
      assert {:ok, impact} = Modeler.simulate_impact(base_system(), :bifurcation_erasure)
      assert impact.severity == :high
    end

    test "includes reversibility and detection difficulty" do
      assert {:ok, impact} = Modeler.simulate_impact(base_system(), :consensus_manufacturing)
      assert impact.reversibility in [:low, :medium, :high]
      assert impact.detection_difficulty in [:low, :medium, :high]
    end

    test "returns error for unsupported scenario" do
      assert {:error, {:unsupported_scenario, :invalid}} =
               Modeler.simulate_impact(base_system(), :invalid)
    end
  end

  # ---------------------------------------------------------------------------
  # analyze_counterfactuals/3
  # ---------------------------------------------------------------------------

  describe "analyze_counterfactuals/3" do
    test "returns four counterfactual scenarios" do
      assert {:ok, counterfactuals} =
               Modeler.analyze_counterfactuals(base_system(), :narrative_monopoly)

      assert length(counterfactuals) == 4
    end

    test "counterfactuals cover early, mid, late, and no intervention" do
      assert {:ok, cfs} = Modeler.analyze_counterfactuals(base_system(), :visibility_reduction)
      points = Enum.map(cfs, & &1.intervention_point)
      assert :early in points
      assert :mid in points
      assert :late in points
      assert :none in points
    end

    test "projected_outcome degrades from early to no intervention" do
      assert {:ok, cfs} = Modeler.analyze_counterfactuals(base_system(), :visibility_reduction)

      early = Enum.find(cfs, fn cf -> cf.intervention_point == :early end)
      none = Enum.find(cfs, fn cf -> cf.intervention_point == :none end)

      assert early.projected_outcome.suppression_prevented >
               none.projected_outcome.suppression_prevented
    end

    test "returns error for unsupported scenario" do
      assert {:error, {:unsupported_scenario, :bad}} =
               Modeler.analyze_counterfactuals(base_system(), :bad)
    end
  end

  # ---------------------------------------------------------------------------
  # generate_defenses/2
  # ---------------------------------------------------------------------------

  describe "generate_defenses/2" do
    test "returns defense strategies for valid scenario" do
      assert {:ok, defenses} = Modeler.generate_defenses(:visibility_reduction)
      assert is_list(defenses)
      assert length(defenses) >= 3
    end

    test "each defense has required fields" do
      assert {:ok, defenses} = Modeler.generate_defenses(:narrative_monopoly)

      for defense <- defenses do
        assert Map.has_key?(defense, :id)
        assert Map.has_key?(defense, :name)
        assert Map.has_key?(defense, :description)
        assert Map.has_key?(defense, :effectiveness)
        assert Map.has_key?(defense, :implementation_complexity)
        assert Map.has_key?(defense, :implementation_steps)
        assert is_list(defense.implementation_steps)
        assert is_number(defense.effectiveness)
        assert defense.effectiveness >= 0.0
        assert defense.effectiveness <= 1.0
      end
    end

    test "returns error for unsupported scenario" do
      assert {:error, {:unsupported_scenario, :nope}} = Modeler.generate_defenses(:nope)
    end
  end
end
