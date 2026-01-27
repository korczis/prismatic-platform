defmodule PrismaticDeduction.GraphTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import StreamData

  doctest PrismaticDeduction.Graph

  alias PrismaticDeduction.{Graph, Claim, Relation}

  setup do
    {:ok, claim1} = Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
    {:ok, claim2} = Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})

    {:ok, claim3} =
      Claim.new(%{id: "c3", subject: :alice, predicate: :name, object: "Alice Smith"})

    {:ok, relation1} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies})
    {:ok, relation2} = Relation.new(%{from_id: "c2", to_id: "c3", type: :requires})
    {:ok, contradiction} = Relation.new(%{from_id: "c1", to_id: "c3", type: :contradicts})

    %{
      claims: [claim1, claim2, claim3],
      relations: [relation1, relation2],
      contradiction: contradiction
    }
  end

  describe "new/1" do
    test "creates empty graph" do
      graph = Graph.new()

      assert graph.claims == %{}
      assert graph.edges_out == %{}
      assert graph.edges_in == %{}
      assert graph.index == %{}
    end

    test "creates graph with custom index" do
      index = %{predicate_index: true}
      graph = Graph.new(index: index)

      assert graph.index == index
    end
  end

  describe "put_claim/2" do
    test "adds claim to empty graph", %{claims: [claim1 | _]} do
      graph = Graph.new()
      updated_graph = Graph.put_claim(graph, claim1)

      assert Graph.has_claim?(updated_graph, "c1")
      assert {:ok, retrieved_claim} = Graph.get_claim(updated_graph, "c1")
      assert retrieved_claim == claim1
    end

    test "is idempotent", %{claims: [claim1 | _]} do
      graph = Graph.new()
      graph1 = Graph.put_claim(graph, claim1)
      graph2 = Graph.put_claim(graph1, claim1)

      assert graph1 == graph2
    end

    test "initializes edge maps", %{claims: [claim1 | _]} do
      graph = Graph.new()
      updated_graph = Graph.put_claim(graph, claim1)

      assert Map.has_key?(updated_graph.edges_out, "c1")
      assert Map.has_key?(updated_graph.edges_in, "c1")
      assert updated_graph.edges_out["c1"] == []
      assert updated_graph.edges_in["c1"] == []
    end
  end

  describe "put_relation/2" do
    test "adds relation between existing claims", %{
      claims: [claim1, claim2 | _],
      relations: [relation1 | _]
    } do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claim1)
      graph = Graph.put_claim(graph, claim2)

      assert {:ok, updated_graph} = Graph.put_relation(graph, relation1)

      # Check outbound edges
      outbound = Graph.outbound_neighbors(updated_graph, "c1")
      assert length(outbound) == 1
      assert List.first(outbound).to_id == "c2"

      # Check inbound edges
      inbound = Graph.inbound_neighbors(updated_graph, "c2")
      assert length(inbound) == 1
      assert List.first(inbound).from_id == "c1"
    end

    test "fails when from_claim does not exist", %{
      claims: [_, claim2 | _],
      relations: [relation1 | _]
    } do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claim2)

      assert {:error, :claim_not_found} = Graph.put_relation(graph, relation1)
    end

    test "fails when to_claim does not exist", %{claims: [claim1 | _], relations: [relation1 | _]} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claim1)

      assert {:error, :claim_not_found} = Graph.put_relation(graph, relation1)
    end

    test "adds symmetric relation for contradicts", %{
      claims: [claim1, _, claim3 | _],
      contradiction: contradiction
    } do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claim1)
      graph = Graph.put_claim(graph, claim3)

      assert {:ok, updated_graph} = Graph.put_relation(graph, contradiction)

      # Check both directions exist
      c1_neighbors = Graph.outbound_neighbors(updated_graph, "c1")
      c3_neighbors = Graph.outbound_neighbors(updated_graph, "c3")

      assert length(c1_neighbors) == 1
      assert length(c3_neighbors) == 1
      assert List.first(c1_neighbors).to_id == "c3"
      assert List.first(c3_neighbors).to_id == "c1"
    end
  end

  describe "get_claim/2" do
    test "returns claim when it exists", %{claims: [claim1 | _]} do
      graph = Graph.new() |> Graph.put_claim(claim1)

      assert {:ok, retrieved_claim} = Graph.get_claim(graph, "c1")
      assert retrieved_claim == claim1
    end

    test "returns error when claim does not exist" do
      graph = Graph.new()

      assert {:error, :not_found} = Graph.get_claim(graph, "nonexistent")
    end
  end

  describe "has_claim?/2" do
    test "returns true when claim exists", %{claims: [claim1 | _]} do
      graph = Graph.new() |> Graph.put_claim(claim1)

      assert Graph.has_claim?(graph, "c1")
    end

    test "returns false when claim does not exist" do
      graph = Graph.new()

      refute Graph.has_claim?(graph, "nonexistent")
    end
  end

  describe "neighbors/2" do
    test "returns both inbound and outbound neighbors", %{
      claims: claims,
      relations: [relation1 | _]
    } do
      graph = Graph.new()

      # Add claims
      graph = Enum.reduce(claims, graph, &Graph.put_claim(&2, &1))

      # Add relation
      {:ok, graph} = Graph.put_relation(graph, relation1)

      # Check neighbors
      c1_neighbors = Graph.neighbors(graph, "c1")
      assert length(c1_neighbors.outbound) == 1
      assert length(c1_neighbors.inbound) == 0

      c2_neighbors = Graph.neighbors(graph, "c2")
      assert length(c2_neighbors.outbound) == 0
      assert length(c2_neighbors.inbound) == 1
    end
  end

  describe "all_claims/1" do
    test "returns all claims in graph", %{claims: [claim1, claim2 | _]} do
      graph = Graph.new()
      graph = Graph.put_claim(graph, claim1)
      graph = Graph.put_claim(graph, claim2)

      all_claims = Graph.all_claims(graph)
      assert length(all_claims) == 2
      assert claim1 in all_claims
      assert claim2 in all_claims
    end
  end

  describe "all_relations/1" do
    test "returns all relations in graph", %{claims: claims, relations: relations} do
      graph = Graph.new()

      # Add claims
      graph = Enum.reduce(claims, graph, &Graph.put_claim(&2, &1))

      # Add relations
      graph =
        Enum.reduce(relations, graph, fn relation, acc_graph ->
          {:ok, updated} = Graph.put_relation(acc_graph, relation)
          updated
        end)

      all_relations = Graph.all_relations(graph)
      assert length(all_relations) == 2
      assert Enum.all?(relations, &(&1 in all_relations))
    end
  end

  describe "claim_count/1 and relation_count/1" do
    test "returns correct counts", %{claims: claims, relations: relations} do
      graph = Graph.new()

      # Empty graph
      assert Graph.claim_count(graph) == 0
      assert Graph.relation_count(graph) == 0

      # Add claims
      graph = Enum.reduce(claims, graph, &Graph.put_claim(&2, &1))
      assert Graph.claim_count(graph) == 3
      assert Graph.relation_count(graph) == 0

      # Add relations
      graph =
        Enum.reduce(relations, graph, fn relation, acc_graph ->
          {:ok, updated} = Graph.put_relation(acc_graph, relation)
          updated
        end)

      assert Graph.claim_count(graph) == 3
      assert Graph.relation_count(graph) == 2
    end
  end

  describe "filter_claims/2" do
    test "filters claims by predicate", %{claims: claims} do
      graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

      age_claims = Graph.filter_claims(graph, fn claim -> claim.predicate == :age end)
      assert length(age_claims) == 2

      name_claims = Graph.filter_claims(graph, fn claim -> claim.predicate == :name end)
      assert length(name_claims) == 1
    end
  end

  describe "filter_relations/2" do
    test "filters relations by type", %{claims: claims, relations: relations} do
      graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

      graph =
        Enum.reduce(relations, graph, fn relation, acc_graph ->
          {:ok, updated} = Graph.put_relation(acc_graph, relation)
          updated
        end)

      implies_relations = Graph.filter_relations(graph, fn rel -> rel.type == :implies end)
      assert length(implies_relations) == 1

      requires_relations = Graph.filter_relations(graph, fn rel -> rel.type == :requires end)
      assert length(requires_relations) == 1
    end
  end

  describe "claims_with_predicate/2" do
    test "returns claims with specific predicate", %{claims: claims} do
      graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

      age_claims = Graph.claims_with_predicate(graph, :age)
      assert length(age_claims) == 2
      assert Enum.all?(age_claims, &(&1.predicate == :age))
    end
  end

  describe "relations_of_type/2" do
    test "returns relations of specific type", %{claims: claims, relations: relations} do
      graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

      graph =
        Enum.reduce(relations, graph, fn relation, acc_graph ->
          {:ok, updated} = Graph.put_relation(acc_graph, relation)
          updated
        end)

      implies_relations = Graph.relations_of_type(graph, :implies)
      assert length(implies_relations) == 1
      assert List.first(implies_relations).type == :implies
    end
  end

  # Property-based tests
  property "adding claims is idempotent" do
    check all claim_attrs <- claim_attributes() do
      case Claim.new(claim_attrs) do
        {:ok, claim} ->
          graph = Graph.new()
          graph1 = Graph.put_claim(graph, claim)
          graph2 = Graph.put_claim(graph1, claim)
          graph1 == graph2

        {:error, _} ->
          true
      end
    end
  end

  property "claim count never decreases" do
    check all claim_attrs_list <- list(claim_attributes()) do
      claims =
        claim_attrs_list
        |> Enum.map(&Claim.new/1)
        |> Enum.filter(&match?({:ok, _}, &1))
        |> Enum.map(&elem(&1, 1))
        |> Enum.uniq_by(& &1.id)

      graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))
      Graph.claim_count(graph) == length(claims)
    end
  end

  property "all added claims can be retrieved" do
    check all claim_attrs_list <- list(claim_attributes()) do
      claims =
        claim_attrs_list
        |> Enum.map(&Claim.new/1)
        |> Enum.filter(&match?({:ok, _}, &1))
        |> Enum.map(&elem(&1, 1))
        |> Enum.uniq_by(& &1.id)

      graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

      Enum.all?(claims, fn claim ->
        Graph.has_claim?(graph, claim.id) and
          Graph.get_claim(graph, claim.id) == {:ok, claim}
      end)
    end
  end

  # Helper generators
  defp claim_attributes do
    bind(binary_string(), fn id ->
      bind(atom_generator(), fn subject ->
        bind(atom_generator(), fn predicate ->
          bind(term_generator(), fn object ->
            constant(%{id: id, subject: subject, predicate: predicate, object: object})
          end)
        end)
      end)
    end)
  end

  defp binary_string do
    bind(string(:alphanumeric), fn s ->
      constant(if String.length(s) > 0, do: s, else: "default")
    end)
  end

  defp atom_generator do
    oneof([:alice, :bob, :age, :name, :height])
  end

  defp term_generator do
    oneof([int(), binary_string(), atom_generator()])
  end
end
