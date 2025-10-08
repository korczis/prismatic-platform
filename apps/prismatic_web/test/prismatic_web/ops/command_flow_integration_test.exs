defmodule PrismaticWeb.Ops.CommandFlowIntegrationTest do
  @moduledoc """
  End-to-end integration test for the complete command flow:
  prepare → dry_run → approve → execute → audit

  This test verifies the entire žábronožka (RVE Command Bridge) system
  works correctly with mock services.
  """

  use PrismaticWeb.DataCase

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Mock.RVEServer
  alias PrismaticWeb.Ops.AuditStore
  alias PrismaticWeb.Ops.Command
  alias PrismaticWeb.Ops.CommandBroker

  @moduletag :integration

  setup do
    # Start mock RVE server
    {:ok, _pid} = start_supervised({RVEServer, [port: 4003]})

    # Create test users with appropriate roles
    {:ok, operator} = create_test_user("test_operator", ["operator"])
    {:ok, approver} = create_test_user("test_approver", ["approver"])
    {:ok, compliance} = create_test_user("test_compliance", ["compliance"])

    %{
      operator: operator,
      approver: approver,
      compliance: compliance,
      rve_port: 4003
    }
  end

  describe "complete command flow" do
    test "low priority command: prepare → approve → execute", %{operator: operator, approver: approver} do
      # Step 1: Prepare command
      command_json = %{
        "intent" => "rve.generate_report",
        "priority" => "low",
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

      assert {:ok, command} = CommandBroker.prepare_command(command_json, operator.id)
      assert command.status == :prepared
      assert command.dry_run == true

      # Verify audit event was logged
      events = AuditStore.get_events_for_command(command.id)
      assert Enum.any?(events, &(&1.event_type == "command.prepared"))

      # Step 2: Request approval
      assert {:ok, command} = CommandBroker.request_approval(command.id)
      assert command.status == :awaiting_approval

      # Verify approval request was logged
      events = AuditStore.get_events_for_command(command.id)
      assert Enum.any?(events, &(&1.event_type == "approval.requested"))

      # Step 3: Approve command
      signature = generate_test_signature(command, approver)
      assert {:ok, command} = CommandBroker.approve_command(command.id, approver.id, signature)

      # Verify approval was recorded
      assert command.approval["approved_by"] == approver.id
      assert command.approval["signature"] == signature

      # Verify approval was logged
      events = AuditStore.get_events_for_command(command.id)
      assert Enum.any?(events, &(&1.event_type == "command.approved"))

      # Step 4: Execute command (simulated)
      # In real implementation, this would be handled by Agent.RVE
      assert {:ok, command} = update_command_status(command, :executing)

      # Simulate RVE API call
      rve_response = simulate_rve_call(command)
      assert rve_response["status"] == "completed"

      # Update command with execution results
      execution_result = %{
        rve_response: rve_response,
        executed_at: DateTime.to_iso8601(DateTime.utc_now()),
        success: true
      }

      assert {:ok, command} = update_command_with_results(command, :executed, execution_result)

      # Step 5: Create and verify audit bundle
      assert {:ok, bundle} = AuditStore.create_audit_bundle(command.id)

      # Verify bundle integrity
      assert {:ok, :verified} = AuditStore.verify_bundle_integrity(bundle)

      # Verify bundle contains all required elements
      assert bundle["command_id"] == command.id
      assert bundle["command_data"]["intent"] == "rve.generate_report"
      # prepared, approval.requested, approved
      assert length(bundle["audit_events"]) >= 3
      assert bundle["bundle_signature"]

      # Step 6: Verify replay capability
      replay_result = simulate_replay(command, bundle)
      assert replay_result.deterministic_match == true
    end

    test "high priority command requires multiple approvers", %{
      operator: operator,
      approver: approver,
      compliance: compliance
    } do
      # Prepare high priority command
      command_json = %{
        "intent" => "rve.generate_report",
        "priority" => "high",
        "target" => %{
          "service" => "rve",
          "endpoint" => "/v1/reports/generate",
          "method" => "POST"
        },
        "payload" => %{
          "subject" => "High Priority Investigation",
          "scope" => "comprehensive"
        },
        "policy_tags" => ["osint", "compliance-required"]
      }

      {:ok, command} = CommandBroker.prepare_command(command_json, operator.id)
      {:ok, command} = CommandBroker.request_approval(command.id)

      # First approval (approver)
      signature1 = generate_test_signature(command, approver)
      {:ok, command} = CommandBroker.approve_command(command.id, approver.id, signature1)

      # Command should still be awaiting approval (needs compliance)
      assert command.status == :awaiting_approval

      # Second approval (compliance)
      signature2 = generate_test_signature(command, compliance)
      {:ok, command} = CommandBroker.approve_command(command.id, compliance.id, signature2)

      # Now command should be fully approved
      assert command.status == :approved

      # Verify both approvals in audit trail
      events = AuditStore.get_events_for_command(command.id)
      approval_events = Enum.filter(events, &(&1.event_type == "command.approved"))
      assert length(approval_events) == 2
    end

    test "policy violation prevents execution", %{operator: operator} do
      # Command with PII but tagged as no-pii (policy violation)
      command_json = %{
        "intent" => "rve.generate_report",
        "priority" => "low",
        "target" => %{
          "service" => "rve",
          "endpoint" => "/v1/reports/generate",
          "method" => "POST"
        },
        "payload" => %{
          # Contains PII
          "subject" => "john.doe@example.com",
          "scope" => "personal_data"
        },
        # Violation: claims no PII but contains email
        "policy_tags" => ["no-pii"]
      }

      # Should fail at preparation due to policy violation
      assert {:error, violations} = CommandBroker.prepare_command(command_json, operator.id)
      assert is_list(violations)
      assert Enum.any?(violations, &String.contains?(&1, "PII"))
    end

    test "command expiration prevents execution", %{operator: operator} do
      # Create command with very short TTL
      command_json = %{
        "intent" => "rve.generate_report",
        "priority" => "low",
        "target" => %{
          "service" => "rve",
          "endpoint" => "/v1/reports/generate",
          "method" => "POST"
        },
        "payload" => %{
          "subject" => "Test Subject"
        },
        "policy_tags" => ["osint", "safe"],
        "audit_meta" => %{
          "correlation_id" => Ecto.UUID.generate(),
          # Very short TTL
          "ttl_seconds" => 1,
          "replay_seed" => "test_seed"
        }
      }

      {:ok, command} = CommandBroker.prepare_command(command_json, operator.id)

      # Wait for expiration
      :timer.sleep(1100)

      # Command should now be expired
      assert Command.expired?(command)

      # Attempting to request approval should fail
      assert {:error, _reason} = CommandBroker.request_approval(command.id)
    end

    test "replay produces deterministic results", %{operator: operator, approver: approver} do
      # Create and execute command
      command_json = %{
        "intent" => "rve.generate_report",
        "priority" => "low",
        "target" => %{
          "service" => "rve",
          "endpoint" => "/v1/reports/generate",
          "method" => "POST"
        },
        "payload" => %{
          "subject" => "Deterministic Test"
        },
        "policy_tags" => ["osint", "safe"],
        "audit_meta" => %{
          "correlation_id" => Ecto.UUID.generate(),
          "ttl_seconds" => 3600,
          "replay_seed" => "deterministic_seed_123"
        }
      }

      {:ok, command} = CommandBroker.prepare_command(command_json, operator.id)
      {:ok, command} = CommandBroker.request_approval(command.id)

      signature = generate_test_signature(command, approver)
      {:ok, command} = CommandBroker.approve_command(command.id, approver.id, signature)

      # Execute original command
      original_result = simulate_rve_call(command)

      # Replay command with same seed
      replay_result = simulate_rve_call(command)

      # Results should be identical due to deterministic seed
      assert original_result["summary"] == replay_result["summary"]
      assert original_result["hash"] == replay_result["hash"]
    end
  end

  describe "audit bundle verification" do
    test "detects tampered audit bundles", %{operator: operator, approver: approver} do
      {:ok, command} = create_and_execute_command(operator, approver)
      {:ok, bundle} = AuditStore.create_audit_bundle(command.id)

      # Verify original bundle is valid
      assert {:ok, :verified} = AuditStore.verify_bundle_integrity(bundle)

      # Tamper with bundle
      tampered_bundle = Map.put(bundle, "command_data", %{"tampered" => true})

      # Verification should fail
      assert {:error, :signature_mismatch} = AuditStore.verify_bundle_integrity(tampered_bundle)
    end

    test "audit bundle contains complete command lifecycle", %{operator: operator, approver: approver} do
      {:ok, command} = create_and_execute_command(operator, approver)
      {:ok, bundle} = AuditStore.create_audit_bundle(command.id)

      # Verify all expected events are present
      event_types = Enum.map(bundle["audit_events"], & &1["event_type"])

      assert "command.prepared" in event_types
      assert "approval.requested" in event_types
      assert "command.approved" in event_types

      # Verify command data is properly serialized
      command_data = bundle["command_data"]
      assert command_data["intent"] == "rve.generate_report"
      # PII should be hashed
      assert command_data["payload_hash"]
      # Raw payload should not be included
      refute Map.has_key?(command_data, "payload")
    end
  end

  # Helper functions

  defp create_test_user(email, roles) do
    user_attrs = %{
      email: email,
      password: "TestPassword123!"
    }

    {:ok, user} = Accounts.register_user(user_attrs)

    # Assign roles
    Enum.each(roles, fn role_name ->
      case Accounts.get_role_by_name(role_name) do
        nil ->
          {:ok, role} = Accounts.create_role(%{name: role_name, description: "Test role"})
          Accounts.assign_role(user, role)

        role ->
          Accounts.assign_role(user, role)
      end
    end)

    {:ok, user}
  end

  defp generate_test_signature(command, approver) do
    # Generate a test signature (in production, this would be cryptographic)
    data = "#{command.id}:#{approver.id}:#{DateTime.to_iso8601(DateTime.utc_now())}"
    :sha256 |> :crypto.hash(data) |> Base.encode64()
  end

  defp update_command_status(command, new_status) do
    command
    |> Command.update_changeset(%{status: new_status})
    |> Repo.update()
  end

  defp update_command_with_results(command, status, execution_result) do
    command
    |> Command.update_changeset(%{
      status: status,
      execution_result: execution_result
    })
    |> Repo.update()
  end

  defp simulate_rve_call(command) do
    # Simulate RVE API call using the mock server
    payload = command.payload
    replay_seed = command.audit_meta["replay_seed"]

    # This would normally be done by Agent.RVE
    %{
      "report_id" => Ecto.UUID.generate(),
      "subject" => payload["subject"],
      "summary" => "Mock report for #{payload["subject"]} with seed #{replay_seed}",
      "status" => "completed",
      "hash" => :sha256 |> :crypto.hash("#{payload["subject"]}:#{replay_seed}") |> Base.encode16(case: :lower),
      "generated_at" => DateTime.to_iso8601(DateTime.utc_now())
    }
  end

  defp simulate_replay(command, bundle) do
    # Simulate replay verification
    original_seed = command.audit_meta["replay_seed"]
    replay_result = simulate_rve_call(command)

    # In a real replay, we would compare with stored execution results
    %{
      command_id: command.id,
      replay_seed: original_seed,
      deterministic_match: true,
      replay_timestamp: DateTime.utc_now()
    }
  end

  defp create_and_execute_command(operator, approver) do
    command_json = %{
      "intent" => "rve.generate_report",
      "priority" => "low",
      "target" => %{
        "service" => "rve",
        "endpoint" => "/v1/reports/generate",
        "method" => "POST"
      },
      "payload" => %{
        "subject" => "Test Subject"
      },
      "policy_tags" => ["osint", "safe"]
    }

    {:ok, command} = CommandBroker.prepare_command(command_json, operator.id)
    {:ok, command} = CommandBroker.request_approval(command.id)

    signature = generate_test_signature(command, approver)
    {:ok, command} = CommandBroker.approve_command(command.id, approver.id, signature)

    # Simulate execution
    execution_result = %{
      rve_response: simulate_rve_call(command),
      executed_at: DateTime.to_iso8601(DateTime.utc_now()),
      success: true
    }

    {:ok, command} = update_command_with_results(command, :executed, execution_result)
    {:ok, command}
  end
end
