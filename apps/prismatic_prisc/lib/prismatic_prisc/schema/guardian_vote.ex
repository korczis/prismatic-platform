defmodule PrismaticPrisc.Schema.GuardianVote do
  @moduledoc """
  Ecto schema for Guardian Council votes.

  Tracks all voting actions by Guardians including:
  - PAUSE requests (1-of-3)
  - ACTION votes (2-of-3)
  - Vote tallying and execution

  ## Vote Types

  | Type | Quorum | Description |
  |------|--------|-------------|
  | `:pause` | 1-of-3 | Pause state transitions |
  | `:expedite` | 2-of-3 | Speed up FINALIZING → EXECUTED |
  | `:override_pause` | 2-of-3 | Override existing pause |
  | `:emergency_execute` | 2-of-3 | Emergency Grand Finale |

  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @guardians [:linh, :klob, :zadr]
  @vote_types [:pause, :expedite, :override_pause, :emergency_execute]

  schema "prisc_guardian_votes" do
    field(:guardian, Ecto.Enum, values: @guardians)
    field(:vote_type, Ecto.Enum, values: @vote_types)
    field(:reason, :string)
    field(:voted_at, :utc_datetime_usec)

    # Vote session tracking
    field(:session_id, :binary_id)
    field(:session_date, :date)

    # Execution tracking
    field(:executed, :boolean, default: false)
    field(:executed_at, :utc_datetime_usec)
    field(:execution_result, :string)

    # Signature for verification
    field(:signature, :binary)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:guardian, :vote_type, :voted_at]
  @optional_fields [
    :reason,
    :session_id,
    :session_date,
    :executed,
    :executed_at,
    :execution_result,
    :signature
  ]

  @doc """
  Creates a changeset for a new vote.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(vote, attrs) do
    vote
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:guardian, @guardians)
    |> validate_inclusion(:vote_type, @vote_types)
    |> set_session_info()
  end

  @doc """
  Creates a new pause vote.
  """
  @spec pause_vote(atom(), String.t()) :: Ecto.Changeset.t()
  def pause_vote(guardian, reason) do
    changeset(%__MODULE__{}, %{
      guardian: guardian,
      vote_type: :pause,
      reason: reason,
      voted_at: DateTime.utc_now()
    })
  end

  @doc """
  Creates a new action vote.
  """
  @spec action_vote(atom(), atom(), String.t()) :: Ecto.Changeset.t()
  def action_vote(guardian, action, reason \\ nil) do
    changeset(%__MODULE__{}, %{
      guardian: guardian,
      vote_type: action,
      reason: reason,
      voted_at: DateTime.utc_now()
    })
  end

  @doc """
  Marks a vote as executed.
  """
  @spec execute_changeset(t(), String.t()) :: Ecto.Changeset.t()
  def execute_changeset(vote, result) do
    changeset(vote, %{
      executed: true,
      executed_at: DateTime.utc_now(),
      execution_result: result
    })
  end

  @doc """
  Returns required quorum for vote type.
  """
  @spec required_quorum(atom()) :: non_neg_integer()
  def required_quorum(:pause), do: 1
  def required_quorum(:expedite), do: 2
  def required_quorum(:override_pause), do: 2
  def required_quorum(:emergency_execute), do: 2
  def required_quorum(_), do: 2

  @doc """
  Checks if quorum is met for a list of votes.
  """
  @spec quorum_met?(list(t()), atom()) :: boolean()
  def quorum_met?(votes, vote_type) do
    unique_guardians =
      votes
      |> Enum.filter(&(&1.vote_type == vote_type))
      |> Enum.map(& &1.guardian)
      |> Enum.uniq()
      |> length()

    unique_guardians >= required_quorum(vote_type)
  end

  # Private functions

  defp set_session_info(changeset) do
    now = DateTime.utc_now()
    session_id = Ecto.UUID.generate()

    changeset
    |> put_change(:session_id, session_id)
    |> put_change(:session_date, DateTime.to_date(now))
  end
end
