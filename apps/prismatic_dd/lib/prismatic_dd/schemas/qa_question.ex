defmodule PrismaticDd.Schemas.QAQuestion do
  @moduledoc """
  Ecto schema for buyer Q&A questions in seller-side DD.

  Represents incoming questions from the buyer side that need
  internal processing, draft answer generation, and explicit
  approval before any response.

  ## Status Lifecycle

  - `new` - Question received, not yet assigned
  - `in_progress` - Being worked on internally
  - `draft_ready` - Draft answer available for review
  - `under_review` - Draft under internal review
  - `approved` - Answer approved for sending
  - `sent` - Answer delivered to buyer
  - `closed` - Question resolved

  ## Priority

  - `low` - Standard processing
  - `medium` - Normal priority
  - `high` - Expedited processing
  - `critical` - Immediate attention required
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @statuses ~w(new in_progress draft_ready under_review approved sent closed)
  @priorities ~w(low medium high critical)
  @sources ~w(buyer_portal email manual import)

  schema "dd_qa_questions" do
    field(:question_number, :integer)
    field(:question_text, :string)
    field(:category, :string)
    field(:priority, :string, default: "medium")
    field(:source, :string, default: "manual")
    field(:assigned_to, :string)
    field(:status, :string, default: "new")
    field(:due_date, :date)
    field(:related_document_ids, {:array, Ecto.UUID}, default: [])
    field(:metadata, :map, default: %{})

    belongs_to(:deal, PrismaticDd.Schemas.Deal)
    has_many(:answer_drafts, PrismaticDd.Schemas.QAAnswerDraft, foreign_key: :question_id)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(question_text category deal_id)a
  @optional_fields ~w(question_number priority source assigned_to status due_date
                       related_document_ids metadata)a

  @doc """
  Changeset for creating/updating Q&A questions.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(question, attrs) do
    question
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:priority, @priorities)
    |> validate_inclusion(:source, @sources)
    |> validate_inclusion(:category, PrismaticDd.Schemas.DataroomDocument.categories())
    |> validate_length(:question_text, min: 1, max: 10_000)
    |> foreign_key_constraint(:deal_id)
  end

  @doc """
  Returns valid question statuses.
  """
  @spec statuses() :: [String.t()]
  def statuses, do: @statuses

  @doc """
  Returns valid question priorities.
  """
  @spec priorities() :: [String.t()]
  def priorities, do: @priorities

  @doc """
  Returns whether the question needs attention (not yet approved/sent/closed).

  ## Examples

      iex> PrismaticDd.Schemas.QAQuestion.needs_attention?(%PrismaticDd.Schemas.QAQuestion{status: "new"})
      true

      iex> PrismaticDd.Schemas.QAQuestion.needs_attention?(%PrismaticDd.Schemas.QAQuestion{status: "sent"})
      false

  """
  @spec needs_attention?(t()) :: boolean()
  def needs_attention?(%__MODULE__{status: status}) do
    status in ~w(new in_progress draft_ready under_review)
  end
end
