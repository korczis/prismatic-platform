defmodule AppAiDrift.Core.RiskScore do
  @moduledoc """
  Ecto schema for AI drift risk scores.

  Risk scores represent multi-dimensional assessments of drift severity
  and potential business impact.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ai_drift_risk_scores" do
    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:score, :float)
    field(:severity, :string)
    field(:components, :map)
    field(:recommendations, {:array, :string}, default: [])
    field(:calculated_at, :utc_datetime_usec)
    field(:metadata, :map, default: %{})

    belongs_to(:detection, AppAiDrift.Core.DriftDetection)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields [:system_id, :tenant_id, :score, :severity, :components, :calculated_at]
  @optional_fields [:detection_id, :recommendations, :metadata]
  @severity_levels ["critical", "high", "medium", "low", "negligible"]

  @doc """
  Creates a changeset for risk score validation.
  """
  def changeset(risk_score, attrs) do
    risk_score
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_inclusion(:severity, @severity_levels)
    |> validate_components()
  end

  defp validate_components(changeset) do
    validate_change(changeset, :components, fn :components, components ->
      required_keys = ["drift_magnitude", "confidence_impact"]

      missing_keys = required_keys -- Map.keys(components)

      if Enum.empty?(missing_keys) do
        []
      else
        [{:components, "must contain at least keys: #{Enum.join(missing_keys, ", ")}"}]
      end
    end)
  end
end
