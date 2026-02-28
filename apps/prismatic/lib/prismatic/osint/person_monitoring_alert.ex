defmodule Prismatic.OSINT.PersonMonitoringAlert do
  @moduledoc """
  Ecto schema for monitoring alerts on person profiles.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_monitoring_alerts" do
    belongs_to :person, Prismatic.OSINT.PersonProfile

    field :alert_type, :string
    field :alert_severity, :string, default: "info"
    field :alert_title, :string
    field :alert_message, :string
    field :trigger_source, :string
    field :trigger_data, :map
    field :related_event_id, :binary_id
    field :related_evidence_id, :binary_id
    field :status, :string, default: "new"
    field :assigned_to, :binary_id
    field :triggered_at, :utc_datetime
    field :viewed_at, :utc_datetime
    field :resolved_at, :utc_datetime
    field :actions_taken, {:array, :string}, default: []
    field :resolution_notes, :string

    timestamps(type: :utc_datetime)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(alert, attrs) do
    alert
    |> cast(attrs, [
      :person_id,
      :alert_type,
      :alert_severity,
      :alert_title,
      :alert_message,
      :trigger_source,
      :trigger_data,
      :related_event_id,
      :related_evidence_id,
      :status,
      :assigned_to,
      :triggered_at,
      :viewed_at,
      :resolved_at,
      :actions_taken,
      :resolution_notes
    ])
    |> validate_required([:person_id, :alert_type, :alert_title, :alert_message])
    |> foreign_key_constraint(:person_id)
  end
end
