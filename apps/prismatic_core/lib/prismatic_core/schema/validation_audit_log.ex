defmodule PrismaticCore.Schema.ValidationAuditLog do
  @moduledoc """
  Ecto schema for validation audit logs.

  Provides comprehensive audit trail for all validation operations
  with detailed event tracking and metadata.
  """
  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticCore.Schema.ValidationRequest
  alias PrismaticCore.Schema.ValidationSession

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @event_types ~w(request_created validation_started agent_assigned proof_attempt result_generated validation_completed validation_failed chain_created confidence_calculated audit_logged)a
  @consciousness_levels ~w(l1_reaction l2_pattern l3_prediction l4_reflection l5_meta_reflection l6_abstraction l7_transposition l8_epistemic_resonance l9_self_recursive l10_trans_ontological l11_annihilation l12_singularity)a

  schema "validation_audit_logs" do
    field(:event_type, Ecto.Enum, values: @event_types)
    field(:event_data, :map)
    field(:agent_id, :string)
    field(:investigation_id, :binary_id)
    field(:user_id, :string)
    field(:session_identifier, :string)
    field(:metadata, :map, default: %{})
    field(:consciousness_level, Ecto.Enum, values: @consciousness_levels)

    belongs_to(:request, ValidationRequest)
    belongs_to(:session, ValidationSession)

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  @doc """
  Executes changeset.

    iex> PrismaticCore.Schema.ValidationAuditLog.changeset(arg_1, %{})
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.changeset(arg_2, %{})
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.changeset(arg_3, %{})
    result
  """
  def changeset(audit_log, attrs) do
    audit_log
    |> cast(attrs, [
      :request_id,
      :session_id,
      :event_type,
      :event_data,
      :agent_id,
      :investigation_id,
      :user_id,
      :session_identifier,
      :metadata,
      :consciousness_level
    ])
    |> validate_required([:event_type, :event_data])
    |> validate_inclusion(:event_type, @event_types)
    |> validate_inclusion(:consciousness_level, @consciousness_levels)
    |> foreign_key_constraint(:request_id)
    |> foreign_key_constraint(:session_id)
    |> validate_event_data_structure()
  end

  @doc """
  Creates a changeset for a new audit log entry.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  @doc """
  Creates changeset given attrs.

    iex> PrismaticCore.Schema.ValidationAuditLog.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.ValidationAuditLog.create_changeset(%{})
    {:ok, struct}

    iex> PrismaticCore.Schema.ValidationAuditLog.create_changeset(%{})
    {:ok, struct}
  """
  def create_changeset(attrs) do
    attrs_with_defaults = Map.put_new(attrs, "metadata", %{})

    changeset(%__MODULE__{}, attrs_with_defaults)
  end

  @doc """
  Creates an audit log for request creation.
  """
  @spec log_request_created(term(), term(), term(), term(), term()) :: term()
  @doc """
  Executes log request created.

    iex> PrismaticCore.Schema.ValidationAuditLog.log_request_created("id_1", "id_1", "id_1", arg_1, arg_1)
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.log_request_created("id_2", "id_2", "id_2", arg_2, arg_2)
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.log_request_created("id_3", "id_3", "id_3", arg_3, arg_3)
    result
  """
  def log_request_created(request_id, session_id, investigation_id, created_by, request_data) do
    attrs = %{
      request_id: request_id,
      session_id: session_id,
      event_type: :request_created,
      event_data: %{
        request_type: request_data.request_type,
        consciousness_level: request_data.consciousness_level,
        priority: request_data.priority
      },
      investigation_id: investigation_id,
      user_id: created_by,
      consciousness_level: request_data.consciousness_level,
      metadata: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        source: "validation_orchestrator"
      }
    }

    create_changeset(attrs)
  end

  @doc """
  Creates an audit log for validation start.
  """
  @spec log_validation_started(term(), term(), term()) :: term()
  @doc """
  Executes log validation started.

    iex> PrismaticCore.Schema.ValidationAuditLog.log_validation_started("id_1", "id_1", "id_1")
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.log_validation_started("id_2", "id_2", "id_2")
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.log_validation_started("id_3", "id_3", "id_3")
    result
  """
  def log_validation_started(request_id, agent_id, validator_type) do
    attrs = %{
      request_id: request_id,
      event_type: :validation_started,
      event_data: %{
        validator_type: validator_type,
        agent_id: agent_id
      },
      agent_id: agent_id,
      metadata: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        source: "validation_agent"
      }
    }

    create_changeset(attrs)
  end

  @doc """
  Creates an audit log for validation completion.
  """
  @spec log_validation_completed(term(), term(), term()) :: term()
  @doc """
  Executes log validation completed.

    iex> PrismaticCore.Schema.ValidationAuditLog.log_validation_completed("id_1", "id_1", arg_1)
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.log_validation_completed("id_2", "id_2", arg_2)
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.log_validation_completed("id_3", "id_3", arg_3)
    result
  """
  def log_validation_completed(request_id, agent_id, result_data) do
    attrs = %{
      request_id: request_id,
      event_type: :validation_completed,
      event_data: %{
        status: result_data.status,
        confidence_score: result_data.confidence_score,
        execution_time_ms: result_data.execution_time_ms
      },
      agent_id: agent_id,
      metadata: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        source: "validation_agent"
      }
    }

    create_changeset(attrs)
  end

  @doc """
  Creates an audit log for validation failure.
  """
  @spec log_validation_failed(term(), term(), term()) :: term()
  @doc """
  Executes log validation failed.

    iex> PrismaticCore.Schema.ValidationAuditLog.log_validation_failed("id_1", "id_1", arg_1)
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.log_validation_failed("id_2", "id_2", arg_2)
    result

    iex> PrismaticCore.Schema.ValidationAuditLog.log_validation_failed("id_3", "id_3", arg_3)
    result
  """
  def log_validation_failed(request_id, agent_id, error_reason) do
    attrs = %{
      request_id: request_id,
      event_type: :validation_failed,
      event_data: %{
        error_reason: error_reason,
        agent_id: agent_id
      },
      agent_id: agent_id,
      metadata: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        source: "validation_agent"
      }
    }

    create_changeset(attrs)
  end

  # Private helper functions

  defp validate_event_data_structure(changeset) do
    case get_field(changeset, :event_data) do
      nil ->
        changeset

      event_data when is_map(event_data) ->
        event_type = get_field(changeset, :event_type)
        validate_event_data_for_type(changeset, event_data, event_type)

      _ ->
        add_error(changeset, :event_data, "must be a valid map structure")
    end
  end

  defp validate_event_data_for_type(changeset, _event_data, _event_type) do
    # For now, accept any valid map structure
    # In the future, we could add specific validation for each event type
    changeset
  end
end
