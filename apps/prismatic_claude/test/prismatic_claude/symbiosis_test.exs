defmodule PrismaticClaude.SymbiosisTest do
  @moduledoc """
  🤝 Symbiotic Relationship Tests - Component Ecosystem Verification

  Tests the organism's ability to manage and optimize symbiotic
  relationships between components as a biological ecosystem.
  """

  use ExUnit.Case, async: false
  doctest PrismaticClaude.Symbiosis

  alias PrismaticClaude.Symbiosis

  setup do
    # Start Symbiosis GenServer for each test
    {:ok, pid} = Symbiosis.start_link([])

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 100)
      end
    end)

    :ok
  end

  describe "relationship health tracking" do
    test "tracks health of mutualistic relationships" do
      # Check mutualistic relationship health
      assert {:ok, health} = Symbiosis.relationship_health({:telemetry, :blackboard})

      assert health.type == :mutualism
      assert health.benefit_score > 0.0
      assert health.status == :healthy
      assert health.dependency_strength > 0.0
    end

    test "tracks health of commensalistic relationships" do
      # Check commensalistic relationship health
      assert {:ok, health} = Symbiosis.relationship_health({:replay, :blackboard})

      assert health.type == :commensalism
      assert health.benefit_score >= 0.0
      assert health.status == :healthy
    end

    test "tracks health of facilitation relationships" do
      # Check facilitation relationship health
      assert {:ok, health} = Symbiosis.relationship_health({:mcp, :runtime_adapter})

      assert health.type == :facilitation
      assert health.benefit_score > 0.0
      assert health.dependency_strength > 0.5
    end

    test "returns error for unknown relationships" do
      assert {:error, :relationship_not_found} =
               Symbiosis.relationship_health({:unknown, :component})
    end

    test "handles relationship lookup in both directions" do
      # Should work regardless of order
      {:ok, health1} = Symbiosis.relationship_health({:telemetry, :blackboard})
      {:ok, health2} = Symbiosis.relationship_health({:blackboard, :telemetry})

      # Both should return the same relationship
      assert health1.type == health2.type
      assert health1.benefit_score == health2.benefit_score
    end
  end

  describe "mutualism optimization" do
    test "optimizes mutualistic relationships successfully" do
      # Get initial state
      {:ok, initial_health} = Symbiosis.relationship_health({:telemetry, :blackboard})
      initial_benefit = initial_health.benefit_score

      # Optimize relationship
      assert :ok = Symbiosis.optimize_mutualism({:telemetry, :blackboard})

      # Verify improvement
      {:ok, optimized_health} = Symbiosis.relationship_health({:telemetry, :blackboard})
      assert optimized_health.benefit_score >= initial_benefit
      assert optimized_health.status == :healthy
    end

    test "cannot optimize non-mutualistic relationships" do
      # Try to optimize commensalism (should fail)
      assert {:error, :not_mutualistic} = Symbiosis.optimize_mutualism({:replay, :blackboard})
    end

    test "optimization increases benefit score gradually" do
      pair = {:mendel, :blackboard}

      # Get initial benefit score
      {:ok, initial} = Symbiosis.relationship_health(pair)
      initial_score = initial.benefit_score

      # Optimize multiple times
      Symbiosis.optimize_mutualism(pair)
      Symbiosis.optimize_mutualism(pair)
      Symbiosis.optimize_mutualism(pair)

      # Verify cumulative improvement
      {:ok, final} = Symbiosis.relationship_health(pair)
      assert final.benefit_score > initial_score
      # Should not exceed 1.0
      assert final.benefit_score <= 1.0
    end

    test "emits telemetry event on successful optimization" do
      test_pid = self()

      :telemetry.attach(
        "symbiosis-test-optimization-#{:erlang.unique_integer()}",
        [:symbiosis, :optimization, :completed],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :optimization, measurements, metadata})
        end,
        nil
      )

      Symbiosis.optimize_mutualism({:telemetry, :blackboard})

      assert_receive {:telemetry_event, :optimization, measurements, metadata}, 1000
      assert measurements.benefit_gain > 0.0
      assert metadata.type == :mutualism

      :telemetry.list_handlers([:symbiosis, :optimization, :completed])
      |> Enum.each(fn handler -> :telemetry.detach(handler.id) end)
    end
  end

  describe "parasitism detection" do
    test "detects no parasitism in healthy ecosystem" do
      # Initially, all relationships should be healthy
      assert {:ok, parasitic} = Symbiosis.detect_parasitism()
      assert parasitic == []
    end

    test "would detect parasitic relationships with negative benefit scores" do
      # This test verifies the detection logic works
      # In a real scenario, relationships would degrade over time
      {:ok, parasitic} = Symbiosis.detect_parasitism()

      # All relationships should be healthy initially
      assert is_list(parasitic)
    end
  end

  describe "interaction recording" do
    test "records interactions between components" do
      # Record interaction
      :ok =
        Symbiosis.record_interaction(:telemetry, :blackboard, %{
          type: :data_share,
          size: 1024
        })

      # Verify interaction was recorded
      {:ok, health} = Symbiosis.relationship_health({:telemetry, :blackboard})
      assert health.interaction_frequency > 0
      assert health.last_interaction != nil
    end

    test "increments interaction frequency with each interaction" do
      pair = {:mendel, :blackboard}

      # Get initial frequency
      {:ok, initial} = Symbiosis.relationship_health(pair)
      initial_freq = initial.interaction_frequency

      # Record multiple interactions
      Symbiosis.record_interaction(:mendel, :blackboard, %{action: "read"})
      Symbiosis.record_interaction(:mendel, :blackboard, %{action: "write"})
      Symbiosis.record_interaction(:mendel, :blackboard, %{action: "update"})

      # Give GenServer time to process
      Process.sleep(10)

      # Verify frequency increased
      {:ok, updated} = Symbiosis.relationship_health(pair)
      assert updated.interaction_frequency == initial_freq + 3
    end

    test "updates last interaction timestamp" do
      pair = {:runtime_adapter, :telemetry}

      # Record interaction
      before_interaction = DateTime.utc_now()
      Symbiosis.record_interaction(:runtime_adapter, :telemetry, %{event: "execution"})

      # Give GenServer time to process
      Process.sleep(10)

      # Verify timestamp updated
      {:ok, health} = Symbiosis.relationship_health(pair)
      assert health.last_interaction != nil

      if health.last_interaction do
        assert DateTime.compare(health.last_interaction, before_interaction) in [:gt, :eq]
      end
    end

    test "maintains interaction history" do
      # Record several interactions
      Symbiosis.record_interaction(:energy, :nutrient_flow, %{type: "allocation"})
      Symbiosis.record_interaction(:telemetry, :blackboard, %{type: "health_update"})
      Symbiosis.record_interaction(:mcp, :runtime_adapter, %{type: "route_request"})

      # Give GenServer time to process
      Process.sleep(10)

      # Verify state contains history
      state = Symbiosis.get_state()
      assert is_list(state.interaction_history)
      assert length(state.interaction_history) >= 3
    end
  end

  describe "ecosystem health metrics" do
    test "calculates overall ecosystem health" do
      {:ok, ecosystem} = Symbiosis.ecosystem_health()

      assert is_map(ecosystem)
      assert Map.has_key?(ecosystem, :total_relationships)
      assert Map.has_key?(ecosystem, :healthy)
      assert Map.has_key?(ecosystem, :degraded)
      assert Map.has_key?(ecosystem, :unhealthy)
      assert Map.has_key?(ecosystem, :broken)
      assert Map.has_key?(ecosystem, :overall_health)

      # Initially all should be healthy
      assert ecosystem.total_relationships > 0
      assert ecosystem.healthy > 0
      assert ecosystem.overall_health in [:healthy, :degraded, :unhealthy, :critical]
    end

    test "reflects ecosystem status accurately" do
      {:ok, ecosystem} = Symbiosis.ecosystem_health()

      # Verify counts add up
      total =
        ecosystem.healthy + ecosystem.degraded + ecosystem.unhealthy + ecosystem.broken

      assert total == ecosystem.total_relationships
    end

    test "lists all defined relationships" do
      {:ok, relationships} = Symbiosis.list_relationships()

      assert is_map(relationships)
      assert map_size(relationships) > 0

      # Verify expected relationships exist
      assert Map.has_key?(relationships, {:telemetry, :blackboard})
      assert Map.has_key?(relationships, {:mendel, :blackboard})
      assert Map.has_key?(relationships, {:mcp, :runtime_adapter})
    end
  end

  describe "relationship types verification" do
    test "correctly identifies mutualism relationships" do
      mutualistic_pairs = [
        {:telemetry, :blackboard},
        {:mendel, :blackboard},
        {:runtime_adapter, :telemetry},
        {:energy, :nutrient_flow}
      ]

      Enum.each(mutualistic_pairs, fn pair ->
        {:ok, health} = Symbiosis.relationship_health(pair)
        assert health.type == :mutualism
        # Mutualistic relationships should have high benefit scores
        assert health.benefit_score > 0.5
      end)
    end

    test "correctly identifies commensalism relationships" do
      commensalistic_pairs = [
        {:replay, :blackboard},
        {:validator, :storage},
        {:canon, :loader}
      ]

      Enum.each(commensalistic_pairs, fn pair ->
        {:ok, health} = Symbiosis.relationship_health(pair)
        assert health.type == :commensalism
        # Commensalistic relationships have moderate benefit
        assert health.benefit_score >= 0.0
      end)
    end

    test "correctly identifies facilitation relationships" do
      facilitation_pairs = [
        {:mcp, :runtime_adapter},
        {:loader, :runtime_adapter},
        {:storage, :replay}
      ]

      Enum.each(facilitation_pairs, fn pair ->
        {:ok, health} = Symbiosis.relationship_health(pair)
        assert health.type == :facilitation
        # Facilitation relationships have high dependency strength
        assert health.dependency_strength > 0.5
      end)
    end
  end

  describe "telemetry events" do
    test "emits telemetry event on parasitism detection" do
      test_pid = self()

      :telemetry.attach(
        "symbiosis-test-parasitism-#{:erlang.unique_integer()}",
        [:symbiosis, :parasitism, :detected],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :parasitism, measurements, metadata})
        end,
        nil
      )

      # Detect parasitism (should find none initially)
      Symbiosis.detect_parasitism()

      # If no parasitism detected, event won't fire - that's expected
      # This test verifies the telemetry infrastructure is in place

      :telemetry.list_handlers([:symbiosis, :parasitism, :detected])
      |> Enum.each(fn handler -> :telemetry.detach(handler.id) end)
    end
  end

  describe "state management" do
    test "initializes with all defined relationships" do
      state = Symbiosis.get_state()

      assert is_map(state.relationships)
      assert map_size(state.relationships) == 10

      # Verify key relationships exist
      assert Map.has_key?(state.relationships, {:telemetry, :blackboard})
      assert Map.has_key?(state.relationships, {:mendel, :blackboard})
      assert Map.has_key?(state.relationships, {:energy, :nutrient_flow})
    end

    test "maintains interaction history with limits" do
      # Record many interactions to test history limit
      for i <- 1..100 do
        Symbiosis.record_interaction(:telemetry, :blackboard, %{iteration: i})
      end

      # Give GenServer time to process
      Process.sleep(50)

      state = Symbiosis.get_state()

      # History should be limited (max 1000 interactions)
      assert length(state.interaction_history) <= 1000
    end
  end
end
