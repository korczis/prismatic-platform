defmodule PrismaticPerimeterCore.EvidenceManagerTest do
  @moduledoc """
  Comprehensive unit tests for EvidenceManager.

  Tests all cryptographic evidence chain functionality, hash validation,
  chain integrity, and security guarantees following NMND doctrine.
  """

  use ExUnit.Case, async: false

  alias PrismaticPerimeterCore.{EvidenceManager, AuditTrail, Telemetry}

  @moduletag :unit

  setup do
    # Stop any existing services if running
    for module <- [EvidenceManager, AuditTrail, Telemetry] do
      case GenServer.whereis(module) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 5_000)
      end
    end

    Process.sleep(50)

    # Start required services
    {:ok, _telemetry_pid} = Telemetry.start_link([])
    {:ok, _audit_pid} = AuditTrail.start_link([])
    {:ok, pid} = EvidenceManager.start_link([
      chain_retention_days: 365,
      max_chain_length: 100
    ])

    on_exit(fn ->
      for module <- [EvidenceManager, AuditTrail, Telemetry] do
        case GenServer.whereis(module) do
          nil -> :ok
          pid when is_pid(pid) ->
            if Process.alive?(pid) do
              GenServer.stop(pid, :normal, 5_000)
            end
        end
      end
    end)

    %{pid: pid}
  end

  defp test_evidence_metadata do
    %{
      test_run: "comprehensive_test_suite",
      timestamp: DateTime.utc_now(),
      purpose: "NMND quality verification"
    }
  end

  describe "EvidenceManager.start_link/1" do
    test "starts successfully with valid config" do
      assert is_pid(GenServer.whereis(EvidenceManager))
    end

    test "initializes crypto engine" do
      pid = GenServer.whereis(EvidenceManager)
      state = :sys.get_state(pid)
      assert Map.has_key?(state, :crypto_engine)
      assert Map.has_key?(state, :evidence_chains)
      assert Map.has_key?(state, :stats)
    end
  end

  describe "EvidenceManager.init_chain/2" do
    test "creates evidence chain successfully" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()

      assert {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)
      assert is_binary(evidence_id)
      assert String.starts_with?(evidence_id, "evidence_")
    end

    test "creates chain with genesis hash" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()

      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)
      {:ok, chain} = EvidenceManager.get_chain(evidence_id)

      assert is_binary(chain.genesis_hash)
      assert chain.genesis_hash == chain.current_hash
      assert chain.entry_count == 0
      assert chain.status == :active
    end

    test "creates different chains for same workspace" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()

      {:ok, evidence_id1} = EvidenceManager.init_chain(workspace_id, metadata)
      {:ok, evidence_id2} = EvidenceManager.init_chain(workspace_id, metadata)

      # Should create different chains for same workspace
      assert evidence_id1 != evidence_id2
    end
  end

  describe "EvidenceManager.add_evidence/3" do
    setup context do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)
      Map.put(context, :evidence_id, evidence_id)
    end

    test "adds evidence to existing chain", %{evidence_id: evidence_id} do
      data = %{action: "test_action", result: "success"}
      metadata = %{timestamp: DateTime.utc_now()}

      assert {:ok, entry_id} = EvidenceManager.add_evidence(evidence_id, data, metadata)
      assert is_binary(entry_id)
    end

    test "maintains chain integrity", %{evidence_id: evidence_id} do
      # Add first evidence
      data1 = %{action: "action_1", result: "success"}
      metadata1 = %{step: 1}
      {:ok, _hash1} = EvidenceManager.add_evidence(evidence_id, data1, metadata1)

      # Add second evidence
      data2 = %{action: "action_2", result: "success"}
      metadata2 = %{step: 2}
      {:ok, _hash2} = EvidenceManager.add_evidence(evidence_id, data2, metadata2)

      # Verify chain integrity
      {:ok, chain} = EvidenceManager.get_chain(evidence_id)
      assert chain.entry_count == 2
      assert {:ok, :valid} = EvidenceManager.validate_chain(evidence_id)
    end

    test "rejects evidence for non-existent chain" do
      data = %{action: "test_action"}
      metadata = %{timestamp: DateTime.utc_now()}

      assert {:error, :evidence_chain_not_found} =
               EvidenceManager.add_evidence("non_existent", data, metadata)
    end

    test "rejects evidence for sealed chain", %{evidence_id: evidence_id} do
      # Seal the chain
      :ok = EvidenceManager.seal_chain(evidence_id)

      # Try to add evidence to sealed chain
      data = %{action: "test_action"}
      metadata = %{timestamp: DateTime.utc_now()}

      assert {:error, :chain_sealed} = EvidenceManager.add_evidence(evidence_id, data, metadata)
    end

    test "enforces chain length limits", %{pid: pid} do
      # Restart with small limit
      GenServer.stop(pid, :normal, 5_000)
      Process.sleep(50)

      {:ok, _new_pid} = EvidenceManager.start_link(max_chain_length: 2)

      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      # Add evidence up to limit
      for i <- 1..2 do
        data = %{action: "action_#{i}"}
        meta = %{step: i}
        assert {:ok, _} = EvidenceManager.add_evidence(evidence_id, data, meta)
      end

      # Attempt to exceed limit
      data = %{action: "action_3"}
      meta = %{step: 3}
      assert {:error, :chain_length_exceeded} = EvidenceManager.add_evidence(evidence_id, data, meta)
    end
  end

  describe "EvidenceManager.get_chain/1" do
    test "returns complete chain info" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      {:ok, chain} = EvidenceManager.get_chain(evidence_id)

      assert chain.id == evidence_id
      assert chain.workspace_id == workspace_id
      assert is_binary(chain.genesis_hash)
      assert is_binary(chain.current_hash)
      assert chain.entry_count == 0
      assert %DateTime{} = chain.created_at
      assert %DateTime{} = chain.updated_at
      assert chain.status == :active
    end

    test "returns error for non-existent chain" do
      assert {:error, :not_found} = EvidenceManager.get_chain("non_existent")
    end

    test "reflects chain updates" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      {:ok, chain_before} = EvidenceManager.get_chain(evidence_id)
      assert chain_before.entry_count == 0

      # Add evidence
      data = %{action: "test"}
      meta = %{step: 1}
      {:ok, _} = EvidenceManager.add_evidence(evidence_id, data, meta)

      {:ok, chain_after} = EvidenceManager.get_chain(evidence_id)
      assert chain_after.entry_count == 1
      assert chain_after.current_hash != chain_before.current_hash
    end
  end

  describe "EvidenceManager.validate_chain/1" do
    test "validates empty chain integrity" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      assert {:ok, :valid} = EvidenceManager.validate_chain(evidence_id)
    end

    test "validates chain with multiple entries" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      # Add multiple evidence entries
      for i <- 1..5 do
        data = %{action: "action_#{i}", result: "success"}
        meta = %{step: i, timestamp: DateTime.utc_now()}
        {:ok, _} = EvidenceManager.add_evidence(evidence_id, data, meta)
      end

      assert {:ok, :valid} = EvidenceManager.validate_chain(evidence_id)
    end

    test "returns error for non-existent chain" do
      assert {:error, :not_found} = EvidenceManager.validate_chain("non_existent")
    end
  end

  describe "EvidenceManager.seal_chain/1" do
    test "seals active chain" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      assert :ok = EvidenceManager.seal_chain(evidence_id)

      {:ok, chain} = EvidenceManager.get_chain(evidence_id)
      assert chain.status == :sealed
    end

    test "prevents modification of sealed chain" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      :ok = EvidenceManager.seal_chain(evidence_id)

      data = %{action: "test"}
      meta = %{step: 1}
      assert {:error, :chain_sealed} = EvidenceManager.add_evidence(evidence_id, data, meta)
    end

    test "returns error for non-existent chain" do
      assert {:error, :not_found} = EvidenceManager.seal_chain("non_existent")
    end

    test "returns error when sealing already sealed chain" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      :ok = EvidenceManager.seal_chain(evidence_id)
      assert {:error, :already_sealed} = EvidenceManager.seal_chain(evidence_id)
    end
  end

  describe "EvidenceManager.list_workspace_chains/1" do
    test "returns chains for workspace" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()

      {:ok, id1} = EvidenceManager.init_chain(workspace_id, metadata)
      {:ok, id2} = EvidenceManager.init_chain(workspace_id, metadata)

      {:ok, chains} = EvidenceManager.list_workspace_chains(workspace_id)
      chain_ids = Enum.map(chains, & &1.id)

      assert length(chains) == 2
      assert id1 in chain_ids
      assert id2 in chain_ids
    end

    test "returns empty list for workspace with no chains" do
      {:ok, chains} = EvidenceManager.list_workspace_chains("no_chains_workspace")
      assert chains == []
    end
  end

  describe "EvidenceManager.get_system_status/0" do
    test "returns comprehensive system status" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()

      # Create some chains for meaningful stats
      for _ <- 1..3 do
        EvidenceManager.init_chain(workspace_id, metadata)
      end

      assert {:ok, status} = EvidenceManager.get_system_status()

      assert status.total_chains == 3
      assert status.active_chains == 3
      assert status.sealed_chains == 0
      assert is_map(status.stats)
    end
  end

  describe "EvidenceManager.health_check/0" do
    test "returns :ok for healthy system" do
      assert :ok = EvidenceManager.health_check()
    end
  end

  describe "EvidenceManager cryptographic functions" do
    test "generates unique hashes for different data" do
      workspace_id1 = "workspace_1"
      workspace_id2 = "workspace_2"
      metadata = test_evidence_metadata()

      {:ok, evidence_id1} = EvidenceManager.init_chain(workspace_id1, metadata)
      {:ok, evidence_id2} = EvidenceManager.init_chain(workspace_id2, metadata)

      {:ok, chain1} = EvidenceManager.get_chain(evidence_id1)
      {:ok, chain2} = EvidenceManager.get_chain(evidence_id2)

      assert chain1.genesis_hash != chain2.genesis_hash
    end

    test "maintains hash consistency" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      # Get initial hash
      {:ok, chain1} = EvidenceManager.get_chain(evidence_id)
      initial_hash = chain1.current_hash

      # Add evidence and verify hash changes
      data = %{action: "test_action"}
      {:ok, _} = EvidenceManager.add_evidence(evidence_id, data, %{})

      {:ok, chain2} = EvidenceManager.get_chain(evidence_id)
      assert chain2.current_hash != initial_hash
    end
  end

  describe "EvidenceManager.get_entry/2" do
    test "returns specific entry" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      data = %{action: "test_action"}
      {:ok, entry_id} = EvidenceManager.add_evidence(evidence_id, data, %{})

      {:ok, entry} = EvidenceManager.get_entry(evidence_id, entry_id)
      assert entry.id == entry_id
      assert entry.data == data
    end

    test "returns error for non-existent entry" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      assert {:error, :not_found} = EvidenceManager.get_entry(evidence_id, "non_existent_entry")
    end
  end

  describe "EvidenceManager error handling and edge cases" do
    test "handles GenServer crashes gracefully" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      pid = GenServer.whereis(EvidenceManager)

      # Trap exits so we don't crash when killing the process
      Process.flag(:trap_exit, true)

      # Unlink before killing to prevent cascading to test process
      Process.unlink(pid)

      # Force process exit
      Process.exit(pid, :kill)

      # Verify service can be restarted
      Process.sleep(100)

      # Restart required services (Telemetry and AuditTrail may have stopped)
      for module <- [Telemetry, AuditTrail] do
        case GenServer.whereis(module) do
          nil -> apply(module, :start_link, [[]])
          p when is_pid(p) ->
            if Process.alive?(p), do: :ok, else: apply(module, :start_link, [[]])
        end
      end

      {:ok, new_pid} = EvidenceManager.start_link([])
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)

      # Old chain should be gone (not persisted)
      assert {:error, :not_found} = EvidenceManager.get_chain(evidence_id)
    end

    test "handles concurrent operations" do
      workspace_id = "test_workspace_#{System.unique_integer([:positive])}"
      metadata = test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

      # Start multiple concurrent add operations
      tasks = for i <- 1..10 do
        Task.async(fn ->
          data = %{action: "concurrent_action_#{i}"}
          meta = %{step: i}
          EvidenceManager.add_evidence(evidence_id, data, meta)
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      successes = Enum.count(results, &match?({:ok, _}, &1))

      assert successes == 10

      # Verify chain integrity after concurrent operations
      assert {:ok, :valid} = EvidenceManager.validate_chain(evidence_id)
    end
  end
end
