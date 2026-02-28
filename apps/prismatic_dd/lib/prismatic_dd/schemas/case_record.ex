defmodule PrismaticDd.Schemas.CaseRecord do
  @moduledoc """
  Ecto schema for Due Diligence cases.

  Migrating from file-based storage (ETS + JSON) to PostgreSQL
  for proper persistence, ACID transactions, and relational integrity.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :string, autogenerate: false}
  @foreign_key_type :string

  schema "dd_cases" do
    field :name, :string
    field :description, :string
    field :status, Ecto.Enum, values: [:draft, :active, :review, :closed, :archived]
    field :risk_level, Ecto.Enum, values: [:unknown, :low, :medium, :high, :critical]
    field :entity_ids, {:array, :string}, default: []
    field :tags, {:array, :string}, default: []
    field :notes, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating/updating cases.
  """
  def changeset(case_record, attrs) do
    case_record
    |> cast(attrs, [:id, :name, :description, :status, :risk_level, :entity_ids, :tags, :notes, :metadata])
    |> validate_required([:id, :name])
    |> validate_inclusion(:status, [:draft, :active, :review, :closed, :archived])
    |> validate_inclusion(:risk_level, [:unknown, :low, :medium, :high, :critical])
    |> validate_length(:name, min: 1, max: 255)
    |> unique_constraint(:id, name: :dd_cases_pkey)
  end
end
