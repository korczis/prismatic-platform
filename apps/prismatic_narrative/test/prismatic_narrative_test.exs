defmodule PrismaticNarrativeTest do
  use ExUnit.Case, async: true

  describe "compose/2" do
    test "composes narrative from bifurcation input with branches" do
      input = %{
        type: :bifurcation,
        branches: [
          %{id: "b1", confidence: 0.9, content: "Primary branch", type: :observation},
          %{id: "b2", confidence: 0.6, content: "Alternative branch", type: :observation}
        ]
      }

      assert {:ok, narrative} = PrismaticNarrative.compose(input)
      assert is_binary(narrative.id)
      assert narrative.source_type == :bifurcation
      assert is_list(narrative.primary_line)
      assert length(narrative.primary_line) > 0
      assert is_float(narrative.coherence_score)
      assert narrative.coherence_score >= 0.0
      assert narrative.coherence_score <= 1.0
    end

    test "composes narrative from deduction input" do
      input = %{
        type: :deduction,
        deductions: [
          %{id: "d1", conclusion: "X implies Y", confidence: 0.85, source: "logic_engine"}
        ]
      }

      assert {:ok, narrative} = PrismaticNarrative.compose(input)
      assert narrative.source_type == :deduction
      assert is_list(narrative.primary_line)
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_input} = PrismaticNarrative.compose("not a map")
      assert {:error, :invalid_input} = PrismaticNarrative.compose(42)
      assert {:error, :invalid_input} = PrismaticNarrative.compose(nil)
    end

    test "returns error for map missing required structure" do
      assert {:error, :missing_structure} = PrismaticNarrative.compose(%{foo: :bar})
    end

    test "accepts custom coherence threshold option" do
      input = %{
        type: :bifurcation,
        branches: [
          %{id: "b1", confidence: 0.95, content: "High confidence", type: :statement}
        ]
      }

      assert {:ok, narrative} = PrismaticNarrative.compose(input, coherence_threshold: 0.5)
      assert narrative.coherence_score >= 0.5
    end

    test "accepts temporal scope option" do
      input = %{
        type: :bifurcation,
        branches: [
          %{id: "b1", confidence: 0.8, content: "Test", type: :event}
        ]
      }

      assert {:ok, narrative} = PrismaticNarrative.compose(input, temporal_scope: :past)
      assert narrative.temporal_bounds.scope == :past
    end
  end

  describe "project/3" do
    test "projects a narrative with relative timeline" do
      {:ok, narrative} = build_simple_narrative()
      timeline = {:relative, {7, :days}}

      assert {:ok, projection} = PrismaticNarrative.project(narrative, timeline)
      assert is_binary(projection.id)
      assert projection.source_narrative_id == narrative.id
      assert is_list(projection.trajectories)
      assert length(projection.trajectories) > 0
      assert is_float(projection.stability)
      assert projection.stability >= 0.0
      assert projection.stability <= 1.0
    end

    test "returns error for non-map narrative" do
      assert {:error, :invalid_narrative} =
               PrismaticNarrative.project("not a narrative", {:relative, {1, :days}})
    end

    test "returns error for narrative without primary_line" do
      bad_narrative = %{id: "test", alternatives: []}

      assert {:error, :missing_primary_line} =
               PrismaticNarrative.project(bad_narrative, {:relative, {1, :days}})
    end
  end

  describe "verify_coherence/1" do
    test "verifies coherence of a valid narrative" do
      {:ok, narrative} = build_simple_narrative()

      assert {:ok, report} = PrismaticNarrative.verify_coherence(narrative)
      assert is_float(report.overall_coherence)
      assert report.overall_coherence >= 0.0
      assert report.overall_coherence <= 1.0
      assert is_map(report.dimension_scores)
      assert is_list(report.issues)
      assert is_list(report.recommendations)
      assert %DateTime{} = report.verified_at
    end

    test "returns error for non-map input" do
      assert {:error, :invalid_narrative} = PrismaticNarrative.verify_coherence("not a map")
      assert {:error, :invalid_narrative} = PrismaticNarrative.verify_coherence(123)
    end
  end

  describe "transform/2" do
    test "transforms bifurcation to narrative format" do
      source = %{
        type: :bifurcation,
        branches: [
          %{id: "b1", confidence: 0.8, content: "Branch content", type: :observation}
        ]
      }

      assert {:ok, result} = PrismaticNarrative.transform(source, :narrative)
      assert is_map(result)
    end

    test "transforms source to summary format" do
      source = %{
        type: :bifurcation,
        branches: [
          %{id: "b1", confidence: 0.8, content: "Branch", type: :observation}
        ]
      }

      assert {:ok, summary} = PrismaticNarrative.transform(source, :summary)
      assert summary.type == :summary
      assert is_list(summary.key_points)
    end

    test "transforms source to timeline format" do
      source = %{
        type: :bifurcation,
        branches: [
          %{id: "b1", confidence: 0.7, content: "Event A", type: :event}
        ]
      }

      assert {:ok, timeline} = PrismaticNarrative.transform(source, :timeline)
      assert timeline.type == :timeline
      assert is_list(timeline.events)
    end

    test "transforms source to graph format" do
      source = %{
        type: :bifurcation,
        branches: [
          %{id: "b1", confidence: 0.9, content: "Node A", type: :observation},
          %{id: "b2", confidence: 0.7, content: "Node B", type: :observation}
        ]
      }

      assert {:ok, graph} = PrismaticNarrative.transform(source, :graph)
      assert graph.type == :graph
      assert is_list(graph.nodes)
      assert is_list(graph.edges)
    end

    test "returns error for invalid input" do
      assert {:error, :invalid_input} = PrismaticNarrative.transform("not a map", :narrative)
    end
  end

  describe "version/0" do
    test "returns a version string" do
      version = PrismaticNarrative.version()
      assert is_binary(version)
      assert String.match?(version, ~r/^\d+\.\d+\.\d+/)
    end
  end

  describe "info/0" do
    test "returns module information map" do
      info = PrismaticNarrative.info()
      assert is_map(info)
      assert is_binary(info.version)
      assert info.description == "Narrative Execution Layer"
    end

    test "includes capabilities list" do
      info = PrismaticNarrative.info()
      assert is_list(info.capabilities)
      assert :compose_narratives in info.capabilities
      assert :temporal_projection in info.capabilities
      assert :coherence_verification in info.capabilities
      assert :format_transformation in info.capabilities
    end

    test "includes safety constraints" do
      info = PrismaticNarrative.info()
      assert is_list(info.safety_constraints)
      assert :no_identity_persistence in info.safety_constraints
      assert :no_alternative_suppression in info.safety_constraints
      assert :no_authoritative_sealing in info.safety_constraints
      assert :no_retroactive_modification in info.safety_constraints
    end

    test "includes supported formats" do
      info = PrismaticNarrative.info()
      assert :narrative in info.supported_formats
      assert :summary in info.supported_formats
      assert :timeline in info.supported_formats
      assert :graph in info.supported_formats
    end

    test "includes source types" do
      info = PrismaticNarrative.info()
      assert :bifurcation in info.source_types
      assert :deduction in info.source_types
      assert :epistemic_graph in info.source_types
      assert :belief_network in info.source_types
    end
  end

  # Helpers

  defp build_simple_narrative do
    input = %{
      type: :bifurcation,
      branches: [
        %{
          id: "b1",
          confidence: 0.85,
          content: "Observable pattern detected",
          type: :observation,
          source_ref: "detector_1"
        }
      ]
    }

    PrismaticNarrative.compose(input)
  end
end
