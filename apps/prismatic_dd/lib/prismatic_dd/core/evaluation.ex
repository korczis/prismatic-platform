defmodule PrismaticDd.Core.Evaluation do
  @moduledoc """
  Schema for the quantified assessment of a single hypothesis.

  Each hypothesis receives exactly one evaluation containing explicit
  confidence, uncertainty, and risk scores. The evaluation trace
  preserves the full breakdown of how scores were computed.

  ## Scoring Model

  All scores are bounded [0.0, 1.0]:

  - `confidence_score` - How likely this hypothesis is correct
  - `uncertainty_score` - How much information is missing or ambiguous
  - `risk_score` - Severity of downside if this hypothesis is wrong
  - `novelty_score` - How unusual this scenario is (optional)

  ## Trace

  `evaluation_trace` stores the complete scoring breakdown as a map:

      %{
        "support_weight" => 0.7,
        "contradiction_penalty" => 0.1,
        "missing_data_penalty" => 0.15,
        "calibration_adjustment" => 0.02,
        "components" => %{...}
      }
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "decision_core_evaluations" do
    field :confidence_score, :float
    field :uncertainty_score, :float
    field :risk_score, :float
    field :novelty_score, :float
    field :missing_data, {:array, :string}, default: []
    field :risk_factors, {:array, :string}, default: []
    field :evaluator_version, :string
    field :evaluation_trace, :map, default: %{}

    belongs_to :hypothesis, PrismaticDd.Core.Hypothesis

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(hypothesis_id confidence_score uncertainty_score risk_score evaluator_version)a
  @optional_fields ~w(novelty_score missing_data risk_factors evaluation_trace)a

  @doc """
  Changeset for creating or updating an evaluation.

  ## Examples

      iex> changeset(%Evaluation{}, %{hypothesis_id: id, confidence_score: 0.8, uncertainty_score: 0.2, risk_score: 0.3, evaluator_version: "1.0.0"})
      %Ecto.Changeset{}

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = evaluation, attrs) do
    evaluation
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:uncertainty_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:risk_score, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_optional_score(:novelty_score)
    |> foreign_key_constraint(:hypothesis_id)
  end

  defp validate_optional_score(changeset, field) do
    case get_change(changeset, field) do
      nil -> changeset
      _val -> validate_number(changeset, field, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    end
  end
end
