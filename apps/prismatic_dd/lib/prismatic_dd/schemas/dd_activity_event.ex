defmodule PrismaticDd.Schemas.DdActivityEvent do
  @moduledoc """
  Ecto schema for dataroom activity events (audit trail).

  Immutable event log for all significant actions within a deal's
  dataroom workflow. Supports querying by deal, entity type, event
  type, and actor.

  ## Event Types

  - `deal_created`, `deal_phase_changed`, `deal_status_changed`
  - `document_registered`, `document_updated`, `document_status_changed`
  - `question_received`, `question_assigned`, `question_status_changed`
  - `draft_created`, `draft_updated`, `draft_submitted_for_review`
  - `draft_approved`, `draft_rejected`, `draft_revision_requested`
  - `system_alert`, `risk_flag_added`, `risk_flag_resolved`
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @event_types ~w(
    deal_created deal_phase_changed deal_status_changed
    document_registered document_updated document_status_changed
    question_received question_assigned question_status_changed
    draft_created draft_updated draft_submitted_for_review
    draft_approved draft_rejected draft_revision_requested
    system_alert risk_flag_added risk_flag_resolved
  )

  @entity_types ~w(deal document question answer_draft system)

  schema "dd_activity_events" do
    field(:event_type, :string)
    field(:entity_type, :string)
    field(:entity_id, Ecto.UUID)
    field(:actor, :string)
    field(:details, :map, default: %{})

    belongs_to(:deal, PrismaticDd.Schemas.Deal)

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @required_fields ~w(event_type entity_type deal_id)a
  @optional_fields ~w(entity_id actor details)a

  @doc """
  Changeset for creating activity events. Events are immutable once created.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(event, attrs) do
    event
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:event_type, @event_types)
    |> validate_inclusion(:entity_type, @entity_types)
    |> foreign_key_constraint(:deal_id)
  end

  @doc """
  Returns valid event types.
  """
  @spec event_types() :: [String.t()]
  def event_types, do: @event_types

  @doc """
  Returns valid entity types.
  """
  @spec entity_types() :: [String.t()]
  def entity_types, do: @entity_types
end
