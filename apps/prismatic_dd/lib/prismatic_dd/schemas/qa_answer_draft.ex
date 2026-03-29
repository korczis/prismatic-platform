defmodule PrismaticDd.Schemas.QAAnswerDraft do
  @moduledoc """
  Ecto schema for Q&A answer drafts in seller-side DD.

  Each question can have multiple draft versions. Drafts go through
  an explicit approval workflow before anything is sendable.

  ## Approval Status

  - `draft` - Initial draft, being composed
  - `under_review` - Submitted for internal review
  - `approved` - Reviewed and approved for sending
  - `rejected` - Rejected, needs revision
  - `revision_requested` - Specific changes requested

  ## Key Fields

  - `answer_text` - The proposed answer
  - `evidence_references` - List of document references supporting the answer
  - `risk_notes` - Internal risk assessment notes
  - `disclosure_warnings` - Flags for potential implicit disclosures
  - `verification_notes` - Items to verify before sending
  - `recommended_reviewer` - Suggested internal reviewer

  Human-in-the-loop is absolute: no draft becomes sendable without
  explicit approval.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @approval_statuses ~w(draft under_review approved rejected revision_requested)

  schema "dd_qa_answer_drafts" do
    field(:version, :integer, default: 1)
    field(:answer_text, :string)
    field(:evidence_references, {:array, :map}, default: [])
    field(:risk_notes, :string)
    field(:disclosure_warnings, {:array, :string}, default: [])
    field(:verification_notes, :string)
    field(:recommended_reviewer, :string)
    field(:approval_status, :string, default: "draft")
    field(:approved_by, :string)
    field(:approved_at, :utc_datetime_usec)
    field(:rejection_reason, :string)
    field(:metadata, :map, default: %{})

    belongs_to(:question, PrismaticDd.Schemas.QAQuestion)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(answer_text question_id)a
  @optional_fields ~w(version evidence_references risk_notes disclosure_warnings
                       verification_notes recommended_reviewer approval_status
                       approved_by approved_at rejection_reason metadata)a

  @doc """
  Changeset for creating/updating answer drafts.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(draft, attrs) do
    draft
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:approval_status, @approval_statuses)
    |> validate_length(:answer_text, min: 1, max: 50_000)
    |> validate_number(:version, greater_than: 0)
    |> foreign_key_constraint(:question_id)
    |> validate_approval_consistency()
  end

  @doc """
  Returns valid approval statuses.
  """
  @spec approval_statuses() :: [String.t()]
  def approval_statuses, do: @approval_statuses

  @doc """
  Returns whether the draft is in a terminal approved state.

  ## Examples

      iex> PrismaticDd.Schemas.QAAnswerDraft.approved?(%PrismaticDd.Schemas.QAAnswerDraft{approval_status: "approved"})
      true

      iex> PrismaticDd.Schemas.QAAnswerDraft.approved?(%PrismaticDd.Schemas.QAAnswerDraft{approval_status: "draft"})
      false

  """
  @spec approved?(t()) :: boolean()
  def approved?(%__MODULE__{approval_status: "approved"}), do: true
  def approved?(%__MODULE__{}), do: false

  @doc """
  Valid approval state transitions.

  ## Examples

      iex> PrismaticDd.Schemas.QAAnswerDraft.valid_transition?("draft", "under_review")
      true

      iex> PrismaticDd.Schemas.QAAnswerDraft.valid_transition?("draft", "approved")
      false

  """
  @spec valid_transition?(String.t(), String.t()) :: boolean()
  def valid_transition?(from, to) do
    transitions = %{
      "draft" => ~w(under_review),
      "under_review" => ~w(approved rejected revision_requested),
      "rejected" => ~w(draft),
      "revision_requested" => ~w(draft),
      "approved" => []
    }

    to in Map.get(transitions, from, [])
  end

  defp validate_approval_consistency(changeset) do
    status = get_field(changeset, :approval_status)
    approved_by = get_field(changeset, :approved_by)

    if status == "approved" && (is_nil(approved_by) || approved_by == "") do
      add_error(changeset, :approved_by, "is required when approval_status is approved")
    else
      changeset
    end
  end
end
