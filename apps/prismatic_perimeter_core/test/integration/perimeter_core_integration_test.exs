defmodule PrismaticPerimeterCore.PerimeterCoreIntegrationTest do
  @moduledoc """
  Integration tests for PrismaticPerimeterCore.

  Tests the interaction between all modules: WorkspaceManager, EvidenceManager,
  TrustBoundary, AuditTrail, and Telemetry in realistic workflows following NMND doctrine.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterCore.{
    Application,
    AuditTrail,
    EvidenceManager,
    Telemetry,
    TestHelpers,
    TrustBoundary,
    WorkspaceManager
  }

  @moduletag :integration

  describe "Full perimeter core workflow" do
    setup do
      # Start the application with test configuration
      config =
        TestHelpers.test_config(
          max_workspaces: 10,
          max_sandboxes: 5,
          max_chain_length: 100,
          buffer_size: 1000,
          flush_interval_ms: 100
        )

      {:ok, app_pid} = Application.start_link(config)

      # Wait for all services to be ready
      TestHelpers.wait_until(fn -> Application.health_check() == :ok end, 5000)

      on_exit(fn ->
        if Process.alive?(app_pid) do
          GenServer.stop(app_pid, :normal, 1000)
        end
      end)

      %{app_pid: app_pid, config: config}
    end

    test "complete secure workspace execution workflow", %{app_pid: _app_pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      workspace_metadata = TestHelpers.test_workspace_metadata()

      # Step 1: Create workspace (WorkspaceManager + AuditTrail integration)
      config = %{id: workspace_id, metadata: workspace_metadata}
      assert {:ok, ^workspace_id} = WorkspaceManager.create(config)

      # Verify audit trail captured workspace creation
      TestHelpers.wait_until(fn ->
        {:ok, entries} = AuditTrail.query(event_type: :workspace_creation, resource: workspace_id)
        entries != []
      end)

      {:ok, audit_entries} = AuditTrail.query(event_type: :workspace_creation, resource: workspace_id)
      assert length(audit_entries) == 1
      workspace_audit = hd(audit_entries)
      assert workspace_audit.resource == workspace_id
      assert workspace_audit.action == "workspace.create"

      # Step 2: Initialize evidence chain (EvidenceManager + AuditTrail integration)
      evidence_metadata = TestHelpers.test_evidence_metadata()
      assert {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, evidence_metadata)

      # Verify audit trail captured evidence initialization
      TestHelpers.wait_until(fn ->
        {:ok, entries} = AuditTrail.query(event_type: :evidence_init)
        Enum.any?(entries, &(&1.resource == evidence_id))
      end)

      # Step 3: Create trust boundary sandbox (TrustBoundary + AuditTrail integration)
      sandbox_id = "secure_sandbox_#{System.unique_integer()}"
      assert {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)

      # Verify sandbox was created with proper trust level
      {:ok, sandbox_info} = TrustBoundary.get_sandbox_info(sandbox_id)
      assert sandbox_info.workspace_id == workspace_id
      assert sandbox_info.trust_level == :trusted

      # Step 4: Execute secure operation (TrustBoundary + EvidenceManager integration)
      secure_operation = fn ->
        # Simulate secure operation that generates evidence
        operation_result = %{
          action: "data_processing",
          input_size: 1024,
          output_size: 2048,
          checksum: "abc123def456"
        }

        # Add evidence of the operation
        evidence_data = %{
          operation: "secure_data_processing",
          timestamp: DateTime.utc_now(),
          result: operation_result
        }

        evidence_meta = %{trust_level: :trusted, sandbox_id: sandbox_id}

        case EvidenceManager.add_evidence(evidence_id, evidence_data, evidence_meta) do
          {:ok, evidence_hash} -> {:ok, {operation_result, evidence_hash}}
          error -> error
        end
      end

      execution_context = %{
        operation: "secure_data_processing",
        workspace_id: workspace_id,
        evidence_chain: evidence_id
      }

      assert {:ok, {operation_result, evidence_hash}} =
               TrustBoundary.execute(sandbox_id, secure_operation, execution_context)

      assert is_map(operation_result)
      assert is_binary(evidence_hash)

      # Step 5: Verify evidence chain integrity
      assert {:ok, :valid} = EvidenceManager.validate_chain(evidence_id)

      {:ok, chain_info} = EvidenceManager.get_chain(evidence_id)
      assert chain_info.entry_count == 1

      # Step 6: Verify audit trail captured execution
      TestHelpers.wait_until(fn ->
        {:ok, entries} = AuditTrail.query(event_type: :trust_boundary_execution)
        Enum.any?(entries, &(&1.resource == sandbox_id))
      end)

      {:ok, execution_audit_entries} = AuditTrail.query(event_type: :trust_boundary_execution, resource: sandbox_id)
      assert execution_audit_entries != []

      # Step 7: Verify telemetry captured all operations
      TestHelpers.wait_until(fn ->
        {:ok, stats} = Telemetry.get_stats()
        stats.total_events > 0
      end)

      {:ok, telemetry_stats} = Telemetry.get_stats()
      # workspace, evidence, sandbox, execution events
      assert telemetry_stats.total_events >= 4

      # Step 8: Clean up and verify audit trail
      :ok = TrustBoundary.destroy_sandbox(sandbox_id)
      :ok = EvidenceManager.seal_chain(evidence_id)
      :ok = WorkspaceManager.destroy(workspace_id)

      # Final verification: All operations should be audited
      {:ok, all_audit_entries} = AuditTrail.query([])

      workspace_operations =
        Enum.filter(all_audit_entries, fn entry ->
          entry.resource == workspace_id or
            Map.get(entry.metadata || %{}, :workspace_id) == workspace_id or
            String.contains?(to_string(entry.resource), workspace_id)
        end)

      # create, evidence init, destroy
      assert length(workspace_operations) >= 3
    end

    test "security violation detection and response", %{app_pid: _app_pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      workspace_metadata = TestHelpers.test_workspace_metadata()

      # Create workspace and sandbox
      config = %{id: workspace_id, metadata: workspace_metadata}
      {:ok, ^workspace_id} = WorkspaceManager.create(config)
      sandbox_id = "violation_test_sandbox"
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)

      # Attempt operation that exceeds untrusted limits
      violation_operation = fn ->
        # Simulate operation that takes too long for untrusted sandbox
        # Exceeds untrusted timeout
        :timer.sleep(15_000)
        {:ok, "should_not_complete"}
      end

      # Execute and expect timeout/violation
      result = TrustBoundary.execute(sandbox_id, violation_operation, %{operation: "timeout_violation"})
      assert result == {:error, :execution_timeout}

      # Manually log security violation
      violation_details = %{
        violation_type: :execution_timeout,
        sandbox_id: sandbox_id,
        trust_level: :untrusted,
        attempted_duration: 15_000,
        allowed_duration: 10_000
      }

      {:ok, _violation_entry_id} = AuditTrail.log_security_violation(sandbox_id, :execution_timeout, violation_details)

      # Verify violation was logged
      {:ok, violation_entries} = AuditTrail.query(event_type: :security_violation, resource: sandbox_id)
      assert violation_entries != []

      violation_entry = hd(violation_entries)
      assert violation_entry.compliance_level == :forensic
      assert violation_entry.metadata == violation_details

      # Cleanup
      :ok = TrustBoundary.destroy_sandbox(sandbox_id)
      :ok = WorkspaceManager.destroy(workspace_id)
    end

    test "concurrent operations maintain consistency", %{app_pid: _app_pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      workspace_metadata = TestHelpers.test_workspace_metadata()

      # Create workspace and evidence chain
      config = %{id: workspace_id, metadata: workspace_metadata}
      {:ok, ^workspace_id} = WorkspaceManager.create(config)
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, TestHelpers.test_evidence_metadata())

      # Create multiple sandboxes
      sandbox_ids =
        for i <- 1..3 do
          sandbox_id = "concurrent_sandbox_#{i}"
          {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)
          sandbox_id
        end

      # Run concurrent operations
      tasks =
        for {sandbox_id, i} <- Enum.with_index(sandbox_ids, 1) do
          Task.async(fn ->
            operation = fn ->
              evidence_data = %{
                concurrent_operation: i,
                timestamp: DateTime.utc_now(),
                data: "test_data_#{i}"
              }

              evidence_meta = %{sandbox_id: sandbox_id, operation_id: i}

              case EvidenceManager.add_evidence(evidence_id, evidence_data, evidence_meta) do
                {:ok, hash} -> {:ok, {i, hash}}
                error -> error
              end
            end

            TrustBoundary.execute(sandbox_id, operation, %{operation: "concurrent_#{i}"})
          end)
        end

      # Wait for all operations to complete
      results = Enum.map(tasks, &Task.await(&1, 10_000))
      successes = Enum.count(results, &match?({:ok, _}, &1))

      assert successes == 3

      # Verify evidence chain integrity after concurrent operations
      assert {:ok, :valid} = EvidenceManager.validate_chain(evidence_id)

      {:ok, chain_info} = EvidenceManager.get_chain(evidence_id)
      assert chain_info.entry_count == 3

      # Verify audit trail integrity
      assert {:ok, :valid} = AuditTrail.verify_integrity()

      # Cleanup
      for sandbox_id <- sandbox_ids do
        :ok = TrustBoundary.destroy_sandbox(sandbox_id)
      end

      :ok = EvidenceManager.seal_chain(evidence_id)
      :ok = WorkspaceManager.destroy(workspace_id)
    end

    test "emergency shutdown cascades correctly", %{app_pid: _app_pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      workspace_metadata = TestHelpers.test_workspace_metadata()

      # Create workspace and sandbox
      config = %{id: workspace_id, metadata: workspace_metadata}
      {:ok, ^workspace_id} = WorkspaceManager.create(config)
      sandbox_id = "emergency_test_sandbox"
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :untrusted)

      # Trigger emergency shutdown
      :ok = TrustBoundary.emergency_shutdown("integration_test_emergency")

      # Verify all operations are blocked
      operation = fn -> {:ok, "should_be_blocked"} end

      assert {:error, :emergency_shutdown_active} = TrustBoundary.execute(sandbox_id, operation, %{})

      assert {:error, :emergency_shutdown_active} =
               TrustBoundary.create_sandbox("new_sandbox", workspace_id, :untrusted)

      # Verify emergency shutdown is reflected in system status
      {:ok, trust_boundary_status} = TrustBoundary.get_system_status()
      assert trust_boundary_status.emergency_shutdown == true

      # Health checks should reflect emergency state
      health_result = TrustBoundary.health_check()

      assert health_result == {:error, :emergency_shutdown_active} or
               match?({:error, [emergency_shutdown: true]}, health_result) or
               match?({:error, _}, health_result)
    end

    test "compliance export includes all audit data", %{app_pid: _app_pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      workspace_metadata = TestHelpers.test_workspace_metadata()

      # Generate comprehensive audit trail
      config = %{id: workspace_id, metadata: workspace_metadata}
      {:ok, ^workspace_id} = WorkspaceManager.create(config)
      {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, TestHelpers.test_evidence_metadata())

      sandbox_id = "compliance_test_sandbox"
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :verified)

      # Add evidence entry
      evidence_data = %{compliance_test: true, data: "sensitive_data"}
      evidence_meta = %{classification: "confidential"}
      {:ok, _evidence_hash} = EvidenceManager.add_evidence(evidence_id, evidence_data, evidence_meta)

      # Execute operation
      operation = fn -> {:ok, "compliance_operation_complete"} end
      {:ok, _result} = TrustBoundary.execute(sandbox_id, operation, %{compliance_test: true})

      # Log security event for comprehensive audit
      {:ok, _} =
        AuditTrail.log_security_violation("test_resource", :unauthorized_access, %{
          compliance_test: true,
          severity: :medium,
          detected_at: DateTime.utc_now()
        })

      # Wait for all audit entries to be processed
      TestHelpers.wait_until(
        fn ->
          {:ok, entries} = AuditTrail.query([])
          # workspace, evidence, execution, security violation
          length(entries) >= 4
        end,
        5000
      )

      # Export compliance data
      {:ok, json_export} = AuditTrail.export_compliance(format: :json)
      {:ok, parsed_export} = Jason.decode(json_export)

      assert is_list(parsed_export)
      assert length(parsed_export) >= 4

      # Verify all event types are included
      event_types = Enum.map(parsed_export, & &1["type"])
      assert "workspace_creation" in event_types
      assert "evidence_init" in event_types
      assert "trust_boundary_execution" in event_types
      assert "security_violation" in event_types

      # Cleanup
      :ok = TrustBoundary.destroy_sandbox(sandbox_id)
      :ok = EvidenceManager.seal_chain(evidence_id)
      :ok = WorkspaceManager.destroy(workspace_id)
    end

    test "system recovery after component failures", %{config: _config} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      workspace_metadata = TestHelpers.test_workspace_metadata()

      # Create initial state
      config = %{id: workspace_id, metadata: workspace_metadata}
      {:ok, ^workspace_id} = WorkspaceManager.create(config)
      {:ok, _evidence_id} = EvidenceManager.init_chain(workspace_id, TestHelpers.test_evidence_metadata())

      # Simulate service restart by restarting application
      Application.restart_services()

      # Wait for services to recover
      TestHelpers.wait_until(fn -> Application.health_check() == :ok end, 5000)

      # Verify services are operational after restart
      assert :ok = WorkspaceManager.health_check()
      assert :ok = EvidenceManager.health_check()
      assert :ok = TrustBoundary.health_check()
      assert :ok = AuditTrail.health_check()
      assert :ok = Telemetry.health_check()

      # Verify audit trail integrity is maintained
      assert {:ok, :valid} = AuditTrail.verify_integrity()

      # Should be able to continue operations
      sandbox_id = "recovery_test_sandbox"
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)

      operation = fn -> {:ok, "recovery_successful"} end
      {:ok, result} = TrustBoundary.execute(sandbox_id, operation, %{test: "recovery"})
      assert result == "recovery_successful"

      # Cleanup
      :ok = TrustBoundary.destroy_sandbox(sandbox_id)
      :ok = WorkspaceManager.destroy(workspace_id)
    end
  end

  describe "Performance under load" do
    @tag :performance
    test "handles sustained load", %{app_pid: _app_pid} do
      # Create multiple workspaces
      workspace_ids =
        for i <- 1..5 do
          workspace_id = "load_test_workspace_#{i}"
          workspace_metadata = Map.put(TestHelpers.test_workspace_metadata(), :load_test_id, i)
          config = %{id: workspace_id, metadata: workspace_metadata}
          {:ok, ^workspace_id} = WorkspaceManager.create(config)
          workspace_id
        end

      # Create evidence chains for each workspace
      evidence_ids =
        for workspace_id <- workspace_ids do
          {:ok, evidence_id} = EvidenceManager.init_chain(workspace_id, TestHelpers.test_evidence_metadata())
          evidence_id
        end

      # Create sandboxes and run operations
      tasks =
        for {workspace_id, evidence_id} <- Enum.zip(workspace_ids, evidence_ids) do
          Task.async(fn ->
            sandbox_id = "load_sandbox_#{System.unique_integer()}"
            {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)

            # Perform multiple operations per sandbox
            operation_results =
              for i <- 1..10 do
                operation = fn ->
                  evidence_data = %{
                    load_test_operation: i,
                    timestamp: DateTime.utc_now(),
                    # Some payload
                    data: String.duplicate("x", 100)
                  }

                  evidence_meta = %{operation_number: i}

                  case EvidenceManager.add_evidence(evidence_id, evidence_data, evidence_meta) do
                    {:ok, hash} -> {:ok, hash}
                    error -> error
                  end
                end

                TrustBoundary.execute(sandbox_id, operation, %{load_test: true, operation: i})
              end

            :ok = TrustBoundary.destroy_sandbox(sandbox_id)
            operation_results
          end)
        end

      # Wait for all load tasks to complete
      results = Enum.map(tasks, &Task.await(&1, 30_000))

      # Verify all operations succeeded
      for task_results <- results do
        successes = Enum.count(task_results, &match?({:ok, _}, &1))
        assert successes == 10
      end

      # Verify system integrity after load
      assert :ok = Application.health_check()
      assert {:ok, :valid} = AuditTrail.verify_integrity()

      for evidence_id <- evidence_ids do
        assert {:ok, :valid} = EvidenceManager.validate_chain(evidence_id)
        :ok = EvidenceManager.seal_chain(evidence_id)
      end

      for workspace_id <- workspace_ids do
        :ok = WorkspaceManager.destroy(workspace_id)
      end

      # Verify telemetry captured the load
      {:ok, telemetry_stats} = Telemetry.get_stats()
      # At least 50 operations
      assert telemetry_stats.total_events >= 50
    end
  end
end
