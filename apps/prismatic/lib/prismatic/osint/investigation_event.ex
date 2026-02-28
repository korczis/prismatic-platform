defmodule Prismatic.OSINT.InvestigationEvent do
  @moduledoc """
  Ecto schema for investigation events (audit trail).

  Tracks all significant events in an investigation's lifecycle:

  - **Status changes** - created, started, completed, failed
  - **Updates** - Priority changes, metadata updates
  - **User actions** - Manual interventions, notes added
  - **System events** - Auto-correlation, sync operations

  ## Event Types

  - `:created` - Investigation created
  - `:started` - Investigation started
  - `:completed` - Investigation completed
  - `:failed` - Investigation failed
  - `:updated` - Investigation updated
  - `:status_changed` - Status manually changed
  - `:priority_changed` - Priority changed
  - `:correlated` - Auto-correlated with another investigation
  - `:note_added` - User added note
  - `:assigned` - Investigation assigned to user

  ## Example

      # Create event record
      %InvestigationEvent{}
      |> InvestigationEvent.changeset(%{
        investigation_id: investigation.id,
        event_type: "started",
        event_data: %{
          previous_status: "pending",
          new_status: "in_progress"
        },
        created_by: user_id
      })
      |> Repo.insert()
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "investigation_events" do
    belongs_to :investigation, Prismatic.OSINT.Investigation

    field :event_type, :string
    field :event_data, :map, default: %{}
    field :created_by, :binary_id

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @doc """
  Changeset for creating investigation events.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(event, attrs) do
    event
    |> cast(attrs, [:investigation_id, :event_type, :event_data, :created_by])
    |> validate_required([:investigation_id, :event_type])
    |> foreign_key_constraint(:investigation_id)
  end
end
