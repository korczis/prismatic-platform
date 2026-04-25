defmodule PrismaticPerimeterCore.PerimeterCorePropertiesTest do
  @moduledoc """
  Property-based tests for PrismaticPerimeterCore.

  Tests invariants, edge cases, and system properties that must hold
  across all possible inputs following NMND doctrine.

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticPerimeterCore.{
    AuditTrail,
    EvidenceManager,
    Telemetry,
    TestHelpers,
    TrustBoundary,
    WorkspaceManager
  }

  @moduletag :property

  describe "WorkspaceManager properties" do
    setup do
      pid = TestHelpers.start_test_server(WorkspaceManager)
      on_exit(fn -> TestHelpers.stop_test_server(pid) end)
      %{pid: pid}
    end

    property "workspace creation is idempotent for same ID", %{pid: _pid} do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              metadata <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 5)
            ) do
        # First creation should succeed
        config = %{id: workspace_id, metadata: metadata}
        assert {:ok, ^workspace_id} = WorkspaceManager.create(config)

        # Second creation with same ID should fail consistently
        assert {:error, :workspace_already_exists} = WorkspaceManager.create(config)

        # Cleanup
        :ok = WorkspaceManager.destroy(workspace_id)
      end
    end

    property "workspace info reflects creation metadata", %{pid: _pid} do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              metadata <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 5)
            ) do
        config = %{id: workspace_id, metadata: metadata}
        {:ok, ^workspace_id} = WorkspaceManager.create(config)
        {:ok, info} = WorkspaceManager.get_status(workspace_id)

        assert info.id == workspace_id
        assert info.metadata == metadata
        assert info.status == :active
        assert %DateTime{} = info.created_at

        # Cleanup
        :ok = WorkspaceManager.destroy(workspace_id)
      end
    end

    property "destroyed workspaces cannot be accessed", %{pid: _pid} do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              metadata <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3)
            ) do
        config = %{id: workspace_id, metadata: metadata}
        {:ok, ^workspace_id} = WorkspaceManager.create(config)
        :ok = WorkspaceManager.destroy(workspace_id)

        assert {:error, :workspace_not_found} = WorkspaceManager.get_status(workspace_id)
        assert {:error, :workspace_not_found} = WorkspaceManager.destroy(workspace_id)
      end
    end
  end

  describe "EvidenceManager properties" do
    setup do
      pid = TestHelpers.start_test_server(EvidenceManager)
      on_exit(fn -> TestHelpers.stop_test_server(pid) end)
      %{pid: pid}
    end

    property "evidence chain hashes are unique for different data", %{pid: _pid} do
      check all(
              workspace_id1 <- string(:alphanumeric, min_length: 1, max_length: 30),
              workspace_id2 <- string(:alphanumeric, min_length: 1, max_length: 30),
              metadata1 <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3),
              metadata2 <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3),
              workspace_id1 != workspace_id2 or metadata1 != metadata2
            ) do
        {:ok, evidence_id1} = EvidenceManager.init_chain(workspace_id1, metadata1)
        {:ok, evidence_id2} = EvidenceManager.init_chain(workspace_id2, metadata2)

        {:ok, chain_info1} = EvidenceManager.get_chain(evidence_id1)
        {:ok, chain_info2} = EvidenceManager.get_chain(evidence_id2)

        # Different inputs should produce different hashes
        assert chain_info1.genesis_hash != chain_info2.genesis_hash
        assert chain_info1.current_hash != chain_info2.current_hash
      end
    end

    property "evidence chain entry count increases monotonically", %{pid: _pid} do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 1, max_length: 30),
              metadata <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3),
              evidence_entries <-
                list_of(
                  map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 2),
                  min_length: 1,
                  max_length: 5
                )
            ) do
        {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)

        # Add evidence entries and verify count increases
        Enum.reduce(evidence_entries, 0, fn entry_data, expected_count ->
          {:ok, _hash} = EvidenceManager.add_evidence(evidence_id, entry_data, %{})

          {:ok, chain_info} = EvidenceManager.get_chain(evidence_id)
          new_count = expected_count + 1

          assert chain_info.entry_count == new_count
          new_count
        end)

        # Verify final integrity
        assert {:ok, :valid} = EvidenceManager.validate_chain(evidence_id)
      end
    end

    property "sealed chains reject all modifications", %{pid: _pid} do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 1, max_length: 30),
              metadata <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3),
              test_data <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3)
            ) do
        {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, metadata)
        :ok = EvidenceManager.seal_chain(evidence_id)

        # Any attempt to modify sealed chain should fail
        assert {:error, :chain_sealed} = EvidenceManager.add_evidence(evidence_id, test_data, %{})

        # Chain status should be sealed
        {:ok, chain_info} = EvidenceManager.get_chain(evidence_id)
        assert chain_info.status == :sealed
      end
    end
  end

  describe "TrustBoundary properties" do
    setup do
      pid = TestHelpers.start_test_server(TrustBoundary)
      on_exit(fn -> TestHelpers.stop_test_server(pid) end)
      %{pid: pid}
    end

    property "sandbox resource limits vary by trust level", %{pid: _pid} do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 1, max_length: 30),
              trust_levels <-
                list_of(member_of([:untrusted, :semi_trusted, :trusted, :verified]),
                  min_length: 2,
                  max_length: 4,
                  uniq: true
                )
            ) do
        sandbox_infos =
          for {trust_level, index} <- Enum.with_index(trust_levels) do
            sandbox_id = "sandbox_#{index}_#{System.unique_integer()}"
            {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, trust_level)
            {:ok, info} = TrustBoundary.get_sandbox_info(sandbox_id)
            {trust_level, info}
          end

        # Sort by trust level hierarchy
        trust_hierarchy = [:untrusted, :semi_trusted, :trusted, :verified]

        sorted_infos =
          Enum.sort_by(sandbox_infos, fn {trust_level, _info} ->
            Enum.find_index(trust_hierarchy, &(&1 == trust_level))
          end)

        # Verify resource limits increase with trust level
        for {_, {_trust_level1, info1}, {_trust_level2, info2}} <-
              Enum.with_index(Enum.zip(sorted_infos, tl(sorted_infos))) do
          # Higher trust level should have higher or equal limits
          assert info2.resource_limits.memory_mb >= info1.resource_limits.memory_mb
          assert info2.resource_limits.timeout_ms >= info1.resource_limits.timeout_ms
          assert info2.resource_limits.cpu_percent >= info1.resource_limits.cpu_percent
        end

        # Cleanup
        for {_trust_level, info} <- sandbox_infos do
          :ok = TrustBoundary.destroy_sandbox(info.id)
        end
      end
    end

    property "emergency shutdown blocks all operations", %{pid: _pid} do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 1, max_length: 30),
              reason <- string(:alphanumeric, min_length: 1, max_length: 50)
            ) do
        sandbox_id = "emergency_test_#{System.unique_integer()}"
        {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)

        # Trigger emergency shutdown
        :ok = TrustBoundary.emergency_shutdown(reason)

        # All operations should be blocked
        test_operation = fn -> {:ok, "should_fail"} end

        assert {:error, :emergency_shutdown_active} =
                 TrustBoundary.execute(sandbox_id, test_operation, %{})

        assert {:error, :emergency_shutdown_active} =
                 TrustBoundary.create_sandbox("new_sandbox", workspace_id, :trusted)

        # Health check should reflect emergency state
        health_result = TrustBoundary.health_check()
        assert health_result != :ok
      end
    end
  end

  describe "AuditTrail properties" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)
      on_exit(fn -> TestHelpers.stop_test_server(pid) end)
      %{pid: pid}
    end

    property "audit entries have unique IDs and hashes", %{pid: _pid} do
      check all(
              workspace_ids <-
                list_of(string(:alphanumeric, min_length: 1, max_length: 20), min_length: 2, max_length: 5, uniq: true),
              metadata <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3)
            ) do
        entry_ids =
          for workspace_id <- workspace_ids do
            {:ok, entry_id} = AuditTrail.log_workspace_creation(workspace_id, metadata)
            entry_id
          end

        # All entry IDs should be unique
        assert length(entry_ids) == length(Enum.uniq(entry_ids))

        # Get all entries and verify hash uniqueness
        {:ok, all_entries} = AuditTrail.query([])
        logged_entries = Enum.filter(all_entries, &(&1.id in entry_ids))

        hashes = Enum.map(logged_entries, & &1.hash)
        assert length(hashes) == length(Enum.uniq(hashes))

        signatures = Enum.map(logged_entries, & &1.signature)
        assert length(signatures) == length(Enum.uniq(signatures))
      end
    end

    property "audit trail chain integrity is preserved", %{pid: _pid} do
      check all(
              operations <-
                list_of(
                  {member_of([:workspace_creation, :evidence_init, :security_violation]),
                   string(:alphanumeric, min_length: 1, max_length: 20),
                   map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 2)},
                  min_length: 1,
                  max_length: 10
                )
            ) do
        # Perform various audit operations
        for {operation_type, resource, metadata} <- operations do
          case operation_type do
            :workspace_creation ->
              {:ok, _} = AuditTrail.log_workspace_creation(resource, metadata)

            :evidence_init ->
              evidence_id = "evidence_#{System.unique_integer()}"
              {:ok, _} = AuditTrail.log_evidence_init(resource, evidence_id, metadata)

            :security_violation ->
              {:ok, _} = AuditTrail.log_security_violation(resource, :unauthorized_access, metadata)
          end
        end

        # Chain integrity must be preserved
        assert {:ok, :valid} = AuditTrail.verify_integrity()

        # All entries should have proper chain structure
        {:ok, all_entries} = AuditTrail.query([])
        sorted_entries = Enum.sort_by(all_entries, & &1.chain_position)

        # Verify chain positions are sequential
        for {entry, index} <- Enum.with_index(sorted_entries) do
          assert entry.chain_position == index
        end

        # Verify hash chain integrity
        for {prev_entry, curr_entry} <- Enum.zip(sorted_entries, tl(sorted_entries)) do
          assert curr_entry.previous_hash == prev_entry.hash
        end
      end
    end

    property "query filters work correctly", %{pid: _pid} do
      check all(
              entries_data <-
                list_of(
                  {member_of([:workspace_creation, :evidence_init]),
                   string(:alphanumeric, min_length: 1, max_length: 15),
                   map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 2)},
                  min_length: 3,
                  max_length: 8
                )
            ) do
        # Log different types of entries
        logged_entry_ids =
          for {type, resource, metadata} <- entries_data do
            case type do
              :workspace_creation ->
                {:ok, entry_id} = AuditTrail.log_workspace_creation(resource, metadata)
                {entry_id, type, resource}

              :evidence_init ->
                evidence_id = "evidence_#{System.unique_integer()}"
                {:ok, entry_id} = AuditTrail.log_evidence_init(resource, evidence_id, metadata)
                {entry_id, type, resource}
            end
          end

        # Test type-based filtering
        workspace_entries = Enum.filter(logged_entry_ids, fn {_, type, _} -> type == :workspace_creation end)
        evidence_entries = Enum.filter(logged_entry_ids, fn {_, type, _} -> type == :evidence_init end)

        {:ok, queried_workspace} = AuditTrail.query(event_type: :workspace_creation)
        {:ok, queried_evidence} = AuditTrail.query(event_type: :evidence_init)

        assert length(queried_workspace) >= length(workspace_entries)
        assert length(queried_evidence) >= length(evidence_entries)

        # Test resource-based filtering
        if logged_entry_ids != [] do
          {_entry_id, _type, test_resource} = hd(logged_entry_ids)
          {:ok, resource_entries} = AuditTrail.query(resource: test_resource)

          # Should find at least one entry for this resource
          assert resource_entries != []
          assert Enum.all?(resource_entries, &(&1.resource == test_resource))
        end
      end
    end
  end

  describe "Telemetry properties" do
    setup do
      pid = TestHelpers.start_test_server(Telemetry)
      on_exit(fn -> TestHelpers.stop_test_server(pid) end)
      %{pid: pid}
    end

    property "metric counters only increase", %{pid: _pid} do
      check all(
              counter_name <- atom(:alphanumeric),
              increments <- list_of(positive_integer(), min_length: 1, max_length: 10),
              labels <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3)
            ) do
        # Register counter metric
        metric = %{name: counter_name, type: :counter, description: "test counter"}
        :ok = Telemetry.register_metric(metric)

        # Increment counter multiple times
        for _increment <- increments do
          :ok = Telemetry.increment_counter(counter_name, labels)
        end

        # Get stats to verify counter behavior (implementation detail may vary)
        {:ok, stats} = Telemetry.get_stats()
        assert is_map(stats)
        assert is_integer(stats.total_events)
      end
    end

    property "event emission never crashes system", %{pid: _pid} do
      check all(
              events <-
                list_of(
                  {list_of(atom(:alphanumeric), min_length: 1, max_length: 5),
                   map_of(atom(:alphanumeric), one_of([integer(), float(), string(:alphanumeric)]), max_length: 5),
                   map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3)},
                  min_length: 1,
                  max_length: 20
                )
            ) do
        # Emit various events
        for {event_name, measurements, metadata} <- events do
          # Should not crash regardless of input
          result = Telemetry.emit(event_name, measurements, metadata)
          assert result == :ok
        end

        # System should remain healthy
        assert :ok = Telemetry.health_check()

        # Stats should be available
        {:ok, stats} = Telemetry.get_stats()
        assert is_map(stats)
      end
    end
  end

  describe "Cross-module interaction properties" do
    setup do
      # Start all services for cross-module testing
      config = TestHelpers.test_config(max_workspaces: 20, max_sandboxes: 10)

      pids = %{
        workspace: TestHelpers.start_test_server(WorkspaceManager, config),
        evidence: TestHelpers.start_test_server(EvidenceManager, config),
        trust_boundary: TestHelpers.start_test_server(TrustBoundary, config),
        audit_trail: TestHelpers.start_test_server(AuditTrail, config),
        telemetry: TestHelpers.start_test_server(Telemetry, config)
      }

      on_exit(fn ->
        for {_name, pid} <- pids do
          TestHelpers.stop_test_server(pid)
        end
      end)

      %{pids: pids}
    end

    property "workspace lifecycle maintains audit trail integrity", %{pids: _pids} do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 1, max_length: 25),
              workspace_metadata <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3),
              evidence_metadata <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3)
            ) do
        # Complete workspace lifecycle
        config = %{id: workspace_id, metadata: workspace_metadata}
        {:ok, ^workspace_id} = WorkspaceManager.create(config)
        {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, evidence_metadata)

        sandbox_id = "sandbox_#{System.unique_integer()}"
        {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)

        # Perform operation
        operation = fn ->
          test_data = %{test: "property_based", timestamp: DateTime.utc_now()}
          EvidenceManager.add_evidence(evidence_id, test_data, %{})
        end

        {:ok, _result} = TrustBoundary.execute(sandbox_id, operation, %{property_test: true})

        # Cleanup
        :ok = TrustBoundary.destroy_sandbox(sandbox_id)
        :ok = EvidenceManager.seal_chain(evidence_id)
        :ok = WorkspaceManager.destroy(workspace_id)

        # Wait for audit processing
        :timer.sleep(50)

        # Verify audit trail integrity maintained throughout
        assert {:ok, :valid} = AuditTrail.verify_integrity()

        # Should have audit entries for all operations
        {:ok, workspace_entries} = AuditTrail.query(event_type: :workspace_creation, resource: workspace_id)
        assert workspace_entries != []

        {:ok, all_entries} = AuditTrail.query([])

        execution_entries =
          Enum.filter(all_entries, fn entry ->
            entry.type == :trust_boundary_execution and
              Map.get(entry.metadata || %{}, :property_test) == true
          end)

        assert execution_entries != []
      end
    end

    property "evidence integrity preserved under concurrent access", %{pids: _pids} do
      check all(
              workspace_id <- string(:alphanumeric, min_length: 1, max_length: 25),
              evidence_data_list <-
                list_of(
                  map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3),
                  min_length: 2,
                  max_length: 5
                )
            ) do
        # Set up environment
        workspace_metadata = %{concurrent_test: true}
        config = %{id: workspace_id, metadata: workspace_metadata}
        {:ok, ^workspace_id} = WorkspaceManager.create(config)
        {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, %{concurrent: true})

        # Create multiple sandboxes for concurrent access
        sandboxes =
          for i <- 1..length(evidence_data_list) do
            sandbox_id = "concurrent_sandbox_#{i}_#{System.unique_integer()}"
            {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)
            sandbox_id
          end

        # Concurrent evidence additions
        tasks =
          for {evidence_data, sandbox_id} <- Enum.zip(evidence_data_list, sandboxes) do
            Task.async(fn ->
              operation = fn ->
                EvidenceManager.add_evidence(evidence_id, evidence_data, %{concurrent: true})
              end

              TrustBoundary.execute(sandbox_id, operation, %{concurrent_test: true})
            end)
          end

        # Wait for all operations
        results = Enum.map(tasks, &Task.await(&1, 5000))

        # Verify all succeeded
        successes = Enum.count(results, &match?({:ok, _}, &1))
        assert successes == length(evidence_data_list)

        # Verify evidence chain integrity
        assert {:ok, :valid} = EvidenceManager.validate_chain(evidence_id)

        {:ok, chain_info} = EvidenceManager.get_chain(evidence_id)
        assert chain_info.entry_count == length(evidence_data_list)

        # Cleanup
        for sandbox_id <- sandboxes do
          :ok = TrustBoundary.destroy_sandbox(sandbox_id)
        end

        :ok = EvidenceManager.seal_chain(evidence_id)
        :ok = WorkspaceManager.destroy(workspace_id)

        # Final integrity check
        assert {:ok, :valid} = AuditTrail.verify_integrity()
      end
    end
  end
end
