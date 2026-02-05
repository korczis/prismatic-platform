defmodule AiDrift.Alerting.Alert do
  @moduledoc """
  Alert schema for drift detection system
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ai_drift_alerts" do
    field(:detection_id, :binary_id)
    field(:risk_score_id, :binary_id)
    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:alert_type, :string)
    field(:severity, :string)
    field(:title, :string)
    field(:message, :string)
    field(:status, :string, default: "open")
    field(:assigned_to, :string)
    field(:resolved_by, :string)
    field(:resolved_at, :utc_datetime_usec)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:system_id, :tenant_id, :alert_type, :severity, :title, :message]
  @optional_fields [
    :detection_id,
    :risk_score_id,
    :status,
    :assigned_to,
    :resolved_by,
    :resolved_at,
    :metadata
  ]

  @alert_types ~w(drift_detected anomaly_detected model_degradation threshold_exceeded pattern_change)
  @severities ~w(low medium high critical)
  @statuses ~w(open acknowledged resolved closed)

  @doc false
  def changeset(alert, attrs) do
    alert
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:alert_type, @alert_types)
    |> validate_inclusion(:severity, @severities)
    |> validate_inclusion(:status, @statuses)
    |> validate_length(:title, max: 255)
    |> validate_length(:message, min: 1)
  end
end
