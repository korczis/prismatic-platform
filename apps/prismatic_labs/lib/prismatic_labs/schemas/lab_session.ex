defmodule PrismaticLabs.Schemas.LabSession do
  @moduledoc """
  Schema for lab sessions with comprehensive state management
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Prismatic.Accounts.User
  alias PrismaticLabs.Schemas.LabAudit
  alias PrismaticLabs.Schemas.LabExecution

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @lab_types ~w(playbook blackboard lean4 smalltalk ollama)
  @classification_levels ~w(public internal confidential secret top_secret)
  @statuses ~w(active paused completed expired terminated)

  schema "labs_sessions" do
    belongs_to(:user, User)
    has_many(:executions, LabExecution, foreign_key: :session_id)
    has_many(:audit_entries, LabAudit, foreign_key: :session_id)

    field(:lab_type, :string)
    field(:classification_level, :string, default: "public")
    field(:status, :string, default: "active")
    field(:config, :map, default: %{})
    field(:state, :map, default: %{})
    field(:resource_usage, :map, default: %{})
    field(:started_at, :utc_datetime_usec)
    field(:last_activity_at, :utc_datetime_usec)
    field(:expires_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          user_id: Ecto.UUID.t() | nil,
          user: User.t() | Ecto.Association.NotLoaded.t() | nil,
          executions: [LabExecution.t()] | Ecto.Association.NotLoaded.t(),
          audit_entries: [LabAudit.t()] | Ecto.Association.NotLoaded.t(),
          lab_type: String.t() | nil,
          classification_level: String.t(),
          status: String.t(),
          config: map(),
          state: map(),
          resource_usage: map(),
          started_at: DateTime.t() | nil,
          last_activity_at: DateTime.t() | nil,
          expires_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc """
  Changeset for creating a new lab session
  """
  @spec create_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(session, attrs) do
    session
    |> cast(attrs, [
      :user_id,
      :lab_type,
      :classification_level,
      :config,
      :expires_at,
      :started_at,
      :last_activity_at
    ])
    |> validate_required([:user_id, :lab_type])
    |> validate_inclusion(:lab_type, @lab_types)
    |> validate_inclusion(:classification_level, @classification_levels)
    |> validate_config()
    |> put_timestamps()
  end

  @doc """
  Changeset for updating session state and activity
  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(session, attrs) do
    session
    |> cast(attrs, [:status, :state, :resource_usage, :last_activity_at])
    |> validate_inclusion(:status, @statuses)
    |> put_change(:last_activity_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  @doc """
  Changeset for terminating a session
  """
  @spec terminate_changeset(term(), term()) :: term()
  def terminate_changeset(session, reason \\ "user_terminated") do
    session
    |> change(status: "terminated")
    |> put_change(:last_activity_at, DateTime.truncate(DateTime.utc_now(), :second))
    |> put_change(:state, Map.put(session.state || %{}, "termination_reason", reason))
  end

  # Private helper functions

  defp validate_config(changeset) do
    case get_field(changeset, :config) do
      nil -> changeset
      config when is_map(config) -> changeset
      _ -> add_error(changeset, :config, "must be a valid map")
    end
  end

  defp put_timestamps(changeset) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    changeset
    |> put_change(:started_at, now)
    |> put_change(:last_activity_at, now)
  end

  @doc """
  Returns the list of valid lab types
  """
  def lab_types, do: @lab_types

  @doc """
  Returns the list of valid classification levels
  """
  def classification_levels, do: @classification_levels

  @doc """
  Returns the list of valid statuses
  """
  def statuses, do: @statuses
end
