# KNOW:INTERNAL - Internal infrastructure schema
defmodule Prismatic.ErrorIntelligence.Remediation do
  @moduledoc """
  Ecto schema for error remediation actions.

  Tracks remediation attempts (both automatic and manual) for error incidents,
  including the action taken, result, and operator who initiated it.

  ## Remediation Types

  - `:auto` - Automatically executed safe fix
  - `:manual` - Operator-initiated action
  - `:suggestion` - Suggested but not yet executed

  ## Status

  - `:pending` - Queued for execution
  - `:success` - Remediation applied successfully
  - `:failed` - Remediation attempt failed
  - `:skipped` - Skipped (e.g., already resolved)
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  schema "error_intelligence_remediations" do
    field :action, :string
    field :action_type, Ecto.Enum, values: [:auto, :manual, :suggestion]
    field :status, Ecto.Enum, values: [:pending, :success, :failed, :skipped], default: :pending
    field :result, :string
    field :initiated_by, :string
    field :metadata, :map, default: %{}

    belongs_to :incident, Prismatic.ErrorIntelligence.Incident

    timestamps()
  end

  @required_fields ~w(action action_type incident_id)a
  @optional_fields ~w(status result initiated_by metadata)a

  @doc false
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(remediation, attrs) do
    remediation
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:action, max: 1024)
    |> validate_length(:result, max: 4096)
    |> foreign_key_constraint(:incident_id)
  end
end
