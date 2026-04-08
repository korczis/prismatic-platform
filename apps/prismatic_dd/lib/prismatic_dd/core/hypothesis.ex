defmodule PrismaticDd.Core.Hypothesis do
  @moduledoc """
  Schema for a competing hypothesis generated for a decision input.

  Each decision input produces multiple hypotheses representing different
  possible interpretations, routes, or answers. Hypotheses are ordered
  by `ordinal` and include explicit assumptions and signal tracking.

  ## Fields

  - `decision_input_id` - Reference to the parent decision input
  - `ordinal` - Position in the hypothesis set (1-indexed)
  - `claim` - The hypothesis statement (required)
  - `reasoning_summary` - Brief explanation of why this hypothesis is plausible
  - `assumptions` - List of assumptions underlying this hypothesis
  - `supporting_signals` - Evidence or signals that support this hypothesis
  - `contradictory_signals` - Evidence or signals that contradict this hypothesis
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "decision_core_hypotheses" do
    field :ordinal, :integer
    field :claim, :string
    field :reasoning_summary, :string
    field :assumptions, {:array, :string}, default: []
    field :supporting_signals, {:array, :string}, default: []
    field :contradictory_signals, {:array, :string}, default: []

    belongs_to :decision_input, PrismaticDd.Core.DecisionInput
    has_one :evaluation, PrismaticDd.Core.Evaluation

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(decision_input_id ordinal claim)a
  @optional_fields ~w(reasoning_summary assumptions supporting_signals contradictory_signals)a

  @doc """
  Changeset for creating or updating a hypothesis.

  ## Examples

      iex> changeset(%Hypothesis{}, %{decision_input_id: id, ordinal: 1, claim: "Option A is best"})
      %Ecto.Changeset{}

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = hypothesis, attrs) do
    hypothesis
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:ordinal, greater_than: 0)
    |> validate_length(:claim, min: 1)
    |> foreign_key_constraint(:decision_input_id)
    |> unique_constraint([:decision_input_id, :ordinal])
  end
end
