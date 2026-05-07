defmodule PrismaticDd.Schemas.DecisionCase do
  @moduledoc """
  Ecto schema for DD decision cases.

  A DecisionCase is the central unit of the decision engine. It wraps
  a due diligence investigation with structured decision-making:
  evidence collection, hypothesis competition, scoring, recommendation,
  and outcome tracking.

  ## Lifecycle

  open -> evidence_gathering -> scoring -> decided -> outcome_recorded -> closed

  ## Fields

  - `case_id` - Optional link to existing DD CaseRecord
  - `title` - Human-readable decision question
  - `subject_name` - Entity/company/target being evaluated
  - `subject_type` - Type of subject (company, person, asset, deal)
  - `status` - Current lifecycle stage
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticDd.Schemas.{EvidenceItem, HypothesisRecord, OutcomeRecord, Recommendation, ScoreCard}

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @statuses ~w(open evidence_gathering scoring decided outcome_recorded closed)
  @subject_types ~w(company person asset deal domain)

  schema "dd_decision_cases" do
    field :case_id, :string
    field :title, :string
    field :description, :string
    field :subject_name, :string
    field :subject_type, :string, default: "company"
    field :status, :string, default: "open"
    field :metadata, :map, default: %{}

    has_many :evidence_items, EvidenceItem
    has_many :hypotheses, HypothesisRecord
    has_many :score_cards, ScoreCard
    has_many :recommendations, Recommendation
    has_many :outcome_records, OutcomeRecord

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(title subject_name)a
  @optional_fields ~w(case_id description subject_type status metadata)a

  @doc """
  Changeset for creating or updating a decision case.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(decision_case, attrs) do
    decision_case
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:subject_type, @subject_types)
    |> validate_length(:title, min: 3, max: 500)
    |> validate_length(:subject_name, min: 1, max: 500)
  end

  @doc """
  Returns valid statuses.
  """
  @spec statuses() :: [String.t()]
  def statuses, do: @statuses

  @doc """
  Returns valid subject types.
  """
  @spec subject_types() :: [String.t()]
  def subject_types, do: @subject_types

  @doc """
  Checks if the case can transition to the given status.
  """
  @spec can_transition?(t(), String.t()) :: boolean()
  def can_transition?(%__MODULE__{status: current}, target) do
    transitions = %{
      "open" => ["evidence_gathering", "closed"],
      "evidence_gathering" => ["scoring", "open", "closed"],
      "scoring" => ["decided", "evidence_gathering", "closed"],
      "decided" => ["outcome_recorded", "closed"],
      "outcome_recorded" => ["closed"],
      "closed" => []
    }

    target in Map.get(transitions, current, [])
  end
end
