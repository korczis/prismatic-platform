defmodule Prismatic.Catch.Case do
  @moduledoc """
  Schema for investigation cases.

  A Case represents a digital due diligence investigation with:
  - Title and optional notes
  - Explicit consent tracking (required by policy)
  - Status lifecycle (open → closed → archived)
  - Evidence collection
  - Export manifests
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @statuses [:open, :closed, :archived]

  schema "catch_cases" do
    field :title, :string
    field :note, :string
    field :status, Ecto.Enum, values: @statuses, default: :open
    field :consent, :boolean, default: false
    field :consent_text, :string
    field :created_by, :binary_id

    has_many :evidences, Prismatic.Catch.Evidence
    has_many :manifests, Prismatic.Catch.Manifest

    timestamps()
  end

  @doc """
  Changeset for creating/updating cases.

  ## Required fields
  - title (min 3 chars)
  - consent (must be true - enforced by product policy)

  ## Optional fields
  - note
  - status
  - consent_text
  - created_by
  """
  @spec changeset(term(), term()) :: term()
  def changeset(case, attrs) do
    case
    |> cast(attrs, [:title, :note, :status, :consent, :consent_text, :created_by])
    |> validate_required([:title, :consent])
    |> validate_length(:title, min: 3, max: 255)
    |> validate_length(:note, max: 10_000)
    |> validate_inclusion(:status, @statuses)
    |> validate_consent()
  end

  defp validate_consent(changeset) do
    consent = get_field(changeset, :consent)

    if consent == false do
      add_error(changeset, :consent, "consent required by product policy - see Terms of Service")
    else
      changeset
    end
  end
end
