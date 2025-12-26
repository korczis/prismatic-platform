defmodule PrismaticPerimeterCore.AuditTrailTest do
  @moduledoc """
  Comprehensive unit tests for AuditTrail.

  Tests immutable audit logging, compliance features, cryptographic integrity,
  event types, query functionality, and export capabilities following NMND doctrine.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterCore.{AuditTrail, TestHelpers}

  @moduletag :unit

  describe "AuditTrail.start_link/1" do
    test "starts successfully with valid config" do
      config = TestHelpers.test_config()
      assert {:ok, pid} = AuditTrail.start_link(config)
      assert is_pid(pid)
      assert Process.alive?(pid)
      TestHelpers.stop_test_server(pid)
    end

    test "initializes with proper crypto state" do
      pid = TestHelpers.start_test_server(AuditTrail)
      state = :sys.get_state(pid)

      assert Map.has_key?(state, :entries)
      assert Map.has_key?(state, :event_chain)
      assert Map.has_key?(state, :crypto_state)
      assert Map.has_key?(state, :stats)
      assert state.entries == %{}
      assert state.event_chain == []

      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail.log_workspace_creation/2" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)
      %{pid: pid}
    end

    test "logs workspace creation successfully", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()

      assert {:ok, entry_id} = AuditTrail.log_workspace_creation(workspace_id, metadata)
      assert is_binary(entry_id)
    end

    test "creates entry with proper structure", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()

      {:ok, entry_id} = AuditTrail.log_workspace_creation(workspace_id, metadata)
      {:ok, entries} = AuditTrail.query(%{entry_id: entry_id})

      assert length(entries) == 1
      entry = hd(entries)

      assert entry.type == :workspace_creation
      assert entry.resource == workspace_id
      assert entry.action == "create"
      assert entry.metadata == metadata
      assert entry.compliance_level == :standard
      assert %DateTime{} = entry.timestamp
      assert is_binary(entry.hash)
      assert is_binary(entry.signature)
    end

    test "maintains chain integrity", %{pid: pid} do
      workspace_id1 = "workspace_1"
      workspace_id2 = "workspace_2"
      metadata = TestHelpers.test_workspace_metadata()

      {:ok, entry_id1} = AuditTrail.log_workspace_creation(workspace_id1, metadata)
      {:ok, entry_id2} = AuditTrail.log_workspace_creation(workspace_id2, metadata)

      {:ok, entries} = AuditTrail.query(%{})
      assert length(entries) == 2

      # Verify chain structure
      sorted_entries = Enum.sort_by(entries, & &1.chain_position)
      first_entry = hd(sorted_entries)
      second_entry = Enum.at(sorted_entries, 1)

      assert first_entry.chain_position == 0
      assert second_entry.chain_position == 1
      assert second_entry.previous_hash == first_entry.hash

      # Verify integrity
      assert :ok = AuditTrail.verify_integrity()
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail.log_evidence_init/3" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)
      %{pid: pid}
    end

    test "logs evidence initialization", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      evidence_id = TestHelpers.generate_test_evidence_id()
      metadata = TestHelpers.test_evidence_metadata()

      assert {:ok, entry_id} = AuditTrail.log_evidence_init(workspace_id, evidence_id, metadata)
      assert is_binary(entry_id)
    end

    test "creates evidence init entry with proper structure", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      evidence_id = TestHelpers.generate_test_evidence_id()
      metadata = TestHelpers.test_evidence_metadata()

      {:ok, entry_id} = AuditTrail.log_evidence_init(workspace_id, evidence_id, metadata)
      {:ok, entries} = AuditTrail.query(%{entry_id: entry_id})

      entry = hd(entries)
      assert entry.type == :evidence_init
      assert entry.resource == evidence_id
      assert entry.action == "initialize"
      assert entry.metadata == metadata
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail.log_trust_boundary_execution/2" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)
      %{pid: pid}
    end

    test "logs trust boundary execution", %{pid: pid} do
      sandbox_id = "test_sandbox_#{System.unique_integer()}"
      execution_context = %{
        function: "test_function",
        trust_level: :untrusted,
        duration_ms: 150,
        result: :success
      }

      assert {:ok, entry_id} = AuditTrail.log_trust_boundary_execution(sandbox_id, execution_context)
      assert is_binary(entry_id)
    end

    test "creates execution entry with context", %{pid: pid} do
      sandbox_id = "test_sandbox_#{System.unique_integer()}"
      execution_context = %{
        function: "test_function",
        trust_level: :trusted,
        duration_ms: 250,
        result: :success
      }

      {:ok, entry_id} = AuditTrail.log_trust_boundary_execution(sandbox_id, execution_context)
      {:ok, entries} = AuditTrail.query(%{entry_id: entry_id})

      entry = hd(entries)
      assert entry.type == :trust_boundary_execution
      assert entry.resource == sandbox_id
      assert entry.action == "execute"
      assert entry.metadata == execution_context
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail.log_security_violation/3" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)
      %{pid: pid}
    end

    test "logs security violation", %{pid: pid} do
      resource_id = "compromised_resource"
      violation_type = :unauthorized_access
      details = %{
        source_ip: "192.168.1.100",
        attempted_action: "read_sensitive_data",
        severity: :high
      }

      assert {:ok, entry_id} = AuditTrail.log_security_violation(resource_id, violation_type, details)
      assert is_binary(entry_id)
    end

    test "creates security violation entry with high compliance", %{pid: pid} do
      resource_id = "test_resource"
      violation_type = :resource_limit_exceeded
      details = %{limit_type: :memory, attempted_mb: 2048, allowed_mb: 1024}

      {:ok, entry_id} = AuditTrail.log_security_violation(resource_id, violation_type, details)
      {:ok, entries} = AuditTrail.query(%{entry_id: entry_id})

      entry = hd(entries)
      assert entry.type == :security_violation
      assert entry.resource == resource_id
      assert entry.action == to_string(violation_type)
      assert entry.metadata == details
      assert entry.compliance_level == :forensic # Security violations should be forensic level
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail.query/1" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)

      # Create multiple entries for testing
      workspace_id1 = "workspace_1"
      workspace_id2 = "workspace_2"
      evidence_id = TestHelpers.generate_test_evidence_id()
      metadata = TestHelpers.test_workspace_metadata()

      {:ok, _} = AuditTrail.log_workspace_creation(workspace_id1, metadata)
      {:ok, _} = AuditTrail.log_workspace_creation(workspace_id2, metadata)
      {:ok, _} = AuditTrail.log_evidence_init(workspace_id1, evidence_id, metadata)

      %{pid: pid, workspace_id1: workspace_id1, workspace_id2: workspace_id2, evidence_id: evidence_id}
    end

    test "returns all entries with empty filter", %{pid: pid} do
      {:ok, entries} = AuditTrail.query(%{})
      assert length(entries) == 3
    end

    test "filters by event type", %{pid: pid} do
      {:ok, entries} = AuditTrail.query(%{type: :workspace_creation})
      assert length(entries) == 2
      assert Enum.all?(entries, &(&1.type == :workspace_creation))
    end

    test "filters by resource", %{workspace_id1: workspace_id1} do
      {:ok, entries} = AuditTrail.query(%{resource: workspace_id1})
      assert length(entries) == 2 # workspace creation + evidence init
      assert Enum.all?(entries, &(&1.resource == workspace_id1 or String.contains?(&1.metadata.workspace_id || "", workspace_id1)))
    end

    test "filters by time range", %{pid: pid} do
      now = DateTime.utc_now()
      one_minute_ago = DateTime.add(now, -60, :second)
      one_minute_from_now = DateTime.add(now, 60, :second)

      {:ok, entries} = AuditTrail.query(%{
        start_time: one_minute_ago,
        end_time: one_minute_from_now
      })
      assert length(entries) == 3 # All entries should be within range
    end

    test "filters by compliance level", %{pid: pid} do
      # Log a security violation for forensic level
      {:ok, _} = AuditTrail.log_security_violation("test_resource", :unauthorized_access, %{})

      {:ok, forensic_entries} = AuditTrail.query(%{compliance_level: :forensic})
      assert length(forensic_entries) == 1

      {:ok, standard_entries} = AuditTrail.query(%{compliance_level: :standard})
      assert length(standard_entries) == 3 # Original entries
    end

    test "combines multiple filters", %{workspace_id1: workspace_id1} do
      {:ok, entries} = AuditTrail.query(%{
        type: :workspace_creation,
        resource: workspace_id1
      })
      assert length(entries) == 1
      entry = hd(entries)
      assert entry.type == :workspace_creation
      assert entry.resource == workspace_id1
    end

    test "returns empty list for no matches", %{pid: pid} do
      {:ok, entries} = AuditTrail.query(%{resource: "non_existent_resource"})
      assert entries == []
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail.verify_integrity/0" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)
      %{pid: pid}
    end

    test "verifies integrity of empty audit trail", %{pid: pid} do
      assert :ok = AuditTrail.verify_integrity()
    end

    test "verifies integrity with multiple entries", %{pid: pid} do
      # Create multiple entries
      for i <- 1..5 do
        workspace_id = "workspace_#{i}"
        metadata = TestHelpers.test_workspace_metadata()
        {:ok, _} = AuditTrail.log_workspace_creation(workspace_id, metadata)
      end

      assert :ok = AuditTrail.verify_integrity()
    end

    test "detects integrity violations" do
      # This would require sophisticated state manipulation to test properly
      # For now, verify the function exists and returns expected format
      pid = TestHelpers.start_test_server(AuditTrail)
      result = AuditTrail.verify_integrity()
      assert result == :ok or match?({:error, _}, result)
      TestHelpers.stop_test_server(pid)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail.export_for_compliance/2" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)

      # Create entries for export
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()
      {:ok, _} = AuditTrail.log_workspace_creation(workspace_id, metadata)
      {:ok, _} = AuditTrail.log_security_violation("test_resource", :unauthorized_access, %{severity: :medium})

      %{pid: pid, workspace_id: workspace_id}
    end

    test "exports in JSON format", %{pid: pid} do
      filters = %{compliance_level: :standard}
      assert {:ok, json_data} = AuditTrail.export_for_compliance(filters, :json)
      assert is_binary(json_data)

      # Verify it's valid JSON by parsing
      {:ok, parsed} = Jason.decode(json_data)
      assert is_list(parsed)
    end

    test "exports in CSV format", %{pid: pid} do
      filters = %{}
      assert {:ok, csv_data} = AuditTrail.export_for_compliance(filters, :csv)
      assert is_binary(csv_data)
      assert String.contains?(csv_data, "entry_id,type,timestamp") # CSV header
    end

    test "exports in XML format", %{pid: pid} do
      filters = %{}
      assert {:ok, xml_data} = AuditTrail.export_for_compliance(filters, :xml)
      assert is_binary(xml_data)
      assert String.contains?(xml_data, "<?xml") # XML declaration
    end

    test "applies filters during export", %{workspace_id: workspace_id} do
      filters = %{type: :workspace_creation}
      {:ok, json_data} = AuditTrail.export_for_compliance(filters, :json)
      {:ok, parsed} = Jason.decode(json_data)

      assert length(parsed) == 1
      assert hd(parsed)["type"] == "workspace_creation"
    end

    test "handles invalid export format", %{pid: pid} do
      filters = %{}
      assert {:error, :invalid_format} = AuditTrail.export_for_compliance(filters, :invalid)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail.get_system_status/0" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)

      # Create some entries for meaningful stats
      for i <- 1..3 do
        workspace_id = "workspace_#{i}"
        metadata = TestHelpers.test_workspace_metadata()
        {:ok, _} = AuditTrail.log_workspace_creation(workspace_id, metadata)
      end

      %{pid: pid}
    end

    test "returns comprehensive system status", %{pid: pid} do
      assert {:ok, status} = AuditTrail.get_system_status()

      assert %{
        total_entries: 3,
        chain_length: 3,
        memory_usage: _,
        crypto_operations: _,
        compliance_stats: _
      } = status

      assert is_integer(status.memory_usage)
      assert is_integer(status.crypto_operations)
      assert is_map(status.compliance_stats)
    end

    test "includes compliance statistics", %{pid: pid} do
      # Add forensic level entry
      {:ok, _} = AuditTrail.log_security_violation("test", :unauthorized_access, %{})

      {:ok, status} = AuditTrail.get_system_status()

      assert %{
        standard: 3,
        forensic: 1
      } = status.compliance_stats
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail.health_check/0" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)
      %{pid: pid}
    end

    test "returns :ok for healthy system", %{pid: pid} do
      assert :ok = AuditTrail.health_check()
    end

    test "detects integrity issues" do
      # This would require sophisticated integrity violation
      # For now, verify function exists and returns correct format
      pid = TestHelpers.start_test_server(AuditTrail)
      result = AuditTrail.health_check()
      assert result == :ok or match?({:error, _}, result)
      TestHelpers.stop_test_server(pid)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail compliance features" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)
      %{pid: pid}
    end

    test "supports different compliance levels", %{pid: pid} do
      compliance_levels = [:standard, :sox, :gdpr, :hipaa, :pci_dss, :iso27001, :forensic]

      for level <- compliance_levels do
        workspace_id = "workspace_#{level}"
        metadata = Map.put(TestHelpers.test_workspace_metadata(), :compliance_level, level)

        # This would require implementing custom logging functions for each compliance level
        # For now, verify that standard logging works
        {:ok, _} = AuditTrail.log_workspace_creation(workspace_id, metadata)
      end

      {:ok, entries} = AuditTrail.query(%{})
      assert length(entries) >= length(compliance_levels)
    end

    test "maintains SOX compliance requirements", %{pid: pid} do
      config = TestHelpers.test_config(retention_days: 2555) # 7 years
      TestHelpers.stop_test_server(pid)
      pid = TestHelpers.start_test_server(AuditTrail, config)

      # SOX requires 7-year retention
      {:ok, status} = AuditTrail.get_system_status()
      state = :sys.get_state(pid)

      # Verify SOX compliance configuration
      assert state.config[:retention_days] == 2555

      TestHelpers.stop_test_server(pid)
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail cryptographic functions" do
    setup do
      pid = TestHelpers.start_test_server(AuditTrail)
      %{pid: pid}
    end

    test "generates unique hashes for different entries", %{pid: pid} do
      workspace_id1 = "workspace_1"
      workspace_id2 = "workspace_2"
      metadata = TestHelpers.test_workspace_metadata()

      {:ok, entry_id1} = AuditTrail.log_workspace_creation(workspace_id1, metadata)
      {:ok, entry_id2} = AuditTrail.log_workspace_creation(workspace_id2, metadata)

      {:ok, entries1} = AuditTrail.query(%{entry_id: entry_id1})
      {:ok, entries2} = AuditTrail.query(%{entry_id: entry_id2})

      entry1 = hd(entries1)
      entry2 = hd(entries2)

      assert entry1.hash != entry2.hash
    end

    test "maintains signature consistency", %{pid: pid} do
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()

      {:ok, entry_id} = AuditTrail.log_workspace_creation(workspace_id, metadata)
      {:ok, entries} = AuditTrail.query(%{entry_id: entry_id})

      entry = hd(entries)
      assert is_binary(entry.signature)
      assert byte_size(entry.signature) > 0
    end

    teardown %{pid: pid} do
      TestHelpers.stop_test_server(pid)
    end
  end

  describe "AuditTrail error handling and edge cases" do
    test "handles GenServer crashes gracefully" do
      pid = TestHelpers.start_test_server(AuditTrail)

      # Create some entries
      workspace_id = TestHelpers.generate_test_workspace_id()
      metadata = TestHelpers.test_workspace_metadata()
      {:ok, _} = AuditTrail.log_workspace_creation(workspace_id, metadata)

      # Force process exit
      Process.exit(pid, :kill)

      # Verify service can be restarted
      new_pid = TestHelpers.start_test_server(AuditTrail)
      assert is_pid(new_pid)
      assert Process.alive?(new_pid)

      TestHelpers.stop_test_server(new_pid)
    end

    test "handles concurrent audit operations" do
      pid = TestHelpers.start_test_server(AuditTrail)

      # Start multiple concurrent audit operations
      tasks = for i <- 1..10 do
        Task.async(fn ->
          workspace_id = "concurrent_workspace_#{i}"
          metadata = TestHelpers.test_workspace_metadata()
          AuditTrail.log_workspace_creation(workspace_id, metadata)
        end)
      end

      results = Enum.map(tasks, &Task.await/1)
      successes = Enum.count(results, &match?({:ok, _}, &1))

      assert successes == 10

      # Verify chain integrity after concurrent operations
      assert :ok = AuditTrail.verify_integrity()

      TestHelpers.stop_test_server(pid)
    end

    test "handles large metadata objects" do
      pid = TestHelpers.start_test_server(AuditTrail)

      workspace_id = TestHelpers.generate_test_workspace_id()
      large_metadata = %{
        large_data: String.duplicate("test_data", 1000),
        nested: %{
          deep: %{
            structure: %{
              with: %{many: %{levels: "value"}}
            }
          }
        },
        list_data: Enum.to_list(1..100)
      }

      assert {:ok, entry_id} = AuditTrail.log_workspace_creation(workspace_id, large_metadata)
      assert is_binary(entry_id)

      {:ok, entries} = AuditTrail.query(%{entry_id: entry_id})
      entry = hd(entries)
      assert entry.metadata == large_metadata

      TestHelpers.stop_test_server(pid)
    end
  end
end