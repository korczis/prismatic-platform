defmodule Prismatic.Evidence.Reference.ReferenceGraphPropertyTest do
  @moduledoc """
  Property-based tests for the core reference-graph invariants the mission
  explicitly calls out: inverse-of-inverse identity, bidirectional edge
  resolution, canonical-id uniqueness under repeated upsert, alias
  uniqueness within a scope, and acyclic hierarchy enforcement. Unit tests
  cover specific examples of each; these generate many varied inputs to
  catch edge cases a hand-picked example would miss.
  """
  use Prismatic.DataCase, async: true
  use ExUnitProperties

  alias Prismatic.Evidence.Reference.{Edge, EdgeType, Node}

  defp unique_canonical_id(prefix) do
    "#{prefix}.#{System.unique_integer([:positive, :monotonic])}"
  end

  defp new_node!(prefix, kind \\ :document) do
    id = unique_canonical_id(prefix)
    {:ok, node} = Node.upsert(%{canonical_id: id, kind: kind, title: id})
    node
  end

  describe "EdgeType.inverse/1 identity" do
    property "inverse(inverse(x)) == x for every registered relationship atom" do
      check all(atom <- member_of(EdgeType.all_relationship_atoms()), max_runs: 50) do
        assert EdgeType.inverse(EdgeType.inverse(atom)) == atom
      end
    end
  end

  describe "bidirectional edge resolution" do
    property "every created edge resolves via both Resolver.outgoing/2 (from source) and Resolver.incoming/2 (from target)" do
      check all(edge_type <- member_of(EdgeType.all_types()), max_runs: 30) do
        a = new_node!("prop.a")
        b = new_node!("prop.b")

        assert {:ok, edge} =
                 Edge.create(%{source_id: a.id, target_id: b.id, edge_type: edge_type})

        outgoing = Prismatic.Evidence.Reference.Resolver.outgoing(a.id)
        incoming = Prismatic.Evidence.Reference.Resolver.incoming(b.id)

        assert Enum.any?(outgoing, &(&1.id == edge.id))
        assert Enum.any?(incoming, &(&1.id == edge.id))
      end
    end
  end

  describe "canonical id uniqueness" do
    property "repeated upsert with the same canonical_id never creates a second row, regardless of what else changes" do
      check all(
              title1 <- string(:alphanumeric, min_length: 1, max_length: 20),
              title2 <- string(:alphanumeric, min_length: 1, max_length: 20),
              max_runs: 30
            ) do
        canonical_id = unique_canonical_id("prop.upsert")

        {:ok, first} = Node.upsert(%{canonical_id: canonical_id, kind: :document, title: title1})
        {:ok, second} = Node.upsert(%{canonical_id: canonical_id, kind: :document, title: title2})

        assert first.id == second.id
        assert second.title == title2
      end
    end
  end

  describe "alias uniqueness within a scope" do
    property "an alias can resolve to at most one node within a given scope" do
      check all(
              scope <- string(:alphanumeric, min_length: 1, max_length: 12),
              max_runs: 20
            ) do
        alias_value = unique_canonical_id("prop.alias")
        node_a = new_node!("prop.alias.a")
        node_b = new_node!("prop.alias.b")

        assert {:ok, _} = Node.add_alias(node_a, alias_value, scope: scope)
        assert {:error, _changeset} = Node.add_alias(node_b, alias_value, scope: scope)

        assert Node.resolve(alias_value, scope: scope).id == node_a.id
      end
    end
  end

  describe "acyclic hierarchy enforcement" do
    property "a chain of :forbidden-policy edges can never be closed into a cycle" do
      forbidden_types =
        Enum.filter(EdgeType.all_types(), &(EdgeType.cycle_policy(&1) == :forbidden))

      check all(
              edge_type <- member_of(forbidden_types),
              chain_length <- integer(2..5),
              max_runs: 20
            ) do
        nodes = for _ <- 1..chain_length, do: new_node!("prop.chain")

        nodes
        |> Enum.zip(tl(nodes))
        |> Enum.each(fn {from, to} ->
          assert {:ok, _} =
                   Edge.create(%{source_id: from.id, target_id: to.id, edge_type: edge_type})
        end)

        last = List.last(nodes)
        first = List.first(nodes)

        assert {:error, %Prismatic.Evidence.Reference.Error{code: :forbidden_cycle}} =
                 Edge.create(%{source_id: last.id, target_id: first.id, edge_type: edge_type})
      end
    end
  end
end
