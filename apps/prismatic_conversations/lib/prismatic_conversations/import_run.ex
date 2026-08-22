defmodule PrismaticConversations.ImportRun do
  @moduledoc """
  Tracks a single execution of the import pipeline against a `Source`.

  Mirrors `PrismaticDd.Schemas.LoadRun`: one row per pipeline execution,
  carrying per-run counters and a status lifecycle. This is the audit trail
  for "what happened when I imported this archive" and the anchor every
  canonical/derived record's provenance chain points back to.

  ## Lifecycle

      pending -> running -> completed | partial | failed

  - `pending`: created, not yet started
  - `running`: pipeline in progress
  - `completed`: all stages finished with no rejected records
  - `partial`: finished, but some records were quarantined/rejected
  - `failed`: aborted before completion (crash, invalid archive, etc.)

  ## Stats shape

      %{
        "conversations_seen" => 4821,
        "conversations_new" => 123,
        "conversations_updated" => 17,
        "conversations_unchanged" => 4681,
        "messages_seen" => 91382,
        "messages_new" => 2184,
        "attachments_seen" => 317,
        "warnings" => 4,
        "rejected" => 0
      }
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @statuses ~w(pending running completed partial failed)

  schema "conversations_import_runs" do
    field(:status, :string, default: "pending")
    field(:source_hash, :string)
    field(:parser_version, :string)
    field(:schema_version, :string)
    field(:dry_run, :boolean, default: false)
    field(:started_at, :utc_datetime_usec)
    field(:completed_at, :utc_datetime_usec)
    field(:stats, :map, default: %{})
    field(:error, :string)

    belongs_to(:source, PrismaticConversations.Source)

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(source_id)a
  @optional_fields ~w(status source_hash parser_version schema_version dry_run
                       started_at completed_at stats error)a

  @doc """
  Changeset for creating/updating an import run.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(run, attrs) do
    run
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, @statuses)
    |> foreign_key_constraint(:source_id)
  end

  @doc "Valid `status` values."
  @spec statuses() :: [String.t()]
  def statuses, do: @statuses
end
