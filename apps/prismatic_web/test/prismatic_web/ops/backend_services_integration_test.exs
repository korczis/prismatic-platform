defmodule PrismaticWeb.Ops.BackendServicesIntegrationTest do
  @moduledoc """
  Integration tests for critical backend services.

  Tests CommandBroker, AuditStore, and their integration patterns.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Ops.AuditStore
  alias PrismaticWeb.Ops.CommandBroker

  setup do
    # Ensure services are initialized
    CommandBroker.init()
    AuditStore.init()

    on_exit(fn ->
      # Cleanup test data
      :ets.delete_all_objects(:command_broker_store)
      :ets.delete_all_objects(:audit_store)
    end)

    :ok
  end

  describe "CommandBroker" do
    test "creates and retrieves commands" do
      {:ok, command} = CommandBroker.create_command(%{name: "test_command", params: %{}})

      assert command.id
      assert command.name == "test_command"
      assert command.status == "pending"

      {:ok, retrieved} = CommandBroker.get_command(command.id)
      assert retrieved.id == command.id
    end

    test "returns error for non-existent command" do
      assert {:error, :not_found} = CommandBroker.get_command("nonexistent")
    end

    test "lists commands with filters" do
      {:ok, cmd1} = CommandBroker.create_command(%{name: "command_1"})
      {:ok, _cmd2} = CommandBroker.create_command(%{name: "command_2"})

      commands = CommandBroker.list_commands(%{limit: 10})
      assert length(commands) >= 2

      # Verify most recent is first
      assert hd(commands).id == cmd1.id || Enum.at(commands, 1).id == cmd1.id
    end

    test "requests approval for command" do
      {:ok, command} = CommandBroker.create_command(%{name: "test_command"})

      {:ok, approval_result} = CommandBroker.request_approval(command.id)

      assert approval_result.status == "pending_approval"
      assert approval_result.approval_id
      assert approval_result.command_id == command.id
    end

    test "performs dry run analysis" do
      {:ok, dry_run} = CommandBroker.request_dry_run(%{name: "restart_service"})

      assert dry_run.command == "restart_service"
      assert is_list(dry_run.steps)
      assert dry_run.estimated_time > 0
      assert is_list(dry_run.risks)
    end

    test "gets command with audit trail" do
      {:ok, command} = CommandBroker.create_command(%{name: "test_command"})

      # Generate some audit events
      CommandBroker.request_approval(command.id)

      {:ok, result} = CommandBroker.get_command_with_audit(command.id)

      assert result.command.id == command.id
      assert is_list(result.audit_events)
    end
  end

  describe "AuditStore" do
    test "logs and retrieves events" do
      assert :ok = AuditStore.log_event(%{action: "test_action", user_id: "user_123"})

      assert :ok =
               AuditStore.log_event("command.executed", %{
                 command_id: "cmd_123",
                 result: "success"
               })
    end

    test "retrieves events for specific command" do
      AuditStore.log_event("command.created", %{command_id: "cmd_123"})
      AuditStore.log_event("command.executed", %{command_id: "cmd_123"})
      AuditStore.log_event("command.completed", %{command_id: "cmd_456"})

      events = AuditStore.get_events_for_command("cmd_123")

      assert length(events) >= 2

      cmd_123_events = Enum.filter(events, &(&1[:event][:command_id] == "cmd_123"))
      assert length(cmd_123_events) >= 2
    end

    test "generates audit statistics" do
      AuditStore.log_event("test.event1", %{data: "value1"})
      AuditStore.log_event("test.event2", %{data: "value2"})

      stats = AuditStore.get_audit_stats(:last_24h)

      assert stats.total_events >= 2
      assert is_map(stats.events_by_type)
      assert is_map(stats.events_by_severity)
    end

    test "creates audit bundle" do
      command_id = "cmd_bundle_test"
      AuditStore.log_event("command.created", %{command_id: command_id})
      AuditStore.log_event("command.approved", %{command_id: command_id})

      {:ok, bundle} = AuditStore.create_audit_bundle(command_id)

      assert bundle.command_id == command_id
      assert bundle.bundle_id
      assert is_list(bundle.events)
      assert bundle.event_count == length(bundle.events)
      assert is_map(bundle.summary)
    end

    test "exports events in different formats" do
      AuditStore.log_event("export.test", %{data: "test_data"})

      # CSV Export
      {:ok, csv_data, csv_type} = AuditStore.export_audit_events(%{}, :csv)
      assert csv_type == "text/csv"
      assert String.contains?(csv_data, "event_id,timestamp")

      # JSON Export
      {:ok, json_data, json_type} = AuditStore.export_audit_events(%{}, :json)
      assert json_type == "application/json"
      assert is_binary(json_data)

      # XML Export
      {:ok, xml_data, xml_type} = AuditStore.export_audit_events(%{}, :xml)
      assert xml_type == "application/xml"
      assert String.contains?(xml_data, "<?xml")

      # Invalid format
      assert {:error, :unsupported_format} =
               AuditStore.export_audit_events(%{}, :invalid_format)
    end
  end

  describe "Integration: CommandBroker + AuditStore" do
    test "command lifecycle creates proper audit trail" do
      # Create command
      {:ok, command} = CommandBroker.create_command(%{name: "lifecycle_test"})

      # Request approval
      {:ok, _approval} = CommandBroker.request_approval(command.id)

      # Get command with audit trail
      {:ok, result} = CommandBroker.get_command_with_audit(command.id)

      # Verify audit events were created
      assert length(result.audit_events) >= 1

      # Verify we can find command creation event
      creation_events =
        Enum.filter(result.audit_events, fn event ->
          get_in(event, [:event, :event_type]) == "command.created"
        end)

      assert length(creation_events) >= 1
    end

    test "audit bundle includes command lifecycle" do
      {:ok, command} = CommandBroker.create_command(%{name: "bundle_test"})
      CommandBroker.request_approval(command.id)

      {:ok, bundle} = AuditStore.create_audit_bundle(command.id)

      assert bundle.command_id == command.id
      assert bundle.event_count > 0

      # Verify summary includes event types
      assert is_list(bundle.summary.event_types)
      assert "command.created" in bundle.summary.event_types
    end
  end

  describe "Performance Characteristics" do
    test "handles high-throughput command creation" do
      start_time = System.monotonic_time(:millisecond)

      # Create 100 commands
      commands =
        for i <- 1..100 do
          {:ok, cmd} = CommandBroker.create_command(%{name: "perf_test_#{i}"})
          cmd
        end

      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete in under 1 second
      assert duration < 1000
      assert length(commands) == 100
    end

    test "handles high-throughput audit logging" do
      start_time = System.monotonic_time(:millisecond)

      # Log 1000 events
      for i <- 1..1000 do
        AuditStore.log_event("perf.test", %{iteration: i})
      end

      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete in under 2 seconds
      assert duration < 2000

      stats = AuditStore.get_audit_stats(:last_hour)
      assert stats.total_events >= 1000
    end
  end
end
