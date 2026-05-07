defmodule PrismaticPerimeterCore.FullSystemE2ETest do
  @moduledoc """
  End-to-End tests for PrismaticPerimeterCore.

  Tests complete system behavior from external API perspective,
  simulating real-world usage scenarios following NMND doctrine.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterCore.{
    Application,
    WorkspaceManager,
    EvidenceManager,
    TrustBoundary,
    AuditTrail,
    Telemetry,
    TestHelpers
  }

  @moduletag :e2e

  describe "Enterprise security workflow E2E" do
    setup do
      # Start the complete application stack
      config = TestHelpers.test_config(
        max_workspaces: 50,
        max_sandboxes: 20,
        max_chain_length: 1000,
        retention_days: 365,
        buffer_size: 10_000,
        flush_interval_ms: 50
      )

      {:ok, app_pid} = Application.start_link(config)

      # Ensure all services are fully operational
      TestHelpers.wait_until(fn ->
        Application.health_check() == :ok and
        Application.get_system_status() |> elem(0) == :ok
      end, 10_000)

      on_exit(fn ->
        if Process.alive?(app_pid) do
          GenServer.stop(app_pid, :normal, 2000)
        end
      end)

      %{app_pid: app_pid, config: config}
    end

    test "multi-tenant secure document processing pipeline", %{app_pid: app_pid} do
      # Scenario: Multiple tenants processing sensitive documents with full audit trail

      tenants = [
        %{id: "tenant_alpha", classification: :confidential, trust_level: :verified},
        %{id: "tenant_beta", classification: :secret, trust_level: :trusted},
        %{id: "tenant_gamma", classification: :top_secret, trust_level: :semi_trusted}
      ]

      # Step 1: Set up tenant workspaces
      tenant_data = for tenant <- tenants do
        workspace_id = "#{tenant.id}_workspace_#{System.unique_integer()}"
        workspace_metadata = %{
          tenant_id: tenant.id,
          classification: tenant.classification,
          created_by: "e2e_test_system",
          purpose: "document_processing"
        }

        assert {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, workspace_metadata)

        # Initialize evidence chain for audit trail
        evidence_metadata = %{
          tenant_id: tenant.id,
          classification: tenant.classification,
          workflow: "document_processing_pipeline"
        }
        assert {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, evidence_metadata)

        # Create secure execution environment
        sandbox_id = "#{tenant.id}_processor_#{System.unique_integer()}"
        assert {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, tenant.trust_level)

        %{
          tenant: tenant,
          workspace_id: workspace_id,
          evidence_id: evidence_id,
          sandbox_id: sandbox_id
        }
      end

      # Step 2: Simulate document processing for each tenant
      processing_tasks = for %{tenant: tenant, evidence_id: evidence_id, sandbox_id: sandbox_id} <- tenant_data do
        Task.async(fn ->
          documents = for i <- 1..5, do: "document_#{i}.pdf"

          document_results = for {document, index} <- Enum.with_index(documents, 1) do
            # Document processing operation
            processing_operation = fn ->
              # Simulate document analysis
              processing_start = System.monotonic_time(:microsecond)

              # Simulate processing time based on classification
              processing_time = case tenant.classification do
                :confidential -> :rand.uniform(50) + 10
                :secret -> :rand.uniform(100) + 50
                :top_secret -> :rand.uniform(200) + 100
              end
              :timer.sleep(processing_time)

              processing_end = System.monotonic_time(:microsecond)
              duration_us = processing_end - processing_start

              # Generate processing result
              result = %{
                document: document,
                status: "processed",
                classification: tenant.classification,
                processing_duration_us: duration_us,
                extracted_entities: for(i <- 1..3, do: "entity_#{i}"),
                security_score: :rand.uniform(100),
                checksum: :crypto.hash(:sha256, document) |> Base.encode16()
              }

              # Record evidence of processing
              evidence_data = %{
                operation: "document_processing",
                input: document,
                result: result,
                timestamp: DateTime.utc_now(),
                processor_version: "1.0.0"
              }

              evidence_metadata = %{
                tenant_id: tenant.id,
                classification: tenant.classification,
                document_index: index,
                processing_duration_us: duration_us
              }

              case EvidenceManager.add_evidence(evidence_id, evidence_data, evidence_metadata) do
                {:ok, evidence_hash} -> {:ok, {result, evidence_hash}}
                error -> error
              end
            end

            execution_context = %{
              tenant_id: tenant.id,
              document: document,
              classification: tenant.classification,
              operation_id: "doc_process_#{index}"
            }

            # Execute in sandboxed environment
            case TrustBoundary.execute(sandbox_id, processing_operation, execution_context) do
              {:ok, {result, evidence_hash}} ->
                {:ok, Map.put(result, :evidence_hash, evidence_hash)}
              error -> error
            end
          end

          {tenant.id, document_results}
        end)
      end

      # Wait for all processing to complete
      tenant_results = Enum.map(processing_tasks, &Task.await(&1, 30_000))

      # Step 3: Verify all documents processed successfully
      for {tenant_id, document_results} <- tenant_results do
        successes = Enum.count(document_results, &match?({:ok, _}, &1))
        assert successes == 5, "All documents should be processed for #{tenant_id}"

        # Verify all documents have evidence hashes
        for {:ok, result} <- document_results do
          assert Map.has_key?(result, :evidence_hash)
          assert is_binary(result.evidence_hash)
        end
      end

      # Step 4: Verify evidence chain integrity for all tenants
      for %{evidence_id: evidence_id} <- tenant_data do
        assert {:ok, true} = EvidenceManager.verify_chain_integrity(evidence_id)

        {:ok, chain_info} = EvidenceManager.get_chain_info(evidence_id)
        assert chain_info.entry_count == 5 # 5 documents processed
        assert chain_info.status == :active
      end

      # Step 5: Verify comprehensive audit trail
      TestHelpers.wait_until(fn ->
        {:ok, all_entries} = AuditTrail.query(%{})
        length(all_entries) >= 15 # 3 tenants * 5 operations minimum
      end, 5000)

      {:ok, all_audit_entries} = AuditTrail.query(%{})

      # Should have workspace creation entries
      workspace_entries = Enum.filter(all_audit_entries, &(&1.type == :workspace_creation))
      assert length(workspace_entries) == 3

      # Should have evidence initialization entries
      evidence_entries = Enum.filter(all_audit_entries, &(&1.type == :evidence_init))
      assert length(evidence_entries) == 3

      # Should have trust boundary execution entries
      execution_entries = Enum.filter(all_audit_entries, &(&1.type == :trust_boundary_execution))
      assert length(execution_entries) >= 15 # 3 tenants * 5 executions

      # Step 6: Generate compliance report
      compliance_filters = %{
        start_time: DateTime.add(DateTime.utc_now(), -3600, :second), # Last hour
        end_time: DateTime.utc_now()
      }

      {:ok, compliance_export} = AuditTrail.export_for_compliance(compliance_filters, :json)
      {:ok, compliance_data} = Jason.decode(compliance_export)

      assert is_list(compliance_data)
      assert length(compliance_data) >= 15

      # Verify compliance data includes all required fields
      for entry <- compliance_data do
        assert Map.has_key?(entry, "id")
        assert Map.has_key?(entry, "type")
        assert Map.has_key?(entry, "timestamp")
        assert Map.has_key?(entry, "actor")
        assert Map.has_key?(entry, "resource")
        assert Map.has_key?(entry, "action")
        assert Map.has_key?(entry, "compliance_level")
        assert Map.has_key?(entry, "hash")
        assert Map.has_key?(entry, "signature")
      end

      # Step 7: Verify telemetry captured all operations
      {:ok, telemetry_stats} = Telemetry.get_stats()
      assert telemetry_stats.total_events >= 20
      assert telemetry_stats.events_per_second > 0

      # Step 8: Test system status and health monitoring
      {:ok, system_status} = Application.get_system_status()

      assert Map.has_key?(system_status, :application)
      assert Map.has_key?(system_status, :services)
      assert Map.has_key?(system_status, :system)

      # Verify all services are healthy
      assert system_status.services.workspace_manager.workspace_count == 3
      assert system_status.services.evidence_manager.total_chains == 3
      assert system_status.services.trust_boundary.active_sandboxes == 3
      assert system_status.services.audit_trail.total_entries >= 15

      # Step 9: Clean up tenant environments
      for %{workspace_id: workspace_id, evidence_id: evidence_id, sandbox_id: sandbox_id} <- tenant_data do
        # Seal evidence chains before cleanup
        :ok = EvidenceManager.seal_chain(evidence_id)

        # Verify sealed chains are read-only
        test_data = %{test: "should_fail"}
        assert {:error, :chain_not_active} = EvidenceManager.add_evidence(evidence_id, test_data, %{})

        # Clean up sandbox and workspace
        :ok = TrustBoundary.destroy_sandbox(sandbox_id)
        :ok = WorkspaceManager.destroy_workspace(workspace_id)
      end

      # Step 10: Final integrity verification
      assert :ok = AuditTrail.verify_integrity()
      assert :ok = Application.health_check()

      # Verify cleanup was audited
      TestHelpers.wait_until(fn ->
        {:ok, entries} = AuditTrail.query(%{type: :workspace_destruction})
        length(entries) == 3
      end, 2000)
    end

    test "security incident response workflow", %{app_pid: app_pid} do
      # Scenario: Security incident detection, response, and forensic analysis

      # Step 1: Set up monitoring environment
      workspace_id = "security_monitoring_#{System.unique_integer()}"
      workspace_metadata = %{
        purpose: "security_monitoring",
        classification: :restricted,
        monitoring_enabled: true
      }

      {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, workspace_metadata)
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, %{monitoring: true})

      # Create multiple sandboxes with different trust levels
      sandboxes = [
        %{id: "untrusted_user", trust_level: :untrusted, behavior: :suspicious},
        %{id: "normal_user", trust_level: :trusted, behavior: :normal},
        %{id: "admin_user", trust_level: :verified, behavior: :privileged}
      ]

      sandbox_data = for sandbox <- sandboxes do
        sandbox_id = "#{sandbox.id}_#{System.unique_integer()}"
        {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, sandbox.trust_level)
        Map.put(sandbox, :sandbox_id, sandbox_id)
      end

      # Step 2: Simulate normal and suspicious activities
      activity_tasks = for sandbox <- sandbox_data do
        Task.async(fn ->
          activities = case sandbox.behavior do
            :suspicious -> [
              {:unauthorized_access, "attempting to read admin files"},
              {:resource_abuse, "excessive memory allocation"},
              {:timeout_violation, "operation exceeding time limits"}
            ]
            :normal -> [
              {:file_access, "reading user documents"},
              {:data_processing, "processing user data"},
              {:api_call, "calling authorized endpoint"}
            ]
            :privileged -> [
              {:admin_access, "accessing system configuration"},
              {:user_management, "creating new user account"},
              {:security_audit, "reviewing access logs"}
            ]
          end

          activity_results = for {activity_type, description} <- activities do
            operation = fn ->
              case activity_type do
                :unauthorized_access ->
                  # Simulate unauthorized access attempt
                  :timer.sleep(100)
                  # This should trigger a security violation
                  raise "Access denied: insufficient privileges"

                :resource_abuse ->
                  # Simulate resource abuse
                  large_data = String.duplicate("x", 10_000)
                  {:error, :resource_limit_exceeded}

                :timeout_violation ->
                  # Simulate timeout violation for untrusted sandbox
                  if sandbox.trust_level == :untrusted do
                    :timer.sleep(15_000) # Exceeds untrusted limit
                  else
                    :timer.sleep(100)
                  end
                  {:ok, "operation_complete"}

                _ ->
                  # Normal operation
                  :timer.sleep(:rand.uniform(50) + 10)
                  {:ok, description}
              end
            end

            execution_context = %{
              activity_type: activity_type,
              user_type: sandbox.behavior,
              trust_level: sandbox.trust_level,
              description: description
            }

            result = TrustBoundary.execute(sandbox.sandbox_id, operation, execution_context)

            # Log security violations when they occur
            case result do
              {:error, error_type} when error_type in [:execution_timeout, :resource_limit_exceeded] ->
                violation_details = %{
                  activity_type: activity_type,
                  user_type: sandbox.behavior,
                  trust_level: sandbox.trust_level,
                  error: error_type,
                  sandbox_id: sandbox.sandbox_id,
                  detected_at: DateTime.utc_now()
                }
                {:ok, _} = AuditTrail.log_security_violation(sandbox.sandbox_id, error_type, violation_details)

              {:error, {:execution_failed, _}} ->
                violation_details = %{
                  activity_type: activity_type,
                  user_type: sandbox.behavior,
                  trust_level: sandbox.trust_level,
                  violation_type: :unauthorized_access,
                  sandbox_id: sandbox.sandbox_id,
                  detected_at: DateTime.utc_now()
                }
                {:ok, _} = AuditTrail.log_security_violation(sandbox.sandbox_id, :unauthorized_access, violation_details)

              _ -> :ok
            end

            {activity_type, result}
          end

          {sandbox.behavior, activity_results}
        end)
      end

      # Wait for all activities to complete
      all_results = Enum.map(activity_tasks, &Task.await(&1, 20_000))

      # Step 3: Verify security violations were detected and logged
      TestHelpers.wait_until(fn ->
        {:ok, violations} = AuditTrail.query(%{type: :security_violation})
        length(violations) >= 3 # At least 3 violations from suspicious user
      end, 5000)

      {:ok, security_violations} = AuditTrail.query(%{type: :security_violation})
      assert length(security_violations) >= 3

      # Verify all violations are forensic level
      for violation <- security_violations do
        assert violation.compliance_level == :forensic
        assert violation.type == :security_violation
        assert Map.has_key?(violation.metadata || %{}, :detected_at)
      end

      # Step 4: Perform incident analysis
      incident_analysis = %{
        incident_id: "INC_#{System.unique_integer()}",
        detected_at: DateTime.utc_now(),
        classification: :security_breach_attempt,
        severity: :high,
        affected_resources: Enum.map(sandbox_data, & &1.sandbox_id),
        violations_count: length(security_violations),
        response_status: :investigating
      }

      # Log incident in evidence chain
      {:ok, incident_hash} = EvidenceManager.add_evidence(evidence_id, incident_analysis, %{
        incident_response: true,
        classification: :forensic
      })

      # Step 5: Generate forensic report
      forensic_filters = %{
        compliance_level: :forensic,
        start_time: DateTime.add(DateTime.utc_now(), -600, :second) # Last 10 minutes
      }

      {:ok, forensic_export} = AuditTrail.export_for_compliance(forensic_filters, :json)
      {:ok, forensic_data} = Jason.decode(forensic_export)

      # Verify forensic report completeness
      assert length(forensic_data) >= length(security_violations)

      for entry <- forensic_data do
        assert entry["compliance_level"] == "forensic"
        assert entry["type"] == "security_violation"
        assert Map.has_key?(entry, "metadata")
      end

      # Step 6: Test emergency response
      # Trigger emergency shutdown due to security incident
      :ok = TrustBoundary.emergency_shutdown("Security incident detected: multiple violations")

      # Verify all operations are blocked
      test_operation = fn -> {:ok, "should_be_blocked"} end

      for %{sandbox_id: sandbox_id} <- sandbox_data do
        assert {:error, :emergency_shutdown_active} = TrustBoundary.execute(sandbox_id, test_operation, %{})
      end

      # Verify emergency status in health checks
      health_results = [
        TrustBoundary.health_check(),
        Application.health_check()
      ]

      # At least one should report emergency state
      emergency_detected = Enum.any?(health_results, fn result ->
        match?({:error, :emergency_shutdown_active}, result) or
        match?({:error, _}, result)
      end)
      assert emergency_detected

      # Step 7: Verify incident evidence integrity
      assert {:ok, true} = EvidenceManager.verify_chain_integrity(evidence_id)
      assert :ok = AuditTrail.verify_integrity()

      {:ok, final_chain_info} = EvidenceManager.get_chain_info(evidence_id)
      assert final_chain_info.entry_count >= 1 # Incident analysis entry
      assert final_chain_info.current_hash == incident_hash
    end

    test "high-availability and disaster recovery", %{app_pid: app_pid} do
      # Scenario: System resilience under failure conditions

      # Step 1: Establish baseline operations
      workspace_id = "ha_test_workspace"
      workspace_metadata = %{purpose: "high_availability_test", critical: true}

      {:ok, ^workspace_id} = WorkspaceManager.create_workspace(workspace_id, workspace_metadata)
      {:ok, evidence_id} = EvidenceManager.create_evidence_chain(workspace_id, %{ha_test: true})

      sandbox_id = "ha_test_sandbox"
      {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)

      # Perform initial operations to establish baseline
      baseline_operations = for i <- 1..3 do
        operation = fn ->
          evidence_data = %{
            baseline_operation: i,
            timestamp: DateTime.utc_now(),
            status: :completed
          }
          EvidenceManager.add_evidence(evidence_id, evidence_data, %{baseline: true})
        end

        {:ok, _result} = TrustBoundary.execute(sandbox_id, operation, %{baseline_op: i})
      end

      # Verify baseline state
      {:ok, baseline_chain_info} = EvidenceManager.get_chain_info(evidence_id)
      assert baseline_chain_info.entry_count == 3

      # Step 2: Simulate service restart (disaster recovery test)
      initial_system_status = Application.get_system_status()

      # Restart services
      :ok = Application.restart_services()

      # Wait for recovery
      TestHelpers.wait_until(fn ->
        Application.health_check() == :ok
      end, 10_000)

      # Step 3: Verify system state after recovery
      post_recovery_health = [
        WorkspaceManager.health_check(),
        EvidenceManager.health_check(),
        TrustBoundary.health_check(),
        AuditTrail.health_check(),
        Telemetry.health_check()
      ]

      # All services should be healthy after recovery
      assert Enum.all?(post_recovery_health, &(&1 == :ok))

      # Step 4: Verify data integrity after recovery
      assert :ok = AuditTrail.verify_integrity()

      # Step 5: Test continued operations after recovery
      post_recovery_operations = for i <- 4..6 do
        operation = fn ->
          evidence_data = %{
            post_recovery_operation: i,
            timestamp: DateTime.utc_now(),
            recovery_test: true
          }
          EvidenceManager.add_evidence(evidence_id, evidence_data, %{post_recovery: true})
        end

        sandbox_exists = case TrustBoundary.get_sandbox_info(sandbox_id) do
          {:ok, _info} -> true
          {:error, :sandbox_not_found} -> false
        end

        if not sandbox_exists do
          {:ok, ^sandbox_id} = TrustBoundary.create_sandbox(sandbox_id, workspace_id, :trusted)
        end

        TrustBoundary.execute(sandbox_id, operation, %{recovery_op: i})
      end

      # Verify all post-recovery operations succeeded
      successes = Enum.count(post_recovery_operations, &match?({:ok, _}, &1))
      assert successes == 3

      # Step 6: Verify complete evidence chain integrity
      assert {:ok, true} = EvidenceManager.verify_chain_integrity(evidence_id)

      {:ok, final_chain_info} = EvidenceManager.get_chain_info(evidence_id)
      assert final_chain_info.entry_count >= 6 # 3 baseline + 3 recovery

      # Step 7: Verify audit trail completeness
      {:ok, all_audit_entries} = AuditTrail.query(%{})

      # Should have entries for workspace creation, evidence init, and executions
      workspace_entries = Enum.filter(all_audit_entries, &(&1.resource == workspace_id))
      assert not Enum.empty?(workspace_entries)

      execution_entries = Enum.filter(all_audit_entries, &(&1.type == :trust_boundary_execution))
      assert length(execution_entries) >= 6

      # Step 8: Generate final compliance report
      {:ok, final_report} = AuditTrail.export_for_compliance(%{}, :json)
      {:ok, report_data} = Jason.decode(final_report)

      # Verify report includes recovery operations
      recovery_entries = Enum.filter(report_data, fn entry ->
        Map.get(entry["metadata"] || %{}, "post_recovery") == true
      end)
      assert length(recovery_entries) >= 3

      # Cleanup
      :ok = TrustBoundary.destroy_sandbox(sandbox_id)
      :ok = EvidenceManager.seal_chain(evidence_id)
      :ok = WorkspaceManager.destroy_workspace(workspace_id)
    end
  end
end
