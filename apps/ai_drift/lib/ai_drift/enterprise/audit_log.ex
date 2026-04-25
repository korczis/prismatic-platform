defmodule AiDrift.Enterprise.AuditLog do
  @moduledoc """
  Audit Log Schema for AI Drift Enterprise System.

  Tracks all policy changes, deployments, and administrative actions
  with full forensic trail capabilities.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias AiDrift.Enterprise.Policy
  alias AiDrift.Enterprise.PolicyVersion

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  @type t :: %__MODULE__{
          id: binary(),
          policy_id: binary(),
          policy_version_id: binary() | nil,
          action: atom(),
          actor: String.t(),
          metadata: map(),
          changes: map(),
          ip_address: String.t() | nil,
          user_agent: String.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "audit_logs" do
    belongs_to(:policy, Policy)
    belongs_to(:policy_version, PolicyVersion)

    field(:action, Ecto.Enum,
      values: [
        :policy_created,
        :policy_updated,
        :policy_deleted,
        :version_created,
        :version_activated,
        :version_deactivated,
        :deployment_started,
        :deployment_completed,
        :deployment_failed,
        :rollback_initiated,
        :rollback_completed,
        :config_updated
      ]
    )

    field(:actor, :string)
    field(:metadata, :map, default: %{})
    field(:changes, :map, default: %{})
    field(:ip_address, :string)
    field(:user_agent, :string)

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for an audit log entry.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = audit_log, attrs) do
    audit_log
    |> cast(attrs, [
      :policy_id,
      :policy_version_id,
      :action,
      :actor,
      :metadata,
      :changes,
      :ip_address,
      :user_agent
    ])
    |> validate_required([:policy_id, :action, :actor])
    |> validate_length(:actor, min: 1, max: 255)
    |> validate_length(:ip_address, max: 45)
    |> validate_length(:user_agent, max: 500)
    |> foreign_key_constraint(:policy_id)
    |> foreign_key_constraint(:policy_version_id)
  end

  @doc """
  Creates an audit log entry for policy creation.
  """
  @spec log_policy_creation(binary(), String.t(), map(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def log_policy_creation(policy_id, actor, policy_data, metadata \\ %{}) do
    %__MODULE__{}
    |> changeset(%{
      policy_id: policy_id,
      action: :policy_created,
      actor: actor,
      changes: policy_data,
      metadata: metadata
    })
  end

  @doc """
  Creates an audit log entry for version activation.
  """
  @spec log_version_activation(binary(), binary(), String.t(), map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def log_version_activation(policy_id, version_id, actor, metadata \\ %{}) do
    %__MODULE__{}
    |> changeset(%{
      policy_id: policy_id,
      policy_version_id: version_id,
      action: :version_activated,
      actor: actor,
      metadata: metadata
    })
  end
end
