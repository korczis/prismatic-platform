defmodule Prismatic.Evidence.Reference.EdgeTypeTest do
  @moduledoc """
  Tests for the typed relationship registry. The core invariant under test:
  every registered type's inverse is itself registered, and applying
  `inverse/1` twice returns the original type — a broken registry entry
  (typo'd inverse, one-directional registration) would silently desync
  forward/backlink queries, so this is checked exhaustively, not sampled.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.Reference.EdgeType

  describe "registry completeness" do
    test "every forward type's inverse is a known relationship atom (forward or inverse)" do
      for type <- EdgeType.all_types() do
        inverse = EdgeType.inverse(type)

        assert inverse in EdgeType.all_relationship_atoms(),
               "#{type}'s inverse #{inverse} is not a known relationship atom"
      end
    end

    test "inverse of inverse returns the original atom for every registered relationship atom, forward or inverse" do
      for atom <- EdgeType.all_relationship_atoms() do
        assert EdgeType.inverse(EdgeType.inverse(atom)) == atom
      end
    end

    test "inverse/1 works in both directions, not just forward" do
      assert EdgeType.inverse(:parent_of) == :child_of
      assert EdgeType.inverse(:child_of) == :parent_of
    end

    test "all_types/0 returns unique atoms" do
      types = EdgeType.all_types()
      assert length(types) == length(Enum.uniq(types))
    end

    test "all_relationship_atoms/0 includes both forward and inverse atoms, deduplicated" do
      atoms = EdgeType.all_relationship_atoms()
      assert :parent_of in atoms
      assert :child_of in atoms
      assert length(atoms) == length(Enum.uniq(atoms))
    end
  end

  describe "get/1" do
    test "returns the full definition for a registered type" do
      assert %EdgeType{type: :cites, inverse: :cited_by} = EdgeType.get(:cites)
    end

    test "returns nil for an unregistered type" do
      assert EdgeType.get(:not_a_real_type) == nil
    end
  end

  describe "inverse/1" do
    test "raises ArgumentError for an unregistered type" do
      assert_raise ArgumentError, fn -> EdgeType.inverse(:not_a_real_type) end
    end

    test "related_to is self-inverse" do
      assert EdgeType.inverse(:related_to) == :related_to
    end
  end

  describe "valid_type?/1" do
    test "true for registered, false for unregistered" do
      assert EdgeType.valid_type?(:parent_of)
      refute EdgeType.valid_type?(:bogus)
    end
  end

  describe "cycle_policy/1" do
    test "hierarchical types forbid cycles" do
      assert EdgeType.cycle_policy(:parent_of) == :forbidden
      assert EdgeType.cycle_policy(:contains) == :forbidden
    end

    test "generic reference types allow cycles" do
      assert EdgeType.cycle_policy(:references) == :allowed
    end

    test "nil for unregistered type" do
      assert EdgeType.cycle_policy(:bogus) == nil
    end
  end

  describe "hierarchical?/1" do
    test "true only for structural hierarchy types" do
      assert EdgeType.hierarchical?(:parent_of)
      assert EdgeType.hierarchical?(:contains)
      refute EdgeType.hierarchical?(:cites)
    end
  end
end
