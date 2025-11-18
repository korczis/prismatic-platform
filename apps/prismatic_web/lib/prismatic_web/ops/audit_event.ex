defmodule PrismaticWeb.Ops.AuditEvent do
  @moduledoc """
  AuditEvent schema for immutable audit logging.

  This schema represents individual audit events in the system.
  All events are append-only and cryptographically signed for integrity.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "ops_audit_events" do
    field(:event_type, :string)
    field(:metadata, :map)
    field(:actor_id, :binary_id)
    field(:correlation_id, :string)
    field(:signature, :string)
    field(:node, :string)
    field(:process_id, :string)
    field(:search_vector, :string, virtual: true)

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @doc """
  Creates a changeset for audit event creation.

  Note: Audit events are immutable - no update changeset is provided.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(audit_event, attrs) do
    audit_event
    |> cast(attrs, [:event_type, :metadata, :actor_id, :correlation_id, :signature, :node, :process_id])
    |> validate_required([:event_type, :metadata, :correlation_id, :signature])
    |> validate_event_type()
    |> validate_metadata()
    |> validate_signature()
  end

  @doc """
  Returns valid event types for validation.
  """
  @spec valid_event_types() :: term()
  def valid_event_types do
    [
      # Command lifecycle events
      "command.prepared",
      "command.validated",
      "command.policy_checked",
      "command.enqueued",
      "command.approved",
      "command.cancelled",
      "command.executed",
      "command.failed",
      "command.replayed",

      # Approval workflow events
      "approval.requested",
      "approval.granted",
      "approval.denied",
      "approval.expired",

      # Execution events
      "execution.started",
      "execution.dry_run_completed",
      "execution.rve_call_started",
      "execution.rve_call_completed",
      "execution.rve_call_failed",
      "execution.completed",
      "execution.failed",

      # Security events
      "security.authentication_failed",
      "security.authorization_denied",
      "security.policy_violation",
      "security.signature_verification_failed",
      "security.rate_limit_exceeded",

      # System events
      "system.startup",
      "system.shutdown",
      "system.error",
      "system.configuration_changed",

      # Audit events
      "audit.bundle_created",
      "audit.bundle_exported",
      "audit.integrity_check_passed",
      "audit.integrity_check_failed"
    ]
  end

  @doc """
  Returns event types that indicate errors or failures.
  """
  @spec error_event_types() :: term()
  def error_event_types do
    [
      "command.failed",
      "execution.failed",
      "execution.rve_call_failed",
      "security.authentication_failed",
      "security.authorization_denied",
      "security.policy_violation",
      "security.signature_verification_failed",
      "security.rate_limit_exceeded",
      "system.error",
      "audit.integrity_check_failed"
    ]
  end

  @doc """
  Returns event types that require immediate attention.
  """
  @spec critical_event_types() :: term()
  def critical_event_types do
    [
      "security.policy_violation",
      "security.signature_verification_failed",
      "audit.integrity_check_failed",
      "system.error"
    ]
  end

  @doc """
  Checks if an event type indicates an error condition.
  """
  def error_event?(event_type) do
    event_type in error_event_types()
  end

  @doc """
  Checks if an event type requires immediate attention.
  """
  def critical_event?(event_type) do
    event_type in critical_event_types()
  end

  # Private validation functions

  defp validate_event_type(changeset) do
    event_type = get_field(changeset, :event_type)

    if event_type in valid_event_types() do
      changeset
    else
      add_error(changeset, :event_type, "is not a valid event type")
    end
  end

  defp validate_metadata(changeset) do
    metadata = get_field(changeset, :metadata)

    cond do
      not is_map(metadata) ->
        add_error(changeset, :metadata, "must be a map")

      map_size(metadata) == 0 ->
        add_error(changeset, :metadata, "cannot be empty")

      true ->
        validate_metadata_structure(changeset, metadata)
    end
  end

  defp validate_metadata_structure(changeset, metadata) do
    # Validate that sensitive data is not stored in plain text
    if contains_sensitive_data?(metadata) do
      add_error(changeset, :metadata, "contains sensitive data that should be hashed or redacted")
    else
      changeset
    end
  end

  defp validate_signature(changeset) do
    signature = get_field(changeset, :signature)

    cond do
      is_nil(signature) or signature == "" ->
        add_error(changeset, :signature, "is required for audit integrity")

      not is_binary(signature) ->
        add_error(changeset, :signature, "must be a binary string")

      byte_size(signature) < 32 ->
        add_error(changeset, :signature, "is too short for cryptographic security")

      true ->
        changeset
    end
  end

  defp contains_sensitive_data?(metadata) when is_map(metadata) do
    sensitive_keys = [
      "password",
      "secret",
      "token",
      "key",
      "credential",
      "ssn",
      "social_security",
      "credit_card",
      "bank_account"
    ]

    metadata_string = metadata |> Jason.encode!() |> String.downcase()

    Enum.any?(sensitive_keys, fn key ->
      String.contains?(metadata_string, key) and
        not String.contains?(metadata_string, "#{key}_hash") and
        not String.contains?(metadata_string, "#{key}_redacted")
    end)
  end

  defp contains_sensitive_data?(_), do: false
end
