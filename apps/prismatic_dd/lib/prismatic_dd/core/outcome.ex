defmodule PrismaticDd.Core.Outcome do
  @moduledoc """
  Schema for a real-world outcome attached to a decision.

  Outcomes are recorded after a decision has been executed or validated
  in practice. They capture the observed result and a success score
  that enables calibration of the decision engine over time.

  ## Fields

  - `decision_id` - Reference to the decision this outcome validates
  - `outcome_label` - Short label: "success", "failure", "partial", "inconclusive"
  - `outcome_value` - Optional free-text description of the outcome
  - `success_score` - Quantified success [0.0, 1.0] (required)
  - `observed_facts` - List of observed facts that determined the outcome
  - `notes` - Free-text notes about the outcome
  - `measured_at` - When the outcome was observed
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_labels ~w(success failure partial inconclusive)

  schema "decision_core_outcomes" do
    field :outcome_label, :string
    field :outcome_value, :string
    field :success_score, :float
    field :observed_facts, {:array, :string}, default: []
    field :notes, :string
    field :measured_at, :utc_datetime_usec

    belongs_to :decision, PrismaticDd.Core.Decision

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(decision_id outcome_label success_score measured_at)a
  @optional_fields ~w(outcome_value observed_facts notes)a

  @doc """
  Changeset for creating an outcome record.

  ## Examples

      iex> changeset(%Outcome{}, %{decision_id: did, outcome_label: "success", success_score: 0.9, measured_at: DateTime.utc_now()})
      %Ecto.Changeset{}

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = outcome, attrs) do
    outcome
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:outcome_label, @valid_labels)
    |> validate_number(:success_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> foreign_key_constraint(:decision_id)
    |> unique_constraint(:decision_id, name: :decision_core_outcomes_decision_unique)
  end
end
