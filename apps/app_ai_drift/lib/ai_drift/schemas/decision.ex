defmodule AppAiDrift.Schemas.Decision do
  @moduledoc """
  Schema for persisted AI decisions.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ai_drift_decisions" do
    field(:decision_id, :string)
    field(:request_id, :binary_id)
    field(:model_id, :string)
    field(:system_id, :string)
    field(:tenant_id, :string)
    field(:decision_type, :string)
    field(:confidence_score, :float)
    field(:risk_level, :string)
    field(:compliance_status, :string)
    field(:metadata, :map, default: %{})
    field(:narrative, :string)
    field(:audit_trail, {:array, :map}, default: [])
    field(:recorded_at, :utc_datetime_usec)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(decision_id request_id model_id decision_type confidence_score risk_level recorded_at)a
  @optional_fields ~w(system_id tenant_id compliance_status metadata narrative audit_trail)a
  @risk_levels ~w(critical high medium low negligible)

  @doc """
  Creates a changeset for a decision.
  """
  def changeset(decision, attrs) do
    decision
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:risk_level, @risk_levels)
    |> validate_number(:confidence_score,
      greater_than_or_equal_to: 0.0,
      less_than_or_equal_to: 1.0
    )
    |> unique_constraint(:decision_id)
  end

  @doc """
  Adds an audit entry to the decision.
  """
  def add_audit_entry(decision, entry) do
    audit_entry = Map.merge(entry, %{timestamp: DateTime.utc_now()})

    decision
    |> change(%{
      audit_trail: decision.audit_trail ++ [audit_entry]
    })
  end
end
