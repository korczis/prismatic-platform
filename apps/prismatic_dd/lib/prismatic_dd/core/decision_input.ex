defmodule PrismaticDd.Core.DecisionInput do
  @moduledoc """
  Schema for a submitted decision problem.

  Represents a structured request for decision evaluation. The input
  captures the problem statement, context, constraints, and any
  structured or unstructured data relevant to the decision.

  ## Fields

  - `title` - Brief description of the decision problem (required)
  - `problem_statement` - Full description of what needs to be decided (required)
  - `source_type` - Origin of the request: "manual", "api", "system" (default: "manual")
  - `context` - Additional context for the decision
  - `structured_data` - Machine-readable data relevant to the decision
  - `unstructured_data` - Free-text data (reports, descriptions, etc.)
  - `constraints` - Known constraints on the decision space
  - `submitted_by` - Identifier of the submitter
  - `status` - Lifecycle: "pending", "processing", "decided", "outcome_recorded"
  """

  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_statuses ~w(pending processing decided outcome_recorded)
  @valid_source_types ~w(manual api system)

  schema "decision_core_inputs" do
    field :source_type, :string, default: "manual"
    field :title, :string
    field :problem_statement, :string
    field :context, :string
    field :structured_data, :map, default: %{}
    field :unstructured_data, :string
    field :constraints, :map, default: %{}
    field :submitted_by, :string
    field :status, :string, default: "pending"

    has_many :hypotheses, PrismaticDd.Core.Hypothesis, foreign_key: :decision_input_id
    has_one :decision, PrismaticDd.Core.Decision, foreign_key: :decision_input_id

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(title problem_statement)a
  @optional_fields ~w(source_type context structured_data unstructured_data constraints submitted_by status)a

  @doc """
  Changeset for creating or updating a decision input.

  ## Examples

      iex> changeset(%DecisionInput{}, %{title: "Invest?", problem_statement: "Should we invest in X?"})
      %Ecto.Changeset{}

  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(%__MODULE__{} = input, attrs) do
    input
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_inclusion(:source_type, @valid_source_types)
    |> validate_length(:title, min: 1, max: 500)
    |> validate_length(:problem_statement, min: 1)
  end
end
