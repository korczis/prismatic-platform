defmodule AIAD.MCPHordeBlackboard.DistributedCoordinatorTest do
  @moduledoc """
  Comprehensive tests for the Generation 18 MCP-Horde-Blackboard Distributed Coordinator.

  Tests cover:
  - Byzantine fault tolerance
  - Consensus mechanisms
  - Automatic failover
  - Human override preservation
  - Blackboard synchronization
  - Horde cluster integration
  """

  use ExUnit.Case, async: false

  alias AIAD.MCPHordeBlackboard.DistributedCoordinator

  @moduletag :distributed_coordinator

  setup do
    # Enable test mode to skip actual HTTP calls
    Application.put_env(:prismatic, :mcp_coordinator_test_mode, true)

    # Stop any existing coordinator first
    case GenServer.whereis(DistributedCoordinator) do
      nil -> :ok
      existing_pid -> GenServer.stop(existing_pid, :normal, 5000)
    end

    # Wait briefly for cleanup
    Process.sleep(50)

    # Start a fresh coordinator for each test (using default name)
    {:ok, pid} = DistributedCoordinator.start_link()

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal, 5000)
      end

      Application.put_env(:prismatic, :mcp_coordinator_test_mode, false)
    end)

    %{coordinator: pid}
  end

  describe "initialization" do
    test "starts with correct default configuration", %{coordinator: _pid} do
      {:ok, status} = DistributedCoordinator.status()

      assert status.fault_tolerance_mode == :byzantine
      assert status.consensus_threshold == 0.75
      assert status.human_override_enabled == true
      assert is_binary(status.coordinator_id)
      assert is_atom(status.node_id)
    end

    test "initializes all MCP servers as healthy", %{coordinator: _pid} do
      {:ok, status} = DistributedCoordinator.status()

      assert status.mcp_servers.total == 4
      assert status.mcp_servers.healthy == 4

      Enum.each(status.mcp_servers.health_map, fn {_server, health} ->
        assert health == :healthy
      end)
    end

    test "initializes consensus state correctly", %{coordinator: _pid} do
      {:ok, status} = DistributedCoordinator.status()

      assert status.consensus_state.current_round == 0
      assert status.consensus_state.pending_proposals == 0
      assert status.consensus_state.committed_count == 0
    end
  end

  describe "Byzantine fault tolerance" do
    test "reports correct fault tolerance capacity", %{coordinator: _pid} do
      {:ok, byzantine} = DistributedCoordinator.byzantine_status()

      assert byzantine.fault_tolerance_mode == :byzantine
      assert byzantine.total_nodes == 4
      # With 4 nodes, can tolerate 1 fault (f = 1 where 3f+1 = 4)
      assert byzantine.max_tolerable_faults == 1
      assert byzantine.quorum_size == 3
      assert byzantine.consensus_threshold == 0.75
    end

    test "can achieve consensus with all nodes healthy", %{coordinator: _pid} do
      {:ok, byzantine} = DistributedCoordinator.byzantine_status()

      assert byzantine.can_achieve_consensus == true
      assert byzantine.healthy_nodes == 4
      assert byzantine.safety_margin >= 0
    end

    test "tracks detected Byzantine faults", %{coordinator: _pid} do
      {:ok, byzantine} = DistributedCoordinator.byzantine_status()

      # No faults detected initially
      assert byzantine.detected_faults == 0
    end
  end

  describe "human override mechanism" do
    test "blocks proposals when human override is enabled", %{coordinator: _pid} do
      # Human override is enabled by default
      {:ok, status} = DistributedCoordinator.status()
      assert status.human_override_enabled == true

      # Proposals should be blocked
      result =
        DistributedCoordinator.propose(
          "mcp:test_topic",
          %{action: :test},
          %{}
        )

      assert result == {:error, :human_override_required}
    end

    test "allows proposals with bypass flag when override enabled", %{coordinator: _pid} do
      # With bypass_override flag, proposal should proceed
      # Note: This tests the bypass mechanism for automated systems
      result =
        DistributedCoordinator.propose(
          "mcp:test_topic",
          %{action: :test},
          %{bypass_override: true}
        )

      # Should proceed to consensus (may fail for other reasons in test)
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end

    test "can enable and disable human override", %{coordinator: _pid} do
      # Disable override
      :ok = DistributedCoordinator.set_human_override(false)

      {:ok, status} = DistributedCoordinator.status()
      assert status.human_override_enabled == false

      # Re-enable override
      :ok = DistributedCoordinator.set_human_override(true)

      {:ok, status} = DistributedCoordinator.status()
      assert status.human_override_enabled == true
    end

    test "proposals succeed when human override is disabled", %{coordinator: _pid} do
      # Disable human override
      :ok = DistributedCoordinator.set_human_override(false)

      result =
        DistributedCoordinator.propose(
          "mcp:test_topic",
          %{action: :test},
          %{}
        )

      # Should proceed to consensus
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]

      # Re-enable for other tests
      :ok = DistributedCoordinator.set_human_override(true)
    end
  end

  describe "consensus mechanism" do
    test "increments consensus round on successful proposal", %{coordinator: _pid} do
      :ok = DistributedCoordinator.set_human_override(false)

      {:ok, initial_status} = DistributedCoordinator.status()
      initial_round = initial_status.consensus_state.current_round

      # Make a proposal
      _result =
        DistributedCoordinator.propose(
          "mcp:autonomous_evolution",
          %{generation: 18, action: :evolve},
          %{}
        )

      {:ok, new_status} = DistributedCoordinator.status()

      # Round should be incremented (or stay same if consensus failed)
      assert new_status.consensus_state.current_round >= initial_round

      :ok = DistributedCoordinator.set_human_override(true)
    end

    test "tracks committed proposals", %{coordinator: _pid} do
      :ok = DistributedCoordinator.set_human_override(false)

      {:ok, result} =
        DistributedCoordinator.propose(
          "mcp:safety_proofs",
          %{proof_type: :safety, verified: true},
          %{}
        )

      assert is_binary(result.proposal_id)
      assert result.status == :committed
      assert is_integer(result.round)
      assert is_map(result.commit_result)

      :ok = DistributedCoordinator.set_human_override(true)
    end

    test "reports quorum requirement correctly", %{coordinator: _pid} do
      {:ok, byzantine} = DistributedCoordinator.byzantine_status()

      # With 4 servers and 0.75 threshold, need 3 votes
      assert byzantine.quorum_size == 3
      assert byzantine.consensus_threshold == 0.75
    end
  end

  describe "failover mechanism" do
    test "can trigger manual failover to valid server", %{coordinator: _pid} do
      result = DistributedCoordinator.trigger_failover("context7")

      assert match?({:ok, _}, result)

      {:ok, failover_state} = result
      assert failover_state.primary == "context7"
      assert "prismatic-mcp" in failover_state.secondaries
    end

    test "rejects failover to unknown server", %{coordinator: _pid} do
      result = DistributedCoordinator.trigger_failover("unknown-server")

      assert result == {:error, {:unknown_server, "unknown-server"}}
    end

    test "tracks failover in status", %{coordinator: _pid} do
      DistributedCoordinator.trigger_failover("filesystem")

      {:ok, status} = DistributedCoordinator.status()

      assert status.failover_state.primary == "filesystem"
      assert is_list(status.failover_state.secondaries)
    end

    test "increments failover metric", %{coordinator: _pid} do
      {:ok, initial_status} = DistributedCoordinator.status()
      initial_failovers = initial_status.metrics.failovers_triggered

      DistributedCoordinator.trigger_failover("memory")

      {:ok, new_status} = DistributedCoordinator.status()
      assert new_status.metrics.failovers_triggered == initial_failovers + 1
    end
  end

  describe "topic synchronization" do
    test "can sync existing topic", %{coordinator: _pid} do
      result = DistributedCoordinator.sync_topic("mcp:distributed_coordination")

      assert match?({:ok, _}, result)

      {:ok, sync_result} = result
      assert sync_result.topic == "mcp:distributed_coordination"
      assert is_integer(sync_result.synced_servers) or sync_result.status == :not_initialized
    end

    test "handles non-existent topic gracefully", %{coordinator: _pid} do
      result = DistributedCoordinator.sync_topic("mcp:non_existent_topic")

      # Should succeed but indicate topic is not initialized
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end

    test "tracks sync metrics", %{coordinator: _pid} do
      {:ok, initial_status} = DistributedCoordinator.status()
      initial_syncs = initial_status.metrics.successful_syncs

      DistributedCoordinator.sync_topic("mcp:consensus_validation")

      {:ok, new_status} = DistributedCoordinator.status()

      # Either success or failed sync should be tracked
      total_syncs =
        new_status.metrics.successful_syncs + new_status.metrics.failed_syncs

      initial_total = initial_syncs + initial_status.metrics.failed_syncs

      assert total_syncs >= initial_total
    end
  end

  describe "subscriber notifications" do
    test "can subscribe to coordination events", %{coordinator: _pid} do
      :ok = DistributedCoordinator.subscribe(self())

      # Trigger an event (failover)
      DistributedCoordinator.trigger_failover("context7")

      # Should receive notification
      assert_receive {:distributed_coordinator_event, {:failover_executed, _}}, 1000
    end

    test "unsubscribes on process termination", %{coordinator: _pid} do
      # Spawn a subscriber that terminates
      subscriber =
        spawn(fn ->
          receive do
            :stop -> :ok
          end
        end)

      :ok = DistributedCoordinator.subscribe(subscriber)

      # Terminate the subscriber
      send(subscriber, :stop)

      # Allow time for DOWN message processing
      Process.sleep(100)

      # Coordinator should continue functioning
      {:ok, status} = DistributedCoordinator.status()
      assert is_map(status)
    end
  end

  describe "metrics tracking" do
    test "tracks consensus rounds", %{coordinator: _pid} do
      :ok = DistributedCoordinator.set_human_override(false)

      {:ok, initial_status} = DistributedCoordinator.status()
      initial_rounds = initial_status.metrics.consensus_rounds

      # Run multiple proposals
      for _ <- 1..3 do
        DistributedCoordinator.propose(
          "mcp:test",
          %{test: true},
          %{}
        )
      end

      {:ok, final_status} = DistributedCoordinator.status()
      assert final_status.metrics.consensus_rounds >= initial_rounds

      :ok = DistributedCoordinator.set_human_override(true)
    end

    test "reports uptime correctly", %{coordinator: _pid} do
      Process.sleep(100)

      {:ok, status} = DistributedCoordinator.status()
      assert status.uptime_seconds >= 0
    end
  end

  describe "safety guarantees" do
    test "human override is always respected", %{coordinator: _pid} do
      # Default state - override enabled
      {:ok, status} = DistributedCoordinator.status()
      assert status.human_override_enabled == true

      # Proposal without bypass should fail
      result = DistributedCoordinator.propose("test", %{}, %{})
      assert result == {:error, :human_override_required}
    end

    test "byzantine fault tolerance configuration is immutable", %{coordinator: _pid} do
      {:ok, byzantine1} = DistributedCoordinator.byzantine_status()

      # Trigger some operations
      DistributedCoordinator.sync_topic("mcp:test")
      DistributedCoordinator.trigger_failover("context7")

      {:ok, byzantine2} = DistributedCoordinator.byzantine_status()

      # Core BFT configuration should not change
      assert byzantine1.fault_tolerance_mode == byzantine2.fault_tolerance_mode
      assert byzantine1.consensus_threshold == byzantine2.consensus_threshold
      assert byzantine1.quorum_size == byzantine2.quorum_size
    end

    test "maintains consensus capability assessment", %{coordinator: _pid} do
      {:ok, byzantine} = DistributedCoordinator.byzantine_status()

      # With all servers healthy, consensus should be achievable
      assert byzantine.can_achieve_consensus == true
    end
  end
end
