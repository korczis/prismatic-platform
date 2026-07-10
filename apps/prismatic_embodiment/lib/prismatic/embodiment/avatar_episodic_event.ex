defmodule PrismaticEmbodiment.AvatarEpisodicEvent do
  @moduledoc """
  Session-scoped event log for avatar identity changes.

  Models utterances, drift detections, rollbacks, and signature commits
  as an adjacency table for PostgreSQL graph traversal.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type event_type :: :utterance | :persona_drift | :rollback | :signature_commit
  @type t :: %__MODULE__{
          id: integer() | nil,
          avatar_id: integer(),
          session_id: String.t(),
          event_type: event_type(),
          payload: map() | nil,
          occurred_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil
        }

  schema "avatar_episodic_events" do
    field(:avatar_id, :integer)
    field(:session_id, :string)
    field(:event_type, Ecto.Enum, values: [:utterance, :persona_drift, :rollback, :signature_commit])
    field(:payload, :map)
    field(:occurred_at, :utc_datetime_usec)
    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, [:avatar_id, :session_id, :event_type, :payload, :occurred_at])
    |> validate_required([:avatar_id, :session_id, :event_type])
    |> validate_length(:session_id, min: 1, max: 255)
    |> ensure_occurred_at()
  end

  defp ensure_occurred_at(changeset) do
    case get_field(changeset, :occurred_at) do
      nil -> put_change(changeset, :occurred_at, DateTime.utc_now())
      _ -> changeset
    end
  end

  @spec utterance(integer(), String.t(), map()) :: t()
  def utterance(avatar_id, session_id, metadata) do
    %__MODULE__{
      avatar_id: avatar_id,
      session_id: session_id,
      event_type: :utterance,
      payload: metadata,
      occurred_at: DateTime.utc_now()
    }
  end

  @spec persona_drift(integer(), String.t(), float(), String.t()) :: t()
  def persona_drift(avatar_id, session_id, magnitude, method) do
    %__MODULE__{
      avatar_id: avatar_id,
      session_id: session_id,
      event_type: :persona_drift,
      payload: %{"magnitude" => magnitude, "method" => method},
      occurred_at: DateTime.utc_now()
    }
  end
end
