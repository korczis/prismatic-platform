defmodule Prismatic.Societies.Schema.SocietyMember do
  @moduledoc """
  Schema for society members - agents participating in a society.

  Each member has a role within the society and contributes their
  capabilities to the collective goals.

  ## Member Roles

  - `:leader` - Coordinates society activities and makes decisions
  - `:specialist` - Provides specialized capabilities
  - `:worker` - Executes assigned tasks
  - `:advisor` - Provides guidance and recommendations
  - `:observer` - Monitors society activities
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          society_id: binary(),
          agent_id: String.t(),
          role: atom(),
          status: atom(),
          capabilities: [String.t()],
          configuration: map(),
          tasks_completed: integer(),
          tasks_failed: integer(),
          contribution_score: float() | nil,
          joined_at: DateTime.t(),
          last_active_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "society_agents" do
    belongs_to :society, Prismatic.Societies.Schema.Society

    field :agent_id, :string

    field :role, Ecto.Enum,
      values: [:leader, :specialist, :worker, :advisor, :observer],
      default: :worker

    field :status, Ecto.Enum,
      values: [:active, :inactive, :busy, :unavailable],
      default: :active

    field :capabilities, {:array, :string}, default: []
    field :configuration, :map, default: %{}

    # Performance tracking
    field :tasks_completed, :integer, default: 0
    field :tasks_failed, :integer, default: 0
    field :contribution_score, :float

    field :joined_at, :utc_datetime_usec
    field :last_active_at, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating a society member.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(member, attrs) do
    member
    |> cast(attrs, [
      :society_id,
      :agent_id,
      :role,
      :status,
      :capabilities,
      :configuration,
      :tasks_completed,
      :tasks_failed,
      :contribution_score,
      :joined_at,
      :last_active_at
    ])
    |> validate_required([:society_id, :agent_id, :role])
    |> validate_length(:agent_id, min: 3, max: 255)
    |> validate_number(:contribution_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> foreign_key_constraint(:society_id)
    |> unique_constraint([:society_id, :agent_id])
  end

  @doc """
  Changeset for updating member status.
  """
  @spec status_changeset(t(), atom()) :: Ecto.Changeset.t()
  def status_changeset(member, status) do
    member
    |> change(status: status, last_active_at: DateTime.utc_now() |> DateTime.truncate(:second))
    |> validate_required([:status])
  end
end
