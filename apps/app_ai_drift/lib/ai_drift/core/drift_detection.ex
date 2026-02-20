defmodule AppAiDrift.Core.DriftDetection do
  @moduledoc """
  Ecto schema for drift detection records.

  Stores detected drift events with confidence levels, metrics,
  and acknowledgment tracking.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ai_drift_detections" do
    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:drift_type, :string)
    field(:confidence, :float)
    field(:severity, :string)
    field(:detected_at, :utc_datetime_usec)
    field(:baseline_version, :string)
    field(:metrics, :map)
    field(:features, :map)
    field(:acknowledged, :boolean, default: false)
    field(:acknowledged_by, :string)
    field(:acknowledged_at, :utc_datetime_usec)
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [
    :system_id,
    :tenant_id,
    :drift_type,
    :confidence,
    :severity,
    :detected_at,
    :metrics
  ]

  @optional_fields [
    :baseline_version,
    :features,
    :acknowledged,
    :acknowledged_by,
    :acknowledged_at,
    :metadata
  ]

  @severity_levels [:critical, :high, :medium, :low, :negligible]
  @doc false
  def changeset(drift_detection, attrs) do
    drift_detection
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_inclusion(:severity, Enum.map(@severity_levels, &to_string/1))
    |> validate_drift_type()
    |> validate_acknowledgment()
  end

  defp validate_drift_type(changeset) do
    case get_change(changeset, :drift_type) do
      nil -> changeset
      value when is_binary(value) and byte_size(value) > 0 -> changeset
      _ -> add_error(changeset, :drift_type, "must be a non-empty string")
    end
  end

  defp validate_acknowledgment(changeset) do
    case get_change(changeset, :acknowledged) do
      true ->
        changeset
        |> validate_required([:acknowledged_by, :acknowledged_at])

      _ ->
        changeset
    end
  end

  @doc """
  Converts severity string to atom.
  """
  def severity_to_atom("critical"), do: :critical
  def severity_to_atom("high"), do: :high
  def severity_to_atom("medium"), do: :medium
  def severity_to_atom("low"), do: :low
  def severity_to_atom("negligible"), do: :negligible
  def severity_to_atom(_), do: :unknown

  @doc """
  Calculates severity from confidence score.
  """
  def calculate_severity(confidence) when confidence >= 0.9, do: :critical
  def calculate_severity(confidence) when confidence >= 0.7, do: :high
  def calculate_severity(confidence) when confidence >= 0.5, do: :medium
  def calculate_severity(confidence) when confidence >= 0.3, do: :low
  def calculate_severity(_), do: :negligible
end
