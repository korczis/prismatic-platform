defmodule PrismaticNabla.Connectors.DarkOpsConnectorTest do
  use ExUnit.Case, async: true

  alias PrismaticNabla.Connectors.DarkOpsConnector

  describe "should_activate?/1" do
    test "returns :stable for stable analysis" do
      analysis = %{
        attractor_class: :stable,
        nabla_infinity_detected: false,
        contradiction_density: 0.1,
        paradox_count: 2,
        confidence: 0.9
      }

      assert DarkOpsConnector.should_activate?(analysis) == :stable
    end

    test "returns {:activate, :critical} for critical attractor with high confidence" do
      analysis = %{
        attractor_class: :critical,
        nabla_infinity_detected: true,
        contradiction_density: 0.5,
        paradox_count: 8,
        confidence: 0.85
      }

      assert {:activate, :critical} = DarkOpsConnector.should_activate?(analysis)
    end

    test "returns {:activate, :chaotic} for chaotic with nabla infinity" do
      analysis = %{
        attractor_class: :chaotic,
        nabla_infinity_detected: true,
        contradiction_density: 0.4,
        paradox_count: 6,
        confidence: 0.7
      }

      assert {:activate, :chaotic} = DarkOpsConnector.should_activate?(analysis)
    end

    test "returns {:monitor, _} for high contradiction density" do
      analysis = %{
        attractor_class: :unknown,
        nabla_infinity_detected: false,
        contradiction_density: 0.4,
        paradox_count: 2,
        confidence: 0.6
      }

      assert {:monitor, :unknown} = DarkOpsConnector.should_activate?(analysis)
    end

    test "returns {:monitor, _} for high paradox count" do
      analysis = %{
        attractor_class: :unknown,
        nabla_infinity_detected: false,
        contradiction_density: 0.1,
        paradox_count: 8,
        confidence: 0.6
      }

      assert {:monitor, :unknown} = DarkOpsConnector.should_activate?(analysis)
    end
  end

  describe "recommend_interventions/1" do
    test "generates structural interventions for critical attractor" do
      analysis = %{
        attractor_class: :critical,
        nabla_infinity_detected: true,
        contradiction_density: 0.5,
        paradox_count: 8,
        crisis_patterns: [],
        decision_topology: %{},
        confidence: 0.85,
        level_outputs: %{},
        recommendations: []
      }

      {:ok, interventions} = DarkOpsConnector.recommend_interventions(analysis)

      assert length(interventions) > 0
      assert Enum.any?(interventions, &(&1.type == :structural_reform))
    end

    test "includes contraindicated actions for nabla infinity" do
      analysis = %{
        attractor_class: :chaotic,
        nabla_infinity_detected: true,
        contradiction_density: 0.4,
        paradox_count: 6,
        crisis_patterns: [],
        decision_topology: %{},
        confidence: 0.7,
        level_outputs: %{},
        recommendations: []
      }

      {:ok, interventions} = DarkOpsConnector.recommend_interventions(analysis)

      contraindicated = Enum.filter(interventions, & &1.contraindicated)
      assert length(contraindicated) > 0
      assert Enum.any?(contraindicated, &(&1.type == :incremental_optimization))
    end

    test "adds communication reduction for chaotic states" do
      analysis = %{
        attractor_class: :chaotic,
        nabla_infinity_detected: false,
        contradiction_density: 0.2,
        paradox_count: 3,
        crisis_patterns: [],
        decision_topology: %{},
        confidence: 0.6,
        level_outputs: %{},
        recommendations: []
      }

      {:ok, interventions} = DarkOpsConnector.recommend_interventions(analysis)

      assert Enum.any?(interventions, &(&1.type == :communication_reduction))
    end
  end

  describe "get_contradictions/1" do
    test "extracts contradictions from level 4 output" do
      contradictions = [
        %{belief_a_id: "b1", belief_b_id: "b2", type: :logical},
        %{belief_a_id: "b3", belief_b_id: "b4", type: :semantic}
      ]

      analysis = %{
        level_outputs: %{4 => %{contradictions: contradictions}}
      }

      result = DarkOpsConnector.get_contradictions(analysis)
      assert length(result) == 2
    end

    test "returns empty list when no level 4 output" do
      analysis = %{level_outputs: %{}}
      assert DarkOpsConnector.get_contradictions(analysis) == []
    end
  end

  describe "get_paradoxes/1" do
    test "extracts paradoxes from level 7 output" do
      paradoxes = [
        %{id: "p1", type: :logical, tension_score: 0.8},
        %{id: "p2", type: :practical, tension_score: 0.6}
      ]

      analysis = %{
        level_outputs: %{7 => %{paradoxes: paradoxes}}
      }

      result = DarkOpsConnector.get_paradoxes(analysis)
      assert length(result) == 2
    end
  end

  describe "get_patterns/1" do
    test "extracts patterns from level 11 output" do
      patterns = [
        %{type: :escalation_spiral, severity: :critical},
        %{type: :communication_breakdown, severity: :high}
      ]

      analysis = %{
        level_outputs: %{11 => %{patterns: patterns}}
      }

      result = DarkOpsConnector.get_patterns(analysis)
      assert length(result) == 2
    end
  end

  describe "connect_level/3" do
    test "rejects invalid Dark Ops levels" do
      assert {:error, {:invalid_dark_ops_level, 1, _}} =
               DarkOpsConnector.connect_level(1, %{}, %{})

      assert {:error, {:invalid_dark_ops_level, 3, _}} =
               DarkOpsConnector.connect_level(3, %{}, %{})
    end
  end
end
