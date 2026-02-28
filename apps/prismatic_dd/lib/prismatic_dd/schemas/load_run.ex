defmodule PrismaticDd.Schemas.LoadRun do
  @moduledoc """
  Tracks each fetch/load cycle for audit trail and diff detection.

  Each run records which source group was processed, the phase
  (fetch, load, or full pipeline), timing, and aggregate statistics.

  ## Lifecycle

      pending -> running -> completed | failed | cancelled

  ## Stats Format

      %{
        "total" => 100,
        "new" => 15,
        "updated" => 3,
        "unchanged" => 80,
        "failed" => 2,
        "relationships_created" => 45
      }
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @statuses ~w(pending running completed failed cancelled)
  @phases ~w(fetch load full)

  schema "dd_load_runs" do
    field :source_group, :string
    field :phase, :string, default: "full"
    field :status, :string, default: "pending"
    field :fetch_version, :integer, default: 1
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :stats, :map, default: %{}
    field :error, :string

    has_many :fetch_records, PrismaticDd.Schemas.FetchRecord

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(source_group)a
  @optional_fields ~w(phase status fetch_version started_at completed_at stats error)a

  @doc """
  Changeset for creating/updating load runs.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:phase, @phases)
    |> validate_inclusion(:source_group, PrismaticDd.Schemas.EntityRecord.source_groups())
  end

  @doc """
  Returns the next fetch version for a given source group.
  """
  @spec next_fetch_version(Ecto.Repo.t(), String.t()) :: integer()
  def next_fetch_version(repo, source_group) do
    import Ecto.Query

    query =
      from(r in __MODULE__,
        where: r.source_group == ^source_group,
        select: max(r.fetch_version)
      )

    case repo.one(query) do
      nil -> 1
      version -> version + 1
    end
  end
end
