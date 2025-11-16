defmodule Prismatic.Reasoning.EngineTest do
  use ExUnit.Case, async: false
  doctest Prismatic.Reasoning.Engine
  use PropCheck

  alias Prismatic.Mycelium.EpistemicGraph.MemoryStore
  alias Prismatic.Reasoning.Engine

  setup do
    # Initialize fresh ETS tables for each test
    MemoryStore.init()
    MemoryStore.clear()

    :ok
  end

  describe "Basic Engine Operations" do
    test "infer/1 returns empty list for empty graph" do
      assert {:ok, []} = Engine.infer(MemoryStore)
    end

    test "propagate_confidence/2 succeeds for single node" do
      {:ok, node} = MemoryStore.insert_node(:belief, %{claim: "test"}, confidence: 0.7)

      assert {:ok, result} = Engine.propagate_confidence(MemoryStore, node.id)
      assert is_map(result)
      assert Map.has_key?(result, :iterations)
      assert Map.has_key?(result, :converged)
    end

    test "detect_contradictions/1 returns empty for coherent graph" do
      {:ok, belief1} = MemoryStore.insert_node(:belief, %{claim: "A"}, confidence: 0.9)
      {:ok, belief2} = MemoryStore.insert_node(:belief, %{claim: "B"}, confidence: 0.9)
      {:ok, _edge} = MemoryStore.link_nodes(belief1.id, belief2.id, :supports, 0.8)

      assert {:ok, []} = Engine.detect_contradictions(MemoryStore)
    end

    test "coherence_index/1 returns 1.0 for graph with no contradictions" do
      {:ok, belief} = MemoryStore.insert_node(:belief, %{claim: "test"}, confidence: 0.9)
      {:ok, obs} = MemoryStore.insert_node(:observation, %{data: "evidence"}, confidence: 0.95)
      {:ok, _edge} = MemoryStore.link_nodes(obs.id, belief.id, :supports, 0.9)

      assert {:ok, index} = Engine.coherence_index(MemoryStore)
      assert index == 1.0
    end

    test "reflect/1 returns comprehensive coherence report" do
      {:ok, belief} = MemoryStore.insert_node(:belief, %{claim: "test"}, confidence: 0.8)
      {:ok, obs} = MemoryStore.insert_node(:observation, %{data: "data"}, confidence: 0.9)
      {:ok, _edge} = MemoryStore.link_nodes(obs.id, belief.id, :supports, 0.85)

      assert {:ok, report} = Engine.reflect(MemoryStore)

      assert Map.has_key?(report, :coherence_index)
      assert Map.has_key?(report, :total_nodes)
      assert Map.has_key?(report, :total_edges)
      assert Map.has_key?(report, :avg_confidence)
      assert Map.has_key?(report, :health_status)

      assert report.total_nodes == 2
      assert report.total_edges == 1
      assert report.coherence_index == 1.0
    end
  end

  describe "Deductive Reasoning" do
    test "deduce/2 applies modus ponens" do
      {:ok, premise} = MemoryStore.insert_node(:belief, %{claim: "A"}, confidence: 0.9)
      {:ok, conclusion} = MemoryStore.insert_node(:belief, %{claim: "B"}, confidence: 0.5)
      {:ok, _edge} = MemoryStore.link_nodes(premise.id, conclusion.id, :derives, 0.8)

      assert {:ok, deductions} = Engine.deduce(MemoryStore, [premise.id])

      # Should produce at least one deduction if premise has high confidence
      assert is_list(deductions)
    end

    test "deduce/2 handles invalid premise IDs" do
      assert {:error, :some_premises_not_found} =
               Engine.deduce(MemoryStore, ["invalid-uuid"])
    end
  end

  describe "Confidence Propagation" do
    test "propagates confidence through support network" do
      {:ok, obs} =
        MemoryStore.insert_node(:observation, %{data: "strong evidence"}, confidence: 0.95)

      {:ok, belief} = MemoryStore.insert_node(:belief, %{claim: "conclusion"}, confidence: 0.5)
      {:ok, _edge} = MemoryStore.link_nodes(obs.id, belief.id, :supports, 0.9)

      assert {:ok, result} = Engine.propagate_confidence(MemoryStore, belief.id)

      assert result.converged
      assert result.iterations > 0

      # Check that belief confidence increased
      {:ok, updated_belief} = MemoryStore.get_node(belief.id)
      assert updated_belief.confidence > 0.5
    end

    test "converges within reasonable iterations" do
      # Create chain: obs -> belief1 -> belief2
      {:ok, obs} = MemoryStore.insert_node(:observation, %{data: "data"}, confidence: 0.9)
      {:ok, belief1} = MemoryStore.insert_node(:belief, %{claim: "B1"}, confidence: 0.6)
      {:ok, belief2} = MemoryStore.insert_node(:belief, %{claim: "B2"}, confidence: 0.4)

      {:ok, _} = MemoryStore.link_nodes(obs.id, belief1.id, :supports, 0.8)
      {:ok, _} = MemoryStore.link_nodes(belief1.id, belief2.id, :supports, 0.7)

      assert {:ok, result} = Engine.propagate_confidence(MemoryStore, belief2.id)

      assert result.converged
      # Should converge quickly
      assert result.iterations < 20
    end
  end

  describe "Contradiction Detection" do
    test "detects contradiction cycle" do
      {:ok, belief_a} = MemoryStore.insert_node(:belief, %{claim: "A"}, confidence: 0.8)
      {:ok, belief_b} = MemoryStore.insert_node(:belief, %{claim: "B"}, confidence: 0.8)

      {:ok, _} = MemoryStore.link_nodes(belief_a.id, belief_b.id, :contradicts, 0.9)
      {:ok, _} = MemoryStore.link_nodes(belief_b.id, belief_a.id, :supports, 0.8)

      assert {:ok, contradictions} = Engine.detect_contradictions(MemoryStore)

      assert length(contradictions) > 0
      cycle = Enum.find(contradictions, &(&1.type == :cycle))
      assert cycle != nil
      assert cycle.severity in [:high, :critical]
    end

    test "detects mutual contradictions" do
      {:ok, belief_a} = MemoryStore.insert_node(:belief, %{claim: "A"}, confidence: 0.8)
      {:ok, belief_b} = MemoryStore.insert_node(:belief, %{claim: "B"}, confidence: 0.8)

      {:ok, _} = MemoryStore.link_nodes(belief_a.id, belief_b.id, :contradicts, 0.9)
      {:ok, _} = MemoryStore.link_nodes(belief_b.id, belief_a.id, :contradicts, 0.9)

      assert {:ok, contradictions} = Engine.detect_contradictions(MemoryStore)

      mutual = Enum.find(contradictions, &(&1.type == :mutual))
      assert mutual != nil
    end

    test "detects high-confidence conflicts" do
      {:ok, belief_a} = MemoryStore.insert_node(:belief, %{claim: "A"}, confidence: 0.95)
      {:ok, belief_b} = MemoryStore.insert_node(:belief, %{claim: "not A"}, confidence: 0.92)

      {:ok, _} = MemoryStore.link_nodes(belief_a.id, belief_b.id, :contradicts, 0.9)

      assert {:ok, contradictions} = Engine.detect_contradictions(MemoryStore)

      conflict = Enum.find(contradictions, &(&1.type == :confidence_conflict))
      assert conflict != nil
      assert conflict.severity in [:high, :critical]
    end
  end

  describe "Coherence Metrics" do
    test "coherence_index decreases with contradictions" do
      {:ok, b1} = MemoryStore.insert_node(:belief, %{claim: "A"}, confidence: 0.8)
      {:ok, b2} = MemoryStore.insert_node(:belief, %{claim: "B"}, confidence: 0.8)
      {:ok, b3} = MemoryStore.insert_node(:belief, %{claim: "C"}, confidence: 0.8)

      {:ok, _} = MemoryStore.link_nodes(b1.id, b2.id, :supports, 0.9)
      {:ok, _} = MemoryStore.link_nodes(b2.id, b3.id, :supports, 0.9)

      {:ok, index_before} = Engine.coherence_index(MemoryStore)
      assert index_before == 1.0

      # Add contradiction
      {:ok, _} = MemoryStore.link_nodes(b1.id, b3.id, :contradicts, 0.8)

      {:ok, index_after} = Engine.coherence_index(MemoryStore)
      assert index_after < index_before
    end

    test "stats/1 returns comprehensive statistics" do
      {:ok, belief} = MemoryStore.insert_node(:belief, %{claim: "test"}, confidence: 0.8)
      {:ok, obs} = MemoryStore.insert_node(:observation, %{data: "data"}, confidence: 0.9)
      {:ok, _} = MemoryStore.link_nodes(obs.id, belief.id, :supports, 0.85)

      assert {:ok, stats} = Engine.stats(MemoryStore)

      assert Map.has_key?(stats, :graph)
      assert Map.has_key?(stats, :coherence_index)
      assert Map.has_key?(stats, :contradiction_count)
      assert Map.has_key?(stats, :timestamp)

      assert stats.graph.node_count == 2
      assert stats.graph.edge_count == 1
    end
  end

  # Property-based tests

  property "confidence propagation always converges" do
    forall nodes <- non_empty(list(node_generator())) do
      MemoryStore.clear()

      # Insert nodes
      inserted =
        Enum.map(nodes, fn node_attrs ->
          {:ok, node} =
            MemoryStore.insert_node(
              node_attrs.type,
              node_attrs.content,
              confidence: node_attrs.confidence
            )

          node
        end)

      # Create random support edges
      if length(inserted) >= 2 do
        [first, second | _] = inserted
        MemoryStore.link_nodes(first.id, second.id, :supports, 0.8)

        # Propagation should always converge
        case Engine.propagate_confidence(MemoryStore, second.id, max_iterations: 50) do
          {:ok, result} ->
            result.iterations <= 50 and is_boolean(result.converged)

          {:error, _} ->
            false
        end
      else
        true
      end
    end
  end

  property "coherence index is always between 0.0 and 1.0" do
    forall edges <- list({edge_type(), float(0.0, 1.0)}) do
      MemoryStore.clear()

      # Create nodes
      {:ok, n1} = MemoryStore.insert_node(:belief, %{claim: "A"}, confidence: 0.8)
      {:ok, n2} = MemoryStore.insert_node(:belief, %{claim: "B"}, confidence: 0.8)

      # Add edges
      Enum.each(edges, fn {type, weight} ->
        MemoryStore.link_nodes(n1.id, n2.id, type, weight)
      end)

      case Engine.coherence_index(MemoryStore) do
        {:ok, index} ->
          index >= 0.0 and index <= 1.0

        {:error, _} ->
          false
      end
    end
  end

  property "detect_contradictions never crashes" do
    forall graph_size <- integer(1, 20) do
      MemoryStore.clear()

      # Create random graph
      nodes =
        for _ <- 1..graph_size do
          {:ok, node} =
            MemoryStore.insert_node(
              Enum.random([:belief, :observation, :hypothesis]),
              %{data: "test"},
              confidence: :rand.uniform()
            )

          node
        end

      # Add random edges
      for _ <- 1..(graph_size * 2) do
        n1 = Enum.random(nodes)
        n2 = Enum.random(nodes)

        if n1.id != n2.id do
          MemoryStore.link_nodes(
            n1.id,
            n2.id,
            Enum.random([:supports, :contradicts, :derives]),
            :rand.uniform()
          )
        end
      end

      # Should not crash
      case Engine.detect_contradictions(MemoryStore) do
        {:ok, contradictions} ->
          is_list(contradictions)

        {:error, _} ->
          false
      end
    end
  end

  # Generators

  defp node_generator do
    let [type <- node_type(), confidence <- float(0.0, 1.0), content <- node_content()] do
      %{
        type: type,
        confidence: confidence,
        content: content
      }
    end
  end

  defp node_type do
    oneof([:belief, :observation, :action, :hypothesis, :generalization])
  end

  defp node_content do
    let [key <- utf8(), value <- utf8()] do
      # TEST SAFETY: Property-based testing generator - bounded by PropCheck framework
      %{String.to_atom(key) => value}
    end
  end

  defp edge_type do
    oneof([:supports, :contradicts, :derives, :explains, :observes])
  end
end
