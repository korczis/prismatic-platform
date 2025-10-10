defmodule PrismaticWeb.Ops.CommandBroker do
  @moduledoc """
  CommandBroker - Central validation and orchestration layer for RVE commands.

  This module handles:
  - Command validation against JSON schema
  - Policy checks and compliance validation
  - Audit logging and state management
  - Approval workflow orchestration
  - Command queuing for execution

  All operations are logged to the audit store for compliance and replay.
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Ops.AuditStore
  alias PrismaticWeb.Ops.Command
  alias PrismaticWeb.Ops.PolicyEngine
  alias PrismaticWeb.Repo

  require Logger

  @doc """
  Prepares a new command for execution.

  This function:
  1. Validates the command JSON against schema
  2. Runs policy checks
  3. Stores the command in PREPARED state
  4. Triggers dry run if required

  Returns {:ok, command} or {:error, reasons}
  """
  def prepare_command(command_json, created_by) do
    with {:ok, validated_json} <- Command.validate_json(command_json),
         {:ok, enriched_json} <- enrich_command(validated_json, created_by),
         {:ok, policy_result} <- PolicyEngine.check_policies(enriched_json),
         {:ok, command} <- create_command(enriched_json, policy_result) do
      # Log the preparation
      AuditStore.log_event("command.prepared", %{
        command_id: command.id,
        created_by: created_by,
        intent: command.intent,
        priority: command.priority,
        policy_tags: command.policy_tags
      })

      # Trigger dry run if required
      if command.dry_run do
        schedule_dry_run(command)
      end

      {:ok, command}
    else
      {:error, reasons} ->
        Logger.warning("Command preparation failed", %{
          created_by: created_by,
          errors: reasons
        })

        {:error, reasons}
    end
  end

  @doc """
  Requests approval for a prepared command.

  Determines required approvers based on priority and policy tags,
  then notifies appropriate approvers.
  """
  def request_approval(command_id) do
    with {:ok, command} <- get_command(command_id),
         :ok <- validate_state_transition(command, :awaiting_approval),
         {:ok, approvers} <- determine_required_approvers(command),
         {:ok, updated_command} <- update_command_status(command, :awaiting_approval) do
      # Notify approvers
      notify_approvers(updated_command, approvers)

      AuditStore.log_event("approval.requested", %{
        command_id: command_id,
        required_approvers: approvers,
        priority: command.priority
      })

      {:ok, updated_command}
    end
  end

  @doc """
  Approves a command with cryptographic signature.

  Validates the approver's authority and signature,
  then updates the command approval status.
  """
  def approve_command(command_id, approver_id, signature) do
    with {:ok, command} <- get_command(command_id),
         :ok <- validate_approver_authority(command, approver_id),
         :ok <- validate_signature(command, approver_id, signature),
         {:ok, updated_command} <- add_approval(command, approver_id, signature) do
      AuditStore.log_event("command.approved", %{
        command_id: command_id,
        approved_by: approver_id,
        signature_hash: hash_signature(signature)
      })

      # Check if fully approved and ready for execution
      if fully_approved?(updated_command) do
        enqueue_for_execution(updated_command)
      end

      {:ok, updated_command}
    end
  end

  @doc """
  Enqueues an approved command for execution.
  """
  def enqueue_for_execution(command) do
    with :ok <- validate_state_transition(command, :approved),
         {:ok, updated_command} <- update_command_status(command, :approved) do
      # Send to execution queue (using Oban or similar)
      schedule_execution(updated_command)

      AuditStore.log_event("command.enqueued", %{
        command_id: command.id,
        intent: command.intent,
        scheduled_at: DateTime.utc_now()
      })

      {:ok, updated_command}
    end
  end

  @doc """
  Lists commands with optional filtering.
  """
  def list_commands(filters \\ %{}) do
    Command
    |> apply_filters(filters)
    |> order_by([c], desc: c.inserted_at)
    |> Repo.all()
  end

  @doc """
  Gets a command by ID with full audit trail.
  """
  def get_command_with_audit(command_id) do
    with {:ok, command} <- get_command(command_id) do
      audit_events = AuditStore.get_events_for_command(command_id)
      {:ok, %{command: command, audit_events: audit_events}}
    end
  end

  @doc """
  Cancels a command if it's not yet executed.
  """
  def cancel_command(command_id, cancelled_by, reason) do
    with {:ok, command} <- get_command(command_id),
         :ok <- validate_cancellable(command),
         {:ok, updated_command} <- update_command_status(command, :failed) do
      AuditStore.log_event("command.cancelled", %{
        command_id: command_id,
        cancelled_by: cancelled_by,
        reason: reason
      })

      {:ok, updated_command}
    end
  end

  # Private functions

  defp enrich_command(command_json, created_by) do
    enriched = Command.new_command(Map.put(command_json, "created_by", created_by))
    {:ok, enriched}
  end

  defp create_command(command_json, _policy_result) do
    attrs = %{
      created_by: command_json["created_by"],
      intent: command_json["intent"],
      priority: String.to_existing_atom(command_json["priority"]),
      target: command_json["target"],
      payload: command_json["payload"],
      dry_run: command_json["dry_run"],
      policy_tags: command_json["policy_tags"],
      approval: command_json["approval"],
      audit_meta: command_json["audit_meta"]
    }

    %Command{}
    |> Command.changeset(attrs)
    |> Repo.insert()
  end

  defp get_command(command_id) do
    case Repo.get(Command, command_id) do
      nil -> {:error, :not_found}
      command -> {:ok, command}
    end
  end

  defp update_command_status(command, new_status) do
    command
    |> Command.update_changeset(%{status: new_status})
    |> Repo.update()
  end

  defp validate_state_transition(command, target_status) do
    valid_transitions = %{
      prepared: [:awaiting_approval, :approved],
      awaiting_approval: [:approved, :failed],
      approved: [:executing, :failed],
      executing: [:executed, :failed],
      executed: [:replayed],
      failed: [:prepared]
    }

    if target_status in Map.get(valid_transitions, command.status, []) do
      :ok
    else
      {:error, "Invalid state transition from #{command.status} to #{target_status}"}
    end
  end

  defp determine_required_approvers(command) do
    # Based on priority and policy tags, determine who needs to approve
    base_approvers =
      case command.priority do
        :low -> ["approver"]
        :medium -> ["approver"]
        :high -> ["approver", "compliance"]
        :critical -> ["approver", "compliance", "legal"]
      end

    # Add additional approvers based on policy tags
    additional_approvers =
      if "legal-review" in command.policy_tags, do: ["legal"], else: []

    approvers = Enum.uniq(base_approvers ++ additional_approvers)
    {:ok, approvers}
  end

  defp validate_approver_authority(command, approver_id) do
    # Check if the approver has the right role for this command
    with {:ok, user} <- approver_id |> Accounts.get_user!() |> then(&{:ok, &1}),
         {:ok, roles} <- {:ok, Accounts.get_user_roles(user)} do
      required_roles =
        case command.priority do
          :low -> ["approver", "compliance", "admin"]
          :medium -> ["approver", "compliance", "admin"]
          :high -> ["compliance", "admin"]
          :critical -> ["admin"]
        end

      if Enum.any?(roles, &(&1 in required_roles)) do
        :ok
      else
        {:error, "Insufficient privileges to approve #{command.priority} priority command"}
      end
    end
  rescue
    Ecto.NoResultsError -> {:error, "Approver not found"}
  end

  defp validate_signature(_command, _approver_id, signature) do
    # TODO: Implement cryptographic signature validation
    # For now, just check that signature is present
    if is_binary(signature) and byte_size(signature) > 0 do
      :ok
    else
      {:error, "Invalid signature"}
    end
  end

  defp add_approval(command, approver_id, signature) do
    current_approval = command.approval

    updated_approval =
      Map.merge(current_approval, %{
        "approved_by" => approver_id,
        "approved_at" => DateTime.to_iso8601(DateTime.utc_now()),
        "signature" => signature
      })

    command
    |> Command.update_changeset(%{approval: updated_approval})
    |> Repo.update()
  end

  defp fully_approved?(command) do
    approval = command.approval
    approval["required"] && approval["approved_by"] && approval["signature"]
  end

  defp validate_cancellable(command) do
    if command.status in [:prepared, :awaiting_approval, :approved] do
      :ok
    else
      {:error, "Cannot cancel command in #{command.status} state"}
    end
  end

  defp schedule_dry_run(command) do
    # TODO: Schedule dry run job
    Logger.info("Scheduling dry run for command #{command.id}")
  end

  defp schedule_execution(command) do
    # TODO: Schedule execution job
    Logger.info("Scheduling execution for command #{command.id}")
  end

  defp notify_approvers(command, approvers) do
    # TODO: Implement approver notifications
    Logger.info("Notifying approvers #{inspect(approvers)} for command #{command.id}")
  end

  defp hash_signature(signature) do
    :sha256 |> :crypto.hash(signature) |> Base.encode64()
  end

  defp apply_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:status, status}, query -> where(query, [c], c.status == ^status)
      {:created_by, user}, query -> where(query, [c], c.created_by == ^user)
      {:intent, intent}, query -> where(query, [c], c.intent == ^intent)
      {:priority, priority}, query -> where(query, [c], c.priority == ^priority)
      _, query -> query
    end)
  end
end
