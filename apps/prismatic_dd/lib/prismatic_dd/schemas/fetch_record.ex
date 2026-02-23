defmodule PrismaticDd.Schemas.FetchRecord do
  @moduledoc """
  Ecto schema for raw fetched data from OSINT sources.

  This is the output of the Client (fetcher) phase. Each record contains
  the raw data exactly as received from the OSINT adapter, before any
  normalization. The Loader phase reads pending fetch records and
  normalizes them into entities and relationships.

  ## Lifecycle

      pending -> loaded | failed | skipped

  - `pending`: Fetched but not yet processed by Loader
  - `loaded`: Successfully normalized into entities
  - `failed`: Normalization failed (see error in metadata)
  - `skipped`: Skipped because content_hash matches existing entity (no changes)
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @statuses ~w(pending loaded failed skipped)

  schema "dd_fetch_records" do
    field :source_group, :string
    field :source_adapter, :string
    field :source_id, :string
    field :raw_data, :map, default: %{}
    field :content_hash, :string
    field :fetch_version, :integer, default: 1
    field :fetched_at, :utc_datetime_usec
    field :status, :string, default: "pending"

    belongs_to :load_run, PrismaticDd.Schemas.LoadRun

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(source_group source_adapter source_id raw_data content_hash fetched_at)a
  @optional_fields ~w(fetch_version status load_run_id)a

  @doc """
  Changeset for creating/updating fetch records.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:source_group, PrismaticDd.Schemas.EntityRecord.source_groups())
    |> unique_constraint([:source_group, :source_id, :fetch_version],
      name: :dd_fetch_records_source_version_idx
    )
  end

  @doc """
  Computes content hash from raw data.
  """
  @spec compute_hash(map()) :: String.t()
  def compute_hash(raw_data) when is_map(raw_data) do
    raw_data
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end
end
