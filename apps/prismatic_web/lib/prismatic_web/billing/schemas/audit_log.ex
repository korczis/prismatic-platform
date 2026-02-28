defmodule PrismaticWeb.Billing.Schemas.AuditLog do
  @moduledoc """
  Audit log schema for compliance and security tracking.

  Provides comprehensive audit trail for all billing-related operations,
  required for regulatory compliance including PCI-DSS, GDPR, and SOX.

  ## Compliance Standards

  - **PCI-DSS** - Payment Card Industry Data Security Standard
    Requirement 10: Track and monitor all access to network resources
  - **GDPR** - General Data Protection Regulation
    Article 30: Records of processing activities
  - **SOX** - Sarbanes-Oxley Act
    Section 404: Internal control over financial reporting

  ## Immutability

  Audit log entries are append-only and never deleted.
  All changes create new entries with references to originals.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Tenants.Tenant

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @event_types [
    # Customer lifecycle
    :customer_created,
    :customer_updated,
    :customer_deleted,
    # Subscription lifecycle
    :subscription_created,
    :subscription_updated,
    :subscription_canceled,
    :subscription_reactivated,
    # Payment events
    :payment_succeeded,
    :payment_failed,
    :payment_refunded,
    :payment_disputed,
    # Webhook events
    :webhook_received,
    :webhook_processed,
    :webhook_failed,
    # Access control
    :access_granted,
    :access_denied,
    :access_revoked,
    # API management
    :api_key_created,
    :api_key_revoked,
    :api_key_rotated,
    # Data operations
    :data_exported,
    :data_deleted,
    :data_anonymized
  ]

  @severities [:info, :warning, :error, :critical]
  @statuses [:pending, :processing, :success, :failed, :ignored]

  schema "audit_logs" do
    belongs_to(:tenant, Tenant)
    belongs_to(:subscription, Subscription)
    belongs_to(:customer, PrismaticWeb.Billing.Customer)

    # Event identification
    field(:event_id, :string)
    field(:event_type, Ecto.Enum, values: @event_types)
    field(:stripe_event_type, :string)

    # Processing status
    field(:status, Ecto.Enum, values: @statuses)
    field(:severity, Ecto.Enum, values: @severities)

    # Actor information
    field(:actor, :string)
    field(:actor_type, :string)
    field(:remote_ip, :string)
    field(:user_agent, :string)

    # Event details
    field(:action, :string)
    field(:description, :string)
    field(:raw_data, :map, default: %{})
    field(:metadata, :map, default: %{})

    # Error tracking
    field(:error_message, :string)
    field(:error_stack_trace, :string)

    # Timestamps
    field(:event_timestamp, :utc_datetime)
    field(:processed_at, :utc_datetime)

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating an audit log entry.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(audit_log, attrs) do
    audit_log
    |> cast(attrs, [
      :tenant_id,
      :subscription_id,
      :customer_id,
      :event_id,
      :event_type,
      :stripe_event_type,
      :status,
      :severity,
      :actor,
      :actor_type,
      :remote_ip,
      :user_agent,
      :action,
      :description,
      :raw_data,
      :metadata,
      :error_message,
      :error_stack_trace,
      :event_timestamp,
      :processed_at
    ])
    |> validate_required([:event_type, :status, :severity, :event_timestamp])
    |> validate_inclusion(:event_type, @event_types)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:severity, @severities)
    |> unique_constraint(:event_id)
  end

  @doc """
  Marks audit log as successfully processed.
  """
  @spec mark_processed(term()) :: term()
  def mark_processed(audit_log) do
    audit_log
    |> change()
    |> put_change(:status, :success)
    |> put_change(:processed_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  @doc """
  Records processing failure.
  """
  @spec mark_failed(term(), term()) :: term()
  def mark_failed(audit_log, error_message) do
    audit_log
    |> change()
    |> put_change(:status, :failed)
    |> put_change(:error_message, error_message)
    |> put_change(:processed_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  @doc """
  Creates changeset for customer event.
  """
  @spec customer_event_changeset(term()) :: term()
  def customer_event_changeset(attrs) do
    changeset(
      %__MODULE__{},
      attrs
      |> Map.put(:event_type, :customer_created)
      |> Map.put(:severity, :info)
      |> Map.put(:status, :pending)
      |> Map.put_new(:event_timestamp, DateTime.truncate(DateTime.utc_now(), :second))
    )
  end

  @doc """
  Creates changeset for payment event.
  """
  @spec payment_event_changeset(term()) :: term()
  def payment_event_changeset(attrs) do
    severity =
      case Map.get(attrs, :event_type) do
        :payment_failed -> :error
        :payment_disputed -> :critical
        _ -> :info
      end

    changeset(
      %__MODULE__{},
      attrs
      |> Map.put(:severity, severity)
      |> Map.put(:status, :pending)
      |> Map.put_new(:event_timestamp, DateTime.truncate(DateTime.utc_now(), :second))
    )
  end

  @doc """
  Creates changeset for webhook event.
  """
  @spec webhook_event_changeset(term()) :: term()
  def webhook_event_changeset(attrs) do
    changeset(
      %__MODULE__{},
      attrs
      |> Map.put(:event_type, :webhook_received)
      |> Map.put(:severity, :info)
      |> Map.put(:status, :processing)
      |> Map.put_new(:event_timestamp, DateTime.truncate(DateTime.utc_now(), :second))
    )
  end

  @doc """
  Creates changeset for security event.
  """
  @spec security_event_changeset(term()) :: term()
  def security_event_changeset(attrs) do
    changeset(
      %__MODULE__{},
      attrs
      |> Map.put(:severity, :critical)
      |> Map.put(:status, :pending)
      |> Map.put_new(:event_timestamp, DateTime.truncate(DateTime.utc_now(), :second))
    )
  end
end
