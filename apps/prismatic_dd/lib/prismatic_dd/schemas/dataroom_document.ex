defmodule PrismaticDd.Schemas.DataroomDocument do
  @moduledoc """
  Ecto schema for dataroom documents in seller-side DD.

  Tracks document lifecycle from missing through approved, with
  category-based organization, versioning, and responsibility assignment.

  ## Status Lifecycle

  - `missing` - Required but not yet provided
  - `requested` - Explicitly requested from responsible party
  - `in_progress` - Being prepared
  - `uploaded` - Document uploaded, awaiting review
  - `under_review` - Internal review in progress
  - `approved` - Reviewed and approved for dataroom
  - `expired` - Document outdated, needs refresh

  ## Categories

  Standard M&A dataroom categories: legal, financial, tax, technical,
  hr, commercial, compliance, corporate.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @categories ~w(legal financial tax technical hr commercial compliance corporate)
  @statuses ~w(missing requested in_progress uploaded under_review approved expired)

  schema "dd_dataroom_documents" do
    field(:title, :string)
    field(:title_local, :string)
    field(:category, :string)
    field(:subcategory, :string)
    field(:status, :string, default: "missing")
    field(:responsible_person, :string)
    field(:deadline, :date)
    field(:version, :integer, default: 1)
    field(:tags, {:array, :string}, default: [])
    field(:notes, :string)
    field(:file_reference, :string)
    field(:content_hash, :string)
    field(:risk_flags, {:array, :string}, default: [])
    field(:metadata, :map, default: %{})

    belongs_to(:deal, PrismaticDd.Schemas.Deal)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(title category deal_id)a
  @optional_fields ~w(title_local subcategory status responsible_person deadline version
                       tags notes file_reference content_hash risk_flags metadata)a

  @doc """
  Changeset for creating/updating dataroom documents.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(document, attrs) do
    document
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:category, @categories)
    |> validate_inclusion(:status, @statuses)
    |> validate_length(:title, min: 1, max: 500)
    |> validate_number(:version, greater_than: 0)
    |> foreign_key_constraint(:deal_id)
  end

  @doc """
  Returns valid document categories.
  """
  @spec categories() :: [String.t()]
  def categories, do: @categories

  @doc """
  Returns valid document statuses.
  """
  @spec statuses() :: [String.t()]
  def statuses, do: @statuses

  @doc """
  Returns whether the document is considered complete (uploaded or approved).

  ## Examples

      iex> PrismaticDd.Schemas.DataroomDocument.complete?(%PrismaticDd.Schemas.DataroomDocument{status: "approved"})
      true

      iex> PrismaticDd.Schemas.DataroomDocument.complete?(%PrismaticDd.Schemas.DataroomDocument{status: "missing"})
      false

  """
  @spec complete?(t()) :: boolean()
  def complete?(%__MODULE__{status: status}) do
    status in ~w(uploaded under_review approved)
  end
end
