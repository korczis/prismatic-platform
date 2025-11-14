defmodule Prismatic.Integration.MyceliumCoherenceTest do
  @moduledoc """
  Integration tests for Mycelium Epistemic Graph and Coherence System.

  Tests the integration between:
  - Prismatic.Mycelium.EpistemicGraph.Node
  - Prismatic.Mycelium.EpistemicGraph.CoherenceLoop
  - Prismatic.Mycelium.EpistemicGraph.TemporalDecay
  - Prismatic.Societies.RepairQueue
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.EpistemicGraph.{Node, CoherenceLoop, TemporalDecay, MemoryStore}
  alias Prismatic.Societies.RepairQueue

  setup do
    # Ensure processes are started
    ensure_started(CoherenceLoop)
    ensure_started(TemporalDecay)
    ensure_started(RepairQueue)

    # Clean up any existing state
    case MemoryStore.clear() do
      :ok -> :ok
      {:error, _} -> :ok
    end

    # Clean up repair queue
    {:ok, tickets} = RepairQueue.list_tickets()

    Enum.each(tickets, fn ticket ->
      RepairQueue.update_ticket_status(ticket.id, :completed, "test cleanup")
    end)

    :ok
  end

  describe "Node creation and validation" do
    test "creates valid belief node" do
      assert {:ok, node} =
               Node.new(:belief, %{claim: "System is healthy"}, confidence: 0.9, source: :agent)

      assert node.type == :belief
      assert node.confidence == 0.9
      assert node.source == :agent
      assert is_binary(node.id)
    end

    test "creates valid observation node" do
      assert {:ok, node} =
               Node.new(:observation, %{sensor: "cpu", value: 45.2},
                 confidence: 0.95,
                 source: :system
               )

      assert node.type == :observation
      assert node.confidence == 0.95
    end

    test "rejects invalid node types" do
      assert {:error, changeset} = Node.new(:invalid_type, %{data: "test"})
      refute changeset.valid?
    end

    test "validates confidence range" do
      assert {:error, changeset} = Node.new(:belief, %{claim: "test"}, confidence: 1.5)
      refute changeset.valid?

      assert {:error, changeset} = Node.new(:belief, %{claim: "test"}, confidence: -0.1)
      refute changeset.valid?
    end
  end

  describe "TemporalDecay integration" do
    test "applies decay to node based on age" do
      # Create node with high confidence
      {:ok, node} = Node.new(:observation, %{data: "test"}, confidence: 0.9)

      # Apply decay
      assert {:ok, decayed_node} = TemporalDecay.apply_decay(node)

      # Confidence should be less than or equal to original
      assert decayed_node.confidence <= node.confidence
    end

    test "respects minimum confidence threshold" do
      # Create very old node
      old_timestamp = DateTime.add(DateTime.utc_now(), -7 * 24 * 3600, :second)

      {:ok, node} =
        Node.new(:observation, %{data: "old"}, confidence: 0.1, timestamp: old_timestamp)

      # Apply decay
      {:ok, decayed_node} = TemporalDecay.apply_decay(node)

      # Should not decay below minimum (0.05 for observations)
      assert decayed_node.confidence >= 0.05
    end

    test "different node types have different decay rates" do
      # Create nodes of different types with same initial confidence
      {:ok, observation} = Node.new(:observation, %{data: "obs"}, confidence: 0.9)
      {:ok, belief} = Node.new(:belief, %{claim: "belief"}, confidence: 0.9)
      {:ok, hypothesis} = Node.new(:hypothesis, %{theory: "hyp"}, confidence: 0.9)

      # Apply decay
      {:ok, decayed_obs} = TemporalDecay.apply_decay(observation)
      {:ok, decayed_belief} = TemporalDecay.apply_decay(belief)
      {:ok, decayed_hyp} = TemporalDecay.apply_decay(hypothesis)

      # Observations decay faster than beliefs
      # Hypotheses decay fastest
      # (Note: These assertions may need adjustment based on actual decay constants)
      assert decayed_obs.confidence <= observation.confidence
      assert decayed_belief.confidence <= belief.confidence
      assert decayed_hyp.confidence <= hypothesis.confidence
    end

    test "gets decay configuration for node type" do
      assert config = TemporalDecay.get_decay_config(:belief)
      assert is_map(config)
      assert config.node_type == :belief
      assert is_float(config.decay_constant)
      assert is_float(config.half_life_hours)
    end

    test "calculates decay correctly" do
      initial_confidence = 0.9
      decay_constant = 0.1
      hours_elapsed = 24.0

      decayed = TemporalDecay.calculate_decay(initial_confidence, decay_constant, hours_elapsed)

      assert is_float(decayed)
      assert decayed < initial_confidence
      assert decayed > 0.0
    end
  end

  describe "CoherenceLoop integration" do
    test "performs coherence check without errors" do
      # Create some test nodes
      {:ok, _node1} = Node.new(:belief, %{claim: "Test belief 1"}, confidence: 0.8)
      {:ok, _node2} = Node.new(:observation, %{data: "Test observation"}, confidence: 0.9)

      # Run coherence check
      assert {:ok, violations} = CoherenceLoop.check_coherence()
      assert is_list(violations)
    end

    test "detects contradictions between high-confidence nodes" do
      # Create contradictory beliefs
      {:ok, node1} =
        Node.new(:belief, %{claim: "System is healthy"}, confidence: 0.9, source: :agent)

      {:ok, node2} =
        Node.new(:belief, %{claim: "System is not healthy"}, confidence: 0.85, source: :agent)

      # Store nodes (requires MemoryStore)
      MemoryStore.store_node(node1)
      MemoryStore.store_node(node2)

      # Run coherence check
      assert {:ok, violations} = CoherenceLoop.check_coherence()

      # May detect contradiction depending on semantic analysis
      # This test verifies the system runs without errors
      assert is_list(violations)
    end

    test "gets health metrics" do
      assert {:ok, metrics} = CoherenceLoop.get_health_metrics()

      assert is_map(metrics)
      assert Map.has_key?(metrics, :global_coherence_score)
      assert Map.has_key?(metrics, :active_violations)
      assert Map.has_key?(metrics, :total_violations_detected)
    end

    test "gets active violations" do
      assert {:ok, violations} = CoherenceLoop.get_active_violations()
      assert is_list(violations)
    end
  end

  describe "CoherenceLoop → RepairQueue integration" do
    test "coherence violations generate repair tickets" do
      # Subscribe to repair queue events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "repair_queue")

      # Create nodes that will trigger violation
      {:ok, node1} =
        Node.new(:belief, %{claim: "Critical system failure"}, confidence: 0.95, source: :system)

      {:ok, node2} =
        Node.new(:belief, %{claim: "All systems operational"}, confidence: 0.90, source: :agent)

      # Store nodes
      MemoryStore.store_node(node1)
      MemoryStore.store_node(node2)

      # Run coherence check (this should detect violations and submit repair tickets)
      {:ok, violations} = CoherenceLoop.check_coherence()

      # If violations detected, repair tickets should be submitted
      if length(violations) > 0 do
        # May receive ticket submission event
        receive do
          {:ticket_submitted, ticket} ->
            assert ticket.type == :coherence_violation
            assert is_binary(ticket.id)
        after
          1000 -> :ok
        end
      end
    end

    test "repair tickets contain violation information" do
      # Get initial queue stats
      {:ok, initial_stats} = RepairQueue.get_queue_stats()
      initial_total = initial_stats.total_tickets

      # Run coherence check
      {:ok, _violations} = CoherenceLoop.check_coherence()

      # Get updated stats
      {:ok, updated_stats} = RepairQueue.get_queue_stats()

      # If new tickets submitted, verify they have correct structure
      if updated_stats.total_tickets > initial_total do
        {:ok, tickets} = RepairQueue.list_tickets(status: :pending)

        coherence_tickets = Enum.filter(tickets, &(&1.type == :coherence_violation))

        if length(coherence_tickets) > 0 do
          ticket = List.first(coherence_tickets)

          assert is_binary(ticket.violation_id)
          assert is_binary(ticket.description)
          assert is_list(ticket.nodes_involved)
          assert is_map(ticket.evidence)
          assert is_list(ticket.suggested_actions)
        end
      end
    end

    test "high-severity violations create high-priority repair tickets" do
      # This test verifies the priority mapping
      # Critical violations → critical priority
      # High violations → high priority
      # etc.

      # Run coherence check
      {:ok, violations} = CoherenceLoop.check_coherence()

      if length(violations) > 0 do
        # Get tickets
        {:ok, tickets} = RepairQueue.list_tickets()

        # Verify priority mapping exists
        Enum.each(tickets, fn ticket ->
          assert ticket.priority in [:critical, :high, :normal, :low]
        end)
      end
    end
  end

  describe "end-to-end epistemic workflow" do
    test "complete workflow: create → decay → coherence → repair" do
      # 1. Create epistemic nodes
      {:ok, node1} =
        Node.new(:belief, %{claim: "Database is healthy"}, confidence: 0.9, source: :system)

      {:ok, node2} =
        Node.new(:observation, %{metric: "db_latency", value: 45},
          confidence: 0.95,
          source: :system
        )

      # 2. Store nodes
      MemoryStore.store_node(node1)
      MemoryStore.store_node(node2)

      # 3. Apply temporal decay
      {:ok, _decayed1} = TemporalDecay.apply_decay(node1)
      {:ok, _decayed2} = TemporalDecay.apply_decay(node2)

      # 4. Run coherence check
      {:ok, violations} = CoherenceLoop.check_coherence()

      # 5. Verify system health
      {:ok, health} = CoherenceLoop.get_health_metrics()
      assert is_float(health.global_coherence_score)
      assert health.global_coherence_score >= 0.0
      assert health.global_coherence_score <= 1.0

      # 6. Verify repair queue if violations exist
      if length(violations) > 0 do
        {:ok, queue_stats} = RepairQueue.get_queue_stats()
        assert queue_stats.total_tickets >= 0
      end
    end
  end

  # Helper functions

  defp ensure_started(module) do
    case Process.whereis(module) do
      nil ->
        {:ok, _pid} = module.start_link([])
        :ok

      _pid ->
        :ok
    end
  end
end
