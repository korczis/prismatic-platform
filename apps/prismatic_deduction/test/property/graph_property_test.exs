defmodule PrismaticDeduction.Property.GraphPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticDeduction.Graph using StreamData.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDeduction.{Claim, Graph, Relation}

  # Generators
  def claim_gen do
    StreamData.bind(StreamData.positive_integer(), fn i ->
      StreamData.constant(
        Claim.new!(%{
          id: "c#{i}_#{:erlang.unique_integer([:positive])}",
          subject: :"entity_#{rem(i, 100)}",
          predicate: :"pred_#{rem(i, 20)}",
          object: i
        })
      )
    end)
  end

  def claims_list_gen(min \\ 1, max \\ 50) do
    StreamData.list_of(claim_gen(), min_length: min, max_length: max)
  end

  describe "Graph.put_claim/2 properties" do
    property "adding a claim increases count by 1" do
      check all(claims <- claims_list_gen(1, 20)) do
        graph = Graph.new()
        initial_count = Graph.claim_count(graph)

        graph_with_claims =
          Enum.reduce(claims, graph, fn claim, acc ->
            Graph.put_claim(acc, claim)
          end)

        # Each unique claim should be added
        unique_claims = Enum.uniq_by(claims, & &1.id)
        assert Graph.claim_count(graph_with_claims) == initial_count + length(unique_claims)
      end
    end

    property "put_claim is idempotent for same claim" do
      check all(claim <- claim_gen()) do
        graph = Graph.new()

        graph1 = Graph.put_claim(graph, claim)
        graph2 = Graph.put_claim(graph1, claim)

        assert Graph.claim_count(graph1) == Graph.claim_count(graph2)
      end
    end

    property "added claim can be retrieved" do
      check all(claims <- claims_list_gen(1, 10)) do
        graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

        for claim <- claims do
          assert {:ok, retrieved} = Graph.get_claim(graph, claim.id)
          assert retrieved.id == claim.id
        end
      end
    end

    property "has_claim? returns true for added claims" do
      check all(claims <- claims_list_gen(1, 10)) do
        graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

        for claim <- claims do
          assert Graph.has_claim?(graph, claim.id)
        end
      end
    end
  end

  describe "Graph.all_claims/1 properties" do
    property "all_claims returns all added claims" do
      check all(claims <- claims_list_gen(1, 20)) do
        unique_claims = Enum.uniq_by(claims, & &1.id)
        graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

        all = Graph.all_claims(graph)

        assert length(all) == length(unique_claims)

        for claim <- unique_claims do
          assert Enum.any?(all, &(&1.id == claim.id))
        end
      end
    end
  end

  describe "Graph.filter_claims/2 properties" do
    property "filter with always-true returns all claims" do
      check all(claims <- claims_list_gen(1, 10)) do
        graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

        filtered = Graph.filter_claims(graph, fn _ -> true end)

        assert length(filtered) == Graph.claim_count(graph)
      end
    end

    property "filter with always-false returns empty list" do
      check all(claims <- claims_list_gen(1, 10)) do
        graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

        filtered = Graph.filter_claims(graph, fn _ -> false end)

        assert filtered == []
      end
    end

    property "filter result is subset of all claims" do
      check all(claims <- claims_list_gen(1, 10)) do
        graph = Enum.reduce(claims, Graph.new(), &Graph.put_claim(&2, &1))

        # Filter by confidence > 0.5 (random filter)
        filtered = Graph.filter_claims(graph, fn c -> c.confidence > 0.5 end)
        all = Graph.all_claims(graph)

        for claim <- filtered do
          assert Enum.any?(all, &(&1.id == claim.id))
        end
      end
    end
  end

  describe "Graph.put_relation/2 properties" do
    property "adding relation requires both claims to exist" do
      check all(
              claim1 <- claim_gen(),
              claim2 <- claim_gen()
            ) do
        # Ensure different IDs
        claim2 = %{claim2 | id: "other_#{claim2.id}"}

        graph = Graph.new() |> Graph.put_claim(claim1)

        {:ok, relation} =
          Relation.new(%{
            from_id: claim1.id,
            to_id: claim2.id,
            type: :implies
          })

        # Should fail because claim2 doesn't exist
        assert {:error, :claim_not_found} = Graph.put_relation(graph, relation)

        # Add claim2 and try again
        graph = Graph.put_claim(graph, claim2)
        assert {:ok, _} = Graph.put_relation(graph, relation)
      end
    end

    property "relation count increases when adding valid relations" do
      check all(
              claim1 <- claim_gen(),
              claim2 <- claim_gen()
            ) do
        claim2 = %{claim2 | id: "other_#{claim2.id}"}

        graph =
          Graph.new()
          |> Graph.put_claim(claim1)
          |> Graph.put_claim(claim2)

        initial_count = Graph.relation_count(graph)

        {:ok, relation} =
          Relation.new(%{
            from_id: claim1.id,
            to_id: claim2.id,
            type: :implies
          })

        {:ok, graph} = Graph.put_relation(graph, relation)

        assert Graph.relation_count(graph) > initial_count
      end
    end
  end

  describe "Graph neighbor operations properties" do
    property "outbound neighbors contain relations from the claim" do
      check all(
              claim1 <- claim_gen(),
              claim2 <- claim_gen()
            ) do
        claim2 = %{claim2 | id: "other_#{claim2.id}"}

        graph =
          Graph.new()
          |> Graph.put_claim(claim1)
          |> Graph.put_claim(claim2)

        {:ok, relation} =
          Relation.new(%{
            from_id: claim1.id,
            to_id: claim2.id,
            type: :implies
          })

        {:ok, graph} = Graph.put_relation(graph, relation)

        outbound = Graph.outbound_neighbors(graph, claim1.id)

        assert Enum.any?(outbound, &(&1.to_id == claim2.id))
      end
    end

    property "inbound neighbors contain relations to the claim" do
      check all(
              claim1 <- claim_gen(),
              claim2 <- claim_gen()
            ) do
        claim2 = %{claim2 | id: "other_#{claim2.id}"}

        graph =
          Graph.new()
          |> Graph.put_claim(claim1)
          |> Graph.put_claim(claim2)

        {:ok, relation} =
          Relation.new(%{
            from_id: claim1.id,
            to_id: claim2.id,
            type: :implies
          })

        {:ok, graph} = Graph.put_relation(graph, relation)

        inbound = Graph.inbound_neighbors(graph, claim2.id)

        assert Enum.any?(inbound, &(&1.from_id == claim1.id))
      end
    end
  end
end
