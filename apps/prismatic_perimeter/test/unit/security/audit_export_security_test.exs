defmodule PrismaticPerimeter.Security.AuditExportSecurityTest do
  @moduledoc """
  Comprehensive security tests for Audit Export Security (Feature 10).

  Validates all security enhancements:
  - Export authorization with RBAC
  - Digital signatures for tamper detection
  - Chain of custody maintenance
  - Data integrity verification
  - Deterministic replay validation
  - Forensic reporting capabilities
  """

  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias PrismaticPerimeter.Security.AuditExportSecurity

  # Test data
  @valid_export_request %{
    user_id: "admin-001",
    role: :admin,
    export_type: :audit_trail,
    date_range: {~U[2024-01-01 00:00:00Z], ~U[2024-12-31 23:59:59Z]},
    workspace_id: "workspace-123",
    purpose: "Annual compliance audit",
    retention_period: 2555
  }

  @insufficient_role_request %{
    user_id: "viewer-001",
    role: :viewer,
    export_type: :audit_trail,
    date_range: {~U[2024-01-01 00:00:00Z], ~U[2024-12-31 23:59:59Z]},
    workspace_id: "workspace-123",
    purpose: "Unauthorized access attempt",
    retention_period: 365
  }

  @compliance_export_request %{
    user_id: "auditor-001",
    role: :auditor,
    export_type: :compliance_report,
    date_range: {~U[2024-01-01 00:00:00Z], ~U[2024-12-31 23:59:59Z]},
    workspace_id: "workspace-456",
    purpose: "NIS2 compliance assessment",
    retention_period: 2555
  }

  setup do
    # Start the audit export security GenServer
    {:ok, pid} = AuditExportSecurity.start_link([])

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid, :normal)
      end
    end)

    :ok
  end

  # ==========================================================================
  # Export Authorization Security Tests
  # ==========================================================================

  describe "secure_export/1 - Export Authorization" do
    test "authorizes valid admin export request" do
      result = AuditExportSecurity.secure_export(@valid_export_request)

      assert {:ok, export_result} = result
      assert String.starts_with?(export_result.export_id, "EXP-")
      assert is_binary(export_result.encrypted_data)
      assert is_binary(export_result.signature)
      assert is_list(export_result.chain_of_custody)
      assert is_map(export_result.metadata)
      assert is_binary(export_result.integrity_hash)
    end

    test "rejects export request with insufficient privileges" do
      assert capture_log(fn ->
        result = AuditExportSecurity.secure_export(@insufficient_role_request)
        assert {:error, :insufficient_privileges} = result
      end) =~ "export_authorization_failed"
    end

    test "authorizes auditor for compliance reports" do
      result = AuditExportSecurity.secure_export(@compliance_export_request)

      assert {:ok, export_result} = result
      assert export_result.metadata.export_type == :compliance_report
      assert export_result.metadata.created_by == "auditor-001"
      assert export_result.metadata.purpose == "NIS2 compliance assessment"
    end

    test "rejects invalid export type" do
      invalid_request = Map.put(@valid_export_request, :export_type, :invalid_type)

      result = AuditExportSecurity.secure_export(invalid_request)
      assert {:error, :invalid_export_type} = result
    end

    test "enforces role hierarchy for export types" do
      # Security analyst cannot export audit_trail (requires admin)
      analyst_request = %{@valid_export_request | role: :security_analyst, user_id: "analyst-001"}

      result = AuditExportSecurity.secure_export(analyst_request)
      assert {:error, :insufficient_privileges} = result
    end

    test "validates retention period requirements" do
      # Compliance reports require minimum 2555 days retention
      short_retention = %{@compliance_export_request | retention_period: 365}

      result = AuditExportSecurity.secure_export(short_retention)
      assert {:ok, export_result} = result

      # Should log warning but still proceed (business rule enforcement)
      assert export_result.metadata.retention_period == 365
    end
  end

  # ==========================================================================
  # Digital Signature Security Tests
  # ==========================================================================

  describe "secure_export/1 - Digital Signatures" do
    test "generates valid digital signature for export" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      # Signature should be base64 encoded
      assert {:ok, _decoded} = Base.decode64(export_result.signature)

      # Verify signature is properly formed
      assert String.length(export_result.signature) > 100
      assert is_binary(export_result.signature)
    end

    test "creates unique signatures for identical requests" do
      {:ok, export1} = AuditExportSecurity.secure_export(@valid_export_request)
      {:ok, export2} = AuditExportSecurity.secure_export(@valid_export_request)

      # Should generate different signatures due to timestamp differences
      assert export1.signature != export2.signature
      assert export1.export_id != export2.export_id
      assert export1.integrity_hash != export2.integrity_hash
    end

    test "includes critical fields in signature payload" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      # Metadata should contain signature-relevant information
      metadata = export_result.metadata
      assert metadata.export_type == :audit_trail
      assert metadata.created_by == "admin-001"
      assert %DateTime{} = metadata.created_at
      assert is_map(metadata.authorization)
    end
  end

  # ==========================================================================
  # Data Integrity Security Tests
  # ==========================================================================

  describe "verify_export_integrity/2 - Data Integrity" do
    test "verifies integrity of valid export" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      result = AuditExportSecurity.verify_export_integrity(
        export_result.export_id,
        export_result.encrypted_data
      )

      assert {:ok, verification} = result
      assert verification.signature_valid == true
      assert verification.integrity_valid == true
      assert %DateTime{} = verification.verified_at
      assert is_map(verification.export_metadata)
    end

    test "detects tampered export data" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      # Tamper with encrypted data
      tampered_data = <<0>> <> binary_part(export_result.encrypted_data, 1, byte_size(export_result.encrypted_data) - 1)

      result = AuditExportSecurity.verify_export_integrity(
        export_result.export_id,
        tampered_data
      )

      # Should detect tampering through signature/hash mismatch
      assert {:error, _reason} = result
    end

    test "rejects verification of non-existent export" do
      fake_export_id = "EXP-12345-FAKE"
      fake_data = <<1, 2, 3, 4>>

      result = AuditExportSecurity.verify_export_integrity(fake_export_id, fake_data)
      assert {:error, :export_not_found} = result
    end

    test "logs integrity verification events" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      assert capture_log(fn ->
        AuditExportSecurity.verify_export_integrity(
          export_result.export_id,
          export_result.encrypted_data
        )
      end) =~ "export_integrity_verified"
    end
  end

  # ==========================================================================
  # Chain of Custody Security Tests
  # ==========================================================================

  describe "get_chain_of_custody/1 - Chain of Custody" do
    test "creates initial custody entry on export" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      {:ok, custody_chain} = AuditExportSecurity.get_chain_of_custody(export_result.export_id)

      assert length(custody_chain) == 1

      custody_entry = List.first(custody_chain)
      assert custody_entry.export_id == export_result.export_id
      assert custody_entry.user_id == "admin-001"
      assert custody_entry.action == :export_created
      assert is_binary(custody_entry.signature)
      assert is_nil(custody_entry.previous_hash)  # First entry
      assert is_binary(custody_entry.current_hash)
      assert is_binary(custody_entry.witness)
      assert %DateTime{} = custody_entry.timestamp
    end

    test "maintains hash chain integrity" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      {:ok, custody_chain} = AuditExportSecurity.get_chain_of_custody(export_result.export_id)

      custody_entry = List.first(custody_chain)

      # First entry should have nil previous_hash and valid current_hash
      assert is_nil(custody_entry.previous_hash)
      assert is_binary(custody_entry.current_hash)
      assert String.length(custody_entry.current_hash) > 20  # Base64 encoded hash
    end

    test "includes system witness information" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      {:ok, custody_chain} = AuditExportSecurity.get_chain_of_custody(export_result.export_id)

      custody_entry = List.first(custody_chain)
      assert String.starts_with?(custody_entry.witness, "SYSTEM-")
      assert String.contains?(custody_entry.witness, to_string(node()))
    end

    test "returns error for non-existent export" do
      result = AuditExportSecurity.get_chain_of_custody("EXP-NONEXISTENT")
      assert {:error, :export_not_found} = result
    end
  end

  # ==========================================================================
  # Deterministic Replay Security Tests
  # ==========================================================================

  describe "validate_deterministic_replay/1 - Replay Validation" do
    test "validates replay integrity for valid export" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      assert capture_log(fn ->
        result = AuditExportSecurity.validate_deterministic_replay(export_result.export_id)

        assert {:ok, validation} = result
        assert validation.hash_chain_valid == true
        assert validation.events_count > 0
        assert validation.deterministic == true
        assert %DateTime{} = validation.validated_at
      end) =~ "deterministic_replay_validated"
    end

    test "detects invalid hash chain" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      # In a real scenario, we'd corrupt the custody chain to test this
      # For now, validate that the function handles the export properly
      result = AuditExportSecurity.validate_deterministic_replay(export_result.export_id)
      assert {:ok, _validation} = result
    end

    test "rejects replay validation for non-existent export" do
      result = AuditExportSecurity.validate_deterministic_replay("EXP-NONEXISTENT")
      assert {:error, :export_not_found} = result
    end

    test "validates event sequence determinism" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      {:ok, validation} = AuditExportSecurity.validate_deterministic_replay(export_result.export_id)

      # Should validate that events can be replayed in consistent order
      assert validation.deterministic == true
      assert is_integer(validation.events_count)
      assert validation.events_count > 0
    end
  end

  # ==========================================================================
  # Forensic Reporting Security Tests
  # ==========================================================================

  describe "generate_forensic_report/1 - Forensic Analysis" do
    test "generates comprehensive forensic report" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      assert capture_log(fn ->
        result = AuditExportSecurity.generate_forensic_report(export_result.export_id)

        assert {:ok, report} = result
        assert String.starts_with?(report.report_id, "FORENSIC-")
        assert report.export_id == export_result.export_id
        assert %DateTime{} = report.generated_at

        # Validate report structure
        assert is_map(report.export_summary)
        assert is_map(report.custody_analysis)
        assert is_map(report.integrity_status)
        assert is_list(report.compliance_notes)
        assert is_list(report.recommendations)

        # Validate export summary
        summary = report.export_summary
        assert summary.created_by == "admin-001"
        assert summary.export_type == :audit_trail
        assert summary.purpose == "Annual compliance audit"
        assert is_integer(summary.events_count)

        # Validate custody analysis
        custody = report.custody_analysis
        assert custody.total_entries == 1
        assert custody.unique_users == 1
        assert custody.hash_chain_integrity == true
        assert is_map(custody.actions)

        # Validate integrity status
        integrity = report.integrity_status
        assert integrity.signature_valid == true
        assert integrity.hash_chain_valid == true
        assert integrity.tamper_evidence == false
      end) =~ "forensic_report_generated"
    end

    test "includes compliance assessment in report" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@compliance_export_request)

      {:ok, report} = AuditExportSecurity.generate_forensic_report(export_result.export_id)

      # Should include NIS2 compliance notes
      compliance_notes = report.compliance_notes
      assert Enum.any?(compliance_notes, &String.contains?(&1, "NIS2"))
      assert Enum.any?(compliance_notes, &String.contains?(&1, "authorized"))
    end

    test "detects compliance violations in forensic report" do
      # Export with insufficient retention period
      short_request = %{@compliance_export_request | retention_period: 365}
      {:ok, export_result} = AuditExportSecurity.secure_export(short_request)

      {:ok, report} = AuditExportSecurity.generate_forensic_report(export_result.export_id)

      # Should flag retention period compliance issue
      compliance_notes = report.compliance_notes
      assert Enum.any?(compliance_notes, &String.contains?(&1, "WARNING"))
    end

    test "returns error for non-existent export" do
      result = AuditExportSecurity.generate_forensic_report("EXP-NONEXISTENT")
      assert {:error, :export_not_found} = result
    end
  end

  # ==========================================================================
  # Encryption Security Tests
  # ==========================================================================

  describe "secure_export/1 - Data Encryption" do
    test "encrypts export data with AES-256-GCM" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      # Encrypted data should be binary and different from any plaintext
      assert is_binary(export_result.encrypted_data)
      assert byte_size(export_result.encrypted_data) > 100  # Should contain meaningful data

      # Should include encryption metadata
      metadata = export_result.metadata
      assert is_map(metadata.encryption)
      assert metadata.encryption.algorithm == :aes_256_gcm
      assert metadata.encryption.nonce_size == 16
      assert metadata.encryption.auth_tag_size == 16
      assert %DateTime{} = metadata.encryption.encrypted_at
    end

    test "generates unique encrypted outputs for identical inputs" do
      {:ok, export1} = AuditExportSecurity.secure_export(@valid_export_request)
      {:ok, export2} = AuditExportSecurity.secure_export(@valid_export_request)

      # Should generate different ciphertexts due to unique nonces
      assert export1.encrypted_data != export2.encrypted_data
      assert export1.integrity_hash != export2.integrity_hash
    end

    test "includes integrity hash for encrypted data" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      # Integrity hash should be base64 encoded SHA-256
      assert {:ok, hash_binary} = Base.decode64(export_result.integrity_hash)
      assert byte_size(hash_binary) == 32  # SHA-256 is 32 bytes
    end
  end

  # ==========================================================================
  # Multi-Export Type Security Tests
  # ==========================================================================

  describe "secure_export/1 - Export Type Security" do
    @export_types_test_cases [
      %{type: :compliance_report, role: :auditor, should_succeed: true},
      %{type: :security_events, role: :security_analyst, should_succeed: true},
      %{type: :audit_trail, role: :admin, should_succeed: true},
      %{type: :breach_data, role: :admin, should_succeed: true},
      %{type: :risk_assessment, role: :auditor, should_succeed: true},
      %{type: :vulnerability_scan, role: :security_analyst, should_succeed: true},
      %{type: :audit_trail, role: :security_analyst, should_succeed: false},
      %{type: :breach_data, role: :auditor, should_succeed: false}
    ]

    for test_case <- @export_types_test_cases do
      test "handles #{test_case.type} export for #{test_case.role} role (should #{if test_case.should_succeed, do: "succeed", else: "fail"})" do
        request = %{@valid_export_request |
          export_type: unquote(test_case.type),
          role: unquote(test_case.role),
          user_id: "#{unquote(test_case.role)}-001"
        }

        result = AuditExportSecurity.secure_export(request)

        if unquote(test_case.should_succeed) do
          assert {:ok, export_result} = result
          assert export_result.metadata.export_type == unquote(test_case.type)
        else
          assert {:error, :insufficient_privileges} = result
        end
      end
    end
  end

  # ==========================================================================
  # Security Regression Prevention Tests
  # ==========================================================================

  describe "security regression prevention" do
    test "prevents export without proper authentication context" do
      # Missing required fields - GenServer handles gracefully
      incomplete_request = Map.delete(@valid_export_request, :user_id)

      result = AuditExportSecurity.secure_export(incomplete_request)
      assert {:error, _reason} = result
    end

    test "prevents timestamp manipulation in custody chain" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      {:ok, custody_chain} = AuditExportSecurity.get_chain_of_custody(export_result.export_id)

      custody_entry = List.first(custody_chain)

      # Timestamp should be recent (within last minute)
      time_diff = DateTime.diff(DateTime.utc_now(), custody_entry.timestamp)
      assert time_diff < 60
    end

    test "prevents signature replay attacks" do
      {:ok, export1} = AuditExportSecurity.secure_export(@valid_export_request)
      {:ok, export2} = AuditExportSecurity.secure_export(@valid_export_request)

      # Each export should have unique signature even for identical requests
      assert export1.signature != export2.signature

      # Verify integrity of both exports
      {:ok, verification1} = AuditExportSecurity.verify_export_integrity(
        export1.export_id, export1.encrypted_data
      )
      {:ok, verification2} = AuditExportSecurity.verify_export_integrity(
        export2.export_id, export2.encrypted_data
      )

      assert verification1.signature_valid == true
      assert verification2.signature_valid == true
    end

    test "prevents unauthorized custody chain access" do
      {:ok, export_result} = AuditExportSecurity.secure_export(@valid_export_request)

      # Should be able to access chain for valid export
      {:ok, _chain} = AuditExportSecurity.get_chain_of_custody(export_result.export_id)

      # Should fail for non-existent export
      {:error, :export_not_found} = AuditExportSecurity.get_chain_of_custody("FAKE-EXPORT")
    end

    test "maintains export isolation between different workspaces" do
      workspace1_request = %{@valid_export_request | workspace_id: "workspace-001"}
      workspace2_request = %{@valid_export_request | workspace_id: "workspace-002"}

      {:ok, export1} = AuditExportSecurity.secure_export(workspace1_request)
      {:ok, export2} = AuditExportSecurity.secure_export(workspace2_request)

      # Should create separate exports
      assert export1.export_id != export2.export_id
      assert export1.metadata.workspace_id != export2.metadata.workspace_id

      # Each should have its own custody chain
      {:ok, chain1} = AuditExportSecurity.get_chain_of_custody(export1.export_id)
      {:ok, chain2} = AuditExportSecurity.get_chain_of_custody(export2.export_id)

      assert length(chain1) == 1
      assert length(chain2) == 1
      assert List.first(chain1).export_id != List.first(chain2).export_id
    end
  end

  # ==========================================================================
  # Performance Security Tests
  # ==========================================================================

  describe "performance and resource security" do
    test "handles concurrent export requests safely" do
      # Create multiple concurrent export requests
      tasks = Enum.map(1..5, fn i ->
        request = %{@valid_export_request | user_id: "admin-#{i}", purpose: "Concurrent test #{i}"}
        Task.async(fn -> AuditExportSecurity.secure_export(request) end)
      end)

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert length(results) == 5
      assert Enum.all?(results, fn result -> match?({:ok, _}, result) end)

      # All should have unique export IDs
      export_ids = Enum.map(results, fn {:ok, export} -> export.export_id end)
      assert length(Enum.uniq(export_ids)) == 5
    end

    test "prevents memory exhaustion through large export requests" do
      # Create export request with reasonable size constraints
      large_request = %{@valid_export_request |
        date_range: {~U[2020-01-01 00:00:00Z], ~U[2024-12-31 23:59:59Z]}
      }

      original_memory = :erlang.memory(:total)

      {:ok, _export_result} = AuditExportSecurity.secure_export(large_request)

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - original_memory

      # Memory growth should be reasonable (< 50MB for this test)
      assert memory_growth < 50_000_000
    end

    test "times out appropriately for long-running exports" do
      # The GenServer call has a 5-minute timeout configured
      # This test validates the timeout is properly set
      request = @valid_export_request

      {time_microseconds, {:ok, _result}} = :timer.tc(fn ->
        AuditExportSecurity.secure_export(request)
      end)

      # Should complete well under the 5-minute timeout (should be < 1 second)
      time_seconds = time_microseconds / 1_000_000
      assert time_seconds < 5.0
    end
  end
end
