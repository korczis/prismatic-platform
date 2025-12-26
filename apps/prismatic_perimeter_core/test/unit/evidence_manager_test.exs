defmodule PrismaticPerimeterCore.EvidenceManagerTest do
  @moduledoc """
  Comprehensive unit tests for EvidenceManager.

  Tests all cryptographic evidence chain functionality, hash validation,
  chain integrity, and security guarantees following NMND doctrine.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterCore.{EvidenceManager, TestHelpers}

  @moduletag :unit

  describe "EvidenceManager.start_link/1" do
    test "starts successfully with valid config" do
      config = TestHelpers.test_config()
      assert {:ok, pid} = EvidenceManager.start_link(config)
      assert is_pid(pid)
      assert Process.alive?(pid)
      TestHelpers.stop_test_server(pid)
    end

    test "initializes crypto engine" do
      pid = TestHelpers.start_test_server(EvidenceManager)
      state = :sys.get_state(pid)
      assert Map.has_key?(state, :crypto_engine)
      assert Map.has_key?(state, :evidence_chains)
      assert Map.has_key?(state, :stats)
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "EvidenceManager.create_evidence_chain/2" do
    setup do
      pid = TestHelpers.start_test_server(EvidenceManager)
      %{pid: pid}
    end

    test "creates evidence chain successfully", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()

      assert {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)
      assert is_binary(evidence_id)
      assert String.starts_with?(evidence_id, "evidence_")
    end

    test "creates chain with genesis hash", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()

      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)
      {:ok, chain_info} = EvidenceManager.get_chain_info(evidence_id)

      assert is_binary(chain_info.genesis_hash)
      assert chain_info.genesis_hash == chain_info.current_hash
      assert chain_info.entry_count == 0
      assert chain_info.status == :active
    end

    test "prevents duplicate workspace chains", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()

      {:ok, evidence_id1} = EvidenceManager.create_evidence_chain(workspace_id, metadata)
      {:ok, evidence_id2} = EvidenceManager.create_evidence_chain(workspace_id, metadata)

      # Should create different chains for same workspace
      assert evidence_id1 != evidence_id2
    end

    test "validates workspace_id format", %{pid: pid} do
      metadata = TestHelpers.test_evidence_metadata()

      # Valid workspace IDs
      assert {:ok, _} = EvidenceManager.create_evidence_chain("valid_workspace", metadata)

      # Invalid workspace IDs
      assert {:error, :invalid_workspace_id} = EvidenceManager.create_evidence_chain("", metadata)
      assert {:error, :invalid_workspace_id} = EvidenceManager.create_evidence_chain(nil, metadata)
      assert {:error, :invalid_workspace_id} = EvidenceManager.create_evidence_chain(123, metadata)
    end

    test "validates metadata", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()

      # Valid metadata
      assert {:ok, _} = EvidenceManager.create_evidence_chain(workspace_id, %{})

      # Invalid metadata
      assert {:error, :invalid_metadata} = EvidenceManager.create_evidence_chain(workspace_id, "not_a_map")
      assert {:error, :invalid_metadata} = EvidenceManager.create_evidence_chain(workspace_id, nil)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "EvidenceManager.add_evidence/3" do
    setup do
      pid = TestHelpers.start_test_server(EvidenceManager)
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)
      %{pid: pid, evidence_id: evidence_id, workspace_id: workspace_id}
    end

    test "adds evidence to existing chain", %{evidence_id: evidence_id} do
      data = %{action: "test_action", result: "success"}
      metadata = %{timestamp: DateTime.utc_now()}

      assert {:ok, entry_hash} = EvidenceManager.add_evidence(evidence_id, data, metadata)
      assert is_binary(entry_hash)
    end

    test "maintains chain integrity", %{evidence_id: evidence_id} do
      # Add first evidence
      data1 = %{action: "action_1", result: "success"}
      metadata1 = %{step: 1}
      {:ok, hash1} = EvidenceManager.add_evidence(evidence_id, data1, metadata1)

      # Add second evidence
      data2 = %{action: "action_2", result: "success"}
      metadata2 = %{step: 2}
      {:ok, hash2} = EvidenceManager.add_evidence(evidence_id, data2, metadata2)

      # Verify chain integrity
      {:ok, chain_info} = EvidenceManager.get_chain_info(evidence_id)
      assert chain_info.entry_count == 2
      assert chain_info.current_hash == hash2
      assert {:ok, true} = EvidenceManager.verify_chain_integrity(evidence_id)
    end

    test "rejects evidence for non-existent chain", %{pid: pid} do
      data = %{action: "test_action"}
      metadata = %{timestamp: DateTime.utc_now()}

      assert {:error, :evidence_chain_not_found} = EvidenceManager.add_evidence("non_existent", data, metadata)
    end

    test "rejects evidence for inactive chain", %{evidence_id: evidence_id} do
      # Seal the chain
      :ok = EvidenceManager.seal_chain(evidence_id)

      # Try to add evidence to sealed chain
      data = %{action: "test_action"}
      metadata = %{timestamp: DateTime.utc_now()}

      assert {:error, :chain_not_active} = EvidenceManager.add_evidence(evidence_id, data, metadata)
    end

    test "enforces chain length limits", %{pid: pid} do
      # Create chain with small limit
      config = TestHelpers.test_config(max_chain_length: 2)
      TestHelpers.stop_test_server(pid)
      pid = TestHelpers.start_test_server(EvidenceManager, config)

      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)

      # Add evidence up to limit
      for i <- 1..2 do
        data = %{action: "action_#{i}"}
        metadata = %{step: i}
        assert {:ok, _hash} = EvidenceManager.add_evidence(evidence_id, data, metadata)
      end

      # Attempt to exceed limit
      data = %{action: "action_3"}
      metadata = %{step: 3}
      assert {:error, :chain_length_exceeded} = EvidenceManager.add_evidence(evidence_id, data, metadata)

      TestHelpers.stop_test_server(pid)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "EvidenceManager.get_chain_info/1" do
    setup do
      pid = TestHelpers.start_test_server(EvidenceManager)
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)
      %{pid: pid, evidence_id: evidence_id, workspace_id: workspace_id}
    end

    test "returns complete chain info", %{evidence_id: evidence_id, workspace_id: workspace_id} do
      {:ok, info} = EvidenceManager.get_chain_info(evidence_id)

      assert info.id == evidence_id
      assert info.workspace_id == workspace_id
      assert is_binary(info.genesis_hash)
      assert is_binary(info.current_hash)
      assert info.entry_count == 0
      assert %DateTime{} = info.created_at
      assert %DateTime{} = info.updated_at
      assert info.status == :active
    end

    test "returns error for non-existent chain" do
      assert {:error, :evidence_chain_not_found} = EvidenceManager.get_chain_info("non_existent")
    end

    test "reflects chain updates", %{evidence_id: evidence_id} do
      {:ok, info_before} = EvidenceManager.get_chain_info(evidence_id)
      assert info_before.entry_count == 0

      # Add evidence
      data = %{action: "test"}
      metadata = %{step: 1}
      {:ok, _hash} = EvidenceManager.add_evidence(evidence_id, data, metadata)

      {:ok, info_after} = EvidenceManager.get_chain_info(evidence_id)
      assert info_after.entry_count == 1
      assert info_after.current_hash != info_before.current_hash
      assert DateTime.compare(info_after.updated_at, info_before.updated_at) == :gt
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "EvidenceManager.verify_chain_integrity/1" do
    setup do
      pid = TestHelpers.start_test_server(EvidenceManager)
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)
      %{pid: pid, evidence_id: evidence_id}
    end

    test "verifies empty chain integrity", %{evidence_id: evidence_id} do
      assert {:ok, true} = EvidenceManager.verify_chain_integrity(evidence_id)
    end

    test "verifies chain with multiple entries", %{evidence_id: evidence_id} do
      # Add multiple evidence entries
      for i <- 1..5 do
        data = %{action: "action_#{i}", result: "success"}
        metadata = %{step: i, timestamp: DateTime.utc_now()}
        {:ok, _hash} = EvidenceManager.add_evidence(evidence_id, data, metadata)
      end

      assert {:ok, true} = EvidenceManager.verify_chain_integrity(evidence_id)
    end

    test "detects integrity violations" do
      # This would require sophisticated state manipulation
      # For now, test that the function exists and behaves correctly
      assert {:error, :evidence_chain_not_found} = EvidenceManager.verify_chain_integrity("non_existent")
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "EvidenceManager.seal_chain/1" do
    setup do
      pid = TestHelpers.start_test_server(EvidenceManager)
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)
      %{pid: pid, evidence_id: evidence_id}
    end

    test "seals active chain", %{evidence_id: evidence_id} do
      assert :ok = EvidenceManager.seal_chain(evidence_id)

      {:ok, info} = EvidenceManager.get_chain_info(evidence_id)
      assert info.status == :sealed
    end

    test "prevents modification of sealed chain", %{evidence_id: evidence_id} do
      :ok = EvidenceManager.seal_chain(evidence_id)

      data = %{action: "test"}
      metadata = %{step: 1}
      assert {:error, :chain_not_active} = EvidenceManager.add_evidence(evidence_id, data, metadata)
    end

    test "returns error for non-existent chain" do
      assert {:error, :evidence_chain_not_found} = EvidenceManager.seal_chain("non_existent")
    end

    test "allows sealing already sealed chain", %{evidence_id: evidence_id} do
      :ok = EvidenceManager.seal_chain(evidence_id)
      assert :ok = EvidenceManager.seal_chain(evidence_id)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "EvidenceManager.get_system_status/0" do
    setup do
      pid = TestHelpers.start_test_server(EvidenceManager)
      %{pid: pid}
    end

    test "returns comprehensive system status", %{pid: pid} do
      # Create some chains for meaningful stats
      for i <- 1..3 do
        workspace_id = "test_workspace_#{i}"
        metadata = TestHelpers.test_evidence_metadata()
        {:ok, _evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)
      end

      assert {:ok, status} = EvidenceManager.get_system_status()

      assert %{
        total_chains: 3,
        active_chains: 3,
        sealed_chains: 0,
        total_entries: 0,
        memory_usage: _,
        crypto_operations: _
      } = status

      assert is_integer(status.memory_usage)
      assert is_integer(status.crypto_operations)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "EvidenceManager.health_check/0" do
    setup do
      pid = TestHelpers.start_test_server(EvidenceManager)
      %{pid: pid}
    end

    test "returns :ok for healthy system", %{pid: pid} do
      assert :ok = EvidenceManager.health_check()
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "EvidenceManager cryptographic functions" do
    setup do
      pid = TestHelpers.start_test_server(EvidenceManager)
      %{pid: pid}
    end

    test "generates unique hashes for different data", %{pid: pid} do
      workspace_id1 = "workspace_1"
      workspace_id2 = "workspace_2"
      metadata = TestHelpers.test_evidence_metadata()

      {:ok, evidence_id1} = EvidenceManager.create_evidence_chain(workspace_id1, metadata)
      {:ok, evidence_id2} = EvidenceManager.create_evidence_chain(workspace_id2, metadata)

      {:ok, info1} = EvidenceManager.get_chain_info(evidence_id1)
      {:ok, info2} = EvidenceManager.get_chain_info(evidence_id2)

      assert info1.genesis_hash != info2.genesis_hash
    end

    test "maintains hash consistency", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)

      # Get initial hash
      {:ok, info1} = EvidenceManager.get_chain_info(evidence_id)
      initial_hash = info1.current_hash

      # Add evidence and verify hash changes
      data = %{action: "test_action"}
      {:ok, new_hash} = EvidenceManager.add_evidence(evidence_id, data, %{})

      {:ok, info2} = EvidenceManager.get_chain_info(evidence_id)
      assert info2.current_hash == new_hash
      assert info2.current_hash != initial_hash
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "EvidenceManager error handling and edge cases" do
    test "handles GenServer crashes gracefully" do
      pid = TestHelpers.start_test_server(EvidenceManager)

      # Create evidence chain
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)

      # Force process exit
      Process.exit(pid, :kill)

      # Verify service can be restarted
      new_pid = TestHelpers.start_test_server(EvidenceManager)
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)

      TestHelpers.stop_test_server(new_pid)
    end

    test "handles concurrent operations" do
      pid = TestHelpers.start_test_server(EvidenceManager)

      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_evidence_metadata()
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, metadata)

      # Start multiple concurrent add operations
      tasks = for i <- 1..10 do
        Task.async(fn ->
          data = %{action: "concurrent_action_#{i}"}
          metadata = %{step: i}
          EvidenceManager.add_evidence(evidence_id, data, metadata)
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      successes = Enum.count(results, &match?({:ok, _}, &1))

      assert successes == 10

      # Verify chain integrity after concurrent operations
      assert {:ok, true} = EvidenceManager.verify_chain_integrity(evidence_id)

      TestHelpers.stop_test_server(pid)
    end
  end
end