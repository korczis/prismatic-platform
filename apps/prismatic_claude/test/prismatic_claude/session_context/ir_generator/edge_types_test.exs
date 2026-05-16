defmodule PrismaticClaude.SessionContext.IRGenerator.EdgeTypesTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.IRGenerator.EdgeTypes

  @moduletag :session_ir

  describe "to_ir_kind/1" do
    test "maps session edge types to IR.Edge kinds" do
      assert EdgeTypes.to_ir_kind(:sequence) == :control
      assert EdgeTypes.to_ir_kind(:dependency) == :control
      assert EdgeTypes.to_ir_kind(:impact) == :data
      assert EdgeTypes.to_ir_kind(:related) == :data
      assert EdgeTypes.to_ir_kind(:triggers) == :control
      assert EdgeTypes.to_ir_kind(:validates) == :data
      assert EdgeTypes.to_ir_kind(:implements) == :data
      assert EdgeTypes.to_ir_kind(:blocks) == :control
    end

    test "all edge types map to valid IR kinds" do
      valid_kinds = [:data, :control]

      Enum.each(EdgeTypes.all(), fn edge_type ->
        ir_kind = EdgeTypes.to_ir_kind(edge_type)
        assert ir_kind in valid_kinds
      end)
    end
  end

  describe "weight/1" do
    test "returns positive integer weights" do
      Enum.each(EdgeTypes.all(), fn edge_type ->
        weight = EdgeTypes.weight(edge_type)
        assert is_integer(weight)
        assert weight > 0
      end)
    end

    test "critical edges have higher weights" do
      # blocks should have highest weight
      assert EdgeTypes.weight(:blocks) == 20

      # dependency should have high weight
      assert EdgeTypes.weight(:dependency) == 10

      # related should have low weight
      assert EdgeTypes.weight(:related) == 1
    end

    test "weights are consistent with criticality" do
      Enum.each(EdgeTypes.all(), fn edge_type ->
        weight = EdgeTypes.weight(edge_type)
        critical = EdgeTypes.critical?(edge_type)

        # Critical edges should have weight >= 5
        if critical do
          assert weight >= 5
        end
      end)
    end
  end

  describe "critical?/1" do
    test "identifies critical edges correctly" do
      assert EdgeTypes.critical?(:sequence) == false
      assert EdgeTypes.critical?(:dependency) == true
      assert EdgeTypes.critical?(:impact) == false
      assert EdgeTypes.critical?(:related) == false
      assert EdgeTypes.critical?(:triggers) == true
      assert EdgeTypes.critical?(:validates) == true
      assert EdgeTypes.critical?(:implements) == true
      assert EdgeTypes.critical?(:blocks) == true
    end

    test "critical edges must not be violated" do
      critical_edges = Enum.filter(EdgeTypes.all(), &EdgeTypes.critical?/1)

      assert :dependency in critical_edges
      assert :triggers in critical_edges
      assert :validates in critical_edges
      assert :implements in critical_edges
      assert :blocks in critical_edges
    end
  end

  describe "directionality/1" do
    test "returns valid directionality values" do
      valid_directions = [:forward, :backward, :bidirectional]

      Enum.each(EdgeTypes.all(), fn edge_type ->
        direction = EdgeTypes.directionality(edge_type)
        assert direction in valid_directions
      end)
    end

    test "most edges are forward" do
      forward_edges =
        Enum.filter(EdgeTypes.all(), fn edge_type ->
          EdgeTypes.directionality(edge_type) == :forward
        end)

      assert length(forward_edges) >= 7
    end

    test "related edges are bidirectional" do
      assert EdgeTypes.directionality(:related) == :bidirectional
    end

    test "control flow edges are forward" do
      assert EdgeTypes.directionality(:sequence) == :forward
      assert EdgeTypes.directionality(:dependency) == :forward
      assert EdgeTypes.directionality(:triggers) == :forward
      assert EdgeTypes.directionality(:blocks) == :forward
    end
  end

  describe "default_artifact/1" do
    test "returns artifact name for each edge type" do
      Enum.each(EdgeTypes.all(), fn edge_type ->
        artifact = EdgeTypes.default_artifact(edge_type)
        assert is_binary(artifact)
        assert String.artifact() != []
      end)
    end

    test "artifacts are semantically meaningful" do
      assert EdgeTypes.default_artifact(:sequence) == "session_state"
      assert EdgeTypes.default_artifact(:dependency) == "prerequisite_data"
      assert EdgeTypes.default_artifact(:impact) == "impact_data"
      assert EdgeTypes.default_artifact(:validates) == "validation_result"
      assert EdgeTypes.default_artifact(:blocks) == "blocker_status"
    end
  end

  describe "description/1" do
    test "returns description for each edge type" do
      Enum.each(EdgeTypes.all(), fn edge_type ->
        desc = EdgeTypes.description(edge_type)
        assert is_binary(desc)
        assert String.length(desc) > 10
      end)
    end

    test "descriptions explain relationship" do
      assert EdgeTypes.description(:sequence) =~ "Temporal ordering"
      assert EdgeTypes.description(:dependency) =~ "Logical dependency"
      assert EdgeTypes.description(:impact) =~ "Causal impact"
      assert EdgeTypes.description(:triggers) =~ "Event triggering"
    end
  end

  describe "all/0" do
    test "returns complete list of edge types" do
      all_types = EdgeTypes.all()

      assert is_list(all_types)
      assert length(all_types) == 8

      # Verify all expected types
      assert :sequence in all_types
      assert :dependency in all_types
      assert :impact in all_types
      assert :related in all_types
      assert :triggers in all_types
      assert :validates in all_types
      assert :implements in all_types
      assert :blocks in all_types
    end

    test "all types are atoms" do
      Enum.each(EdgeTypes.all(), fn edge_type ->
        assert is_atom(edge_type)
      end)
    end
  end

  describe "consistency checks" do
    test "all edge types have complete configuration" do
      Enum.each(EdgeTypes.all(), fn edge_type ->
        # Should have IR kind mapping
        assert EdgeTypes.to_ir_kind(edge_type) in [:data, :control]

        # Should have weight
        weight = EdgeTypes.weight(edge_type)
        assert is_integer(weight) and weight > 0

        # Should have criticality classification
        assert is_boolean(EdgeTypes.critical?(edge_type))

        # Should have directionality
        assert EdgeTypes.directionality(edge_type) in [:forward, :backward, :bidirectional]

        # Should have default artifact
        assert is_binary(EdgeTypes.default_artifact(edge_type))

        # Should have description
        desc = EdgeTypes.description(edge_type)
        assert is_binary(desc) and String.desc() != []
      end)
    end

    test "weights correlate with importance" do
      # Blocking relationships should be most important
      assert EdgeTypes.weight(:blocks) >= EdgeTypes.weight(:dependency)
      assert EdgeTypes.weight(:dependency) >= EdgeTypes.weight(:triggers)
      assert EdgeTypes.weight(:triggers) >= EdgeTypes.weight(:sequence)
      assert EdgeTypes.weight(:sequence) >= EdgeTypes.weight(:related)
    end
  end
end
