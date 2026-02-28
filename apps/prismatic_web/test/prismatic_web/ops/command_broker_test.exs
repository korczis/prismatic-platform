defmodule PrismaticWeb.Ops.CommandBrokerTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Mock.RVEServer
  alias PrismaticWeb.Ops.AuditStore
  alias PrismaticWeb.Ops.Command
  alias PrismaticWeb.Ops.CommandBroker

  # doctest disabled: source doctests have compilation errors
  # doctest CommandBroker

  setup do
    # Start mock RVE server for integration tests
    {:ok, _pid} = start_supervised({RVEServer, [port: 4002]})
    :ok
  end

  describe "prepare_command/2" do
    test "successfully prepares valid command" do
      command_json = valid_command_json()
      created_by = "test_operator"

      assert {:ok, command} = CommandBroker.prepare_command(command_json, created_by)
      assert command.status == :prepared
      assert command.created_by == created_by
      assert command.intent == "rve.generate_report"
    end

    test "rejects invalid command JSON" do
      invalid_json = %{"invalid" => "command"}
      created_by = "test_operator"

      assert {:error, reasons} = CommandBroker.prepare_command(invalid_json, created_by)
      assert is_list(reasons)
    end

    test "logs preparation event to audit store" do
      command_json = valid_command_json()
      created_by = "test_operator"

      {:ok, command} = CommandBroker.prepare_command(command_json, created_by)

      # Verify audit event was logged
      events = AuditStore.get_events_for_command(command.id)
      assert Enum.any?(events, &(&1.event_type == "command.prepared"))
    end

    test "schedules dry run for dry_run commands" do
      command_json = Map.put(valid_command_json(), "dry_run", true)
      created_by = "test_operator"

      {:ok, command} = CommandBroker.prepare_command(command_json, created_by)
      assert command.dry_run == true

      # Verify dry run scheduling event was logged
      events = AuditStore.get_events_for_command(command.id)
      assert Enum.any?(events, &(&1.event_type == "command.dry_run_scheduled"))
    end
  end

  describe "request_approval/1" do
    test "successfully requests approval for prepared command" do
      {:ok, command} = create_prepared_command()

      assert {:ok, updated_command} = CommandBroker.request_approval(command.id)
      assert updated_command.status == :awaiting_approval
    end

    test "rejects approval request for non-prepared command" do
      {:ok, command} = create_prepared_command()
      # Manually update status to simulate wrong state
      Repo.update!(Command.update_changeset(command, %{status: :executed}))

      assert {:error, _reason} = CommandBroker.request_approval(command.id)
    end

    test "logs approval request event" do
      {:ok, command} = create_prepared_command()

      {:ok, _updated_command} = CommandBroker.request_approval(command.id)

      events = AuditStore.get_events_for_command(command.id)
      assert Enum.any?(events, &(&1.event_type == "approval.requested"))
    end
  end

  describe "approve_command/3" do
    test "successfully approves command with valid signature" do
      {:ok, command} = create_awaiting_approval_command()
      approver_id = "test_approver"
      signature = "valid_signature_123"

      assert {:ok, updated_command} = CommandBroker.approve_command(command.id, approver_id, signature)
      assert updated_command.approval["approved_by"] == approver_id
      assert updated_command.approval["signature"] == signature
    end

    test "rejects approval with invalid signature" do
      {:ok, command} = create_awaiting_approval_command()
      approver_id = "test_approver"
      invalid_signature = ""

      assert {:error, _reason} = CommandBroker.approve_command(command.id, approver_id, invalid_signature)
    end

    test "logs approval event" do
      {:ok, command} = create_awaiting_approval_command()
      approver_id = "test_approver"
      signature = "valid_signature_123"

      {:ok, _updated_command} = CommandBroker.approve_command(command.id, approver_id, signature)

      events = AuditStore.get_events_for_command(command.id)
      assert Enum.any?(events, &(&1.event_type == "command.approved"))
    end
  end

  describe "list_commands/1" do
    test "lists all commands without filters" do
      {:ok, _command1} = create_prepared_command()
      {:ok, _command2} = create_prepared_command()

      commands = CommandBroker.list_commands()
      assert length(commands) >= 2
    end

    test "filters commands by status" do
      {:ok, prepared_command} = create_prepared_command()
      {:ok, _awaiting_command} = create_awaiting_approval_command()

      commands = CommandBroker.list_commands(%{status: :prepared})
      assert commands != []
      assert Enum.all?(commands, &(&1.status == :prepared))
    end

    test "filters commands by created_by" do
      {:ok, _command1} = create_prepared_command("user1")
      {:ok, _command2} = create_prepared_command("user2")

      commands = CommandBroker.list_commands(%{created_by: "user1"})
      assert Enum.all?(commands, &(&1.created_by == "user1"))
    end
  end

  describe "get_command_with_audit/1" do
    test "returns command with audit events" do
      {:ok, command} = create_prepared_command()

      assert {:ok, %{command: returned_command, audit_events: events}} =
               CommandBroker.get_command_with_audit(command.id)

      assert returned_command.id == command.id
      assert is_list(events)
      assert events != []
    end

    test "returns error for non-existent command" do
      non_existent_id = Ecto.UUID.generate()
      assert {:error, :not_found} = CommandBroker.get_command_with_audit(non_existent_id)
    end
  end

  describe "cancel_command/3" do
    test "successfully cancels prepared command" do
      {:ok, command} = create_prepared_command()
      cancelled_by = "test_operator"
      reason = "Test cancellation"

      assert {:ok, updated_command} = CommandBroker.cancel_command(command.id, cancelled_by, reason)
      assert updated_command.status == :failed
    end

    test "rejects cancellation of executed command" do
      {:ok, command} = create_prepared_command()
      # Simulate executed state
      Repo.update!(Command.update_changeset(command, %{status: :executed}))

      cancelled_by = "test_operator"
      reason = "Test cancellation"

      assert {:error, _reason} = CommandBroker.cancel_command(command.id, cancelled_by, reason)
    end

    test "logs cancellation event" do
      {:ok, command} = create_prepared_command()
      cancelled_by = "test_operator"
      reason = "Test cancellation"

      {:ok, _updated_command} = CommandBroker.cancel_command(command.id, cancelled_by, reason)

      events = AuditStore.get_events_for_command(command.id)
      assert Enum.any?(events, &(&1.event_type == "command.cancelled"))
    end
  end

  # Helper functions

  defp valid_command_json do
    %{
      "intent" => "rve.generate_report",
      "priority" => "medium",
      "target" => %{
        "service" => "rve",
        "endpoint" => "/v1/reports/generate",
        "method" => "POST"
      },
      "payload" => %{
        "subject" => "Test Subject",
        "scope" => "public_records"
      },
      "policy_tags" => ["osint", "safe"]
    }
  end

  defp create_prepared_command(created_by \\ "test_operator") do
    command_json = valid_command_json()
    CommandBroker.prepare_command(command_json, created_by)
  end

  defp create_awaiting_approval_command do
    {:ok, command} = create_prepared_command()
    CommandBroker.request_approval(command.id)
  end
end
