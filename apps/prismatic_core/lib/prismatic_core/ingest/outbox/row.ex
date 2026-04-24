defmodule PrismaticCore.Ingest.Outbox.Row do
  @moduledoc """
  Ecto schema for the `ingest_outbox` table.

  This mirrors the migration at `apps/prismatic/priv/repo/migrations/
  20260424210636_create_ingest_outbox.exs`. The schema lives in `prismatic_core`
  (not in `prismatic`) so it can be inserted from any umbrella app without
  crossing the circular-dep line.

  See `docs/executive/CONSISTENCY_MODEL.md` §3 for field semantics.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: pos_integer() | nil,
          envelope_id: binary(),
          envelope: map(),
          kind: binary(),
          domain: binary(),
          correlation_id: binary() | nil,
          schema_version: pos_integer(),
          inserted_at: DateTime.t() | nil,
          dispatched_at: DateTime.t() | nil,
          retry_count: non_neg_integer(),
          last_error: binary() | nil,
          last_attempt_at: DateTime.t() | nil,
          handler_results: map() | nil
        }

  # BIGSERIAL id — set by Postgres.
  @primary_key {:id, :id, autogenerate: true}

  # Explicit false: we do NOT use Ecto's default `timestamps()` here because
  # `inserted_at` must be set by Postgres (DEFAULT NOW()) so ordering reflects
  # commit time, and there is no `updated_at` — outbox rows are append + one
  # eventual dispatched_at update.
  schema "ingest_outbox" do
    field :envelope_id, :string
    field :envelope, :map
    field :kind, :string
    field :domain, :string
    field :correlation_id, :string
    field :schema_version, :integer, default: 1
    field :inserted_at, :utc_datetime_usec
    field :dispatched_at, :utc_datetime_usec
    field :retry_count, :integer, default: 0
    field :last_error, :string
    field :last_attempt_at, :utc_datetime_usec
    field :handler_results, :map
  end

  @required_on_insert ~w(envelope_id envelope kind domain schema_version)a
  @optional_on_insert ~w(correlation_id)a

  @doc """
  Build an insert changeset for a new outbox row.

  `inserted_at`, `dispatched_at`, `retry_count`, `last_error`, `last_attempt_at`,
  and `handler_results` are set by the database or the Dispatcher, never by
  the caller.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(row, attrs) do
    row
    |> cast(attrs, @required_on_insert ++ @optional_on_insert)
    |> validate_required(@required_on_insert)
    |> validate_inclusion(:kind, ~w(event action outcome))
    |> validate_number(:schema_version, greater_than_or_equal_to: 1)
    |> unique_constraint(:envelope_id, name: :ingest_outbox_envelope_id_uq)
  end
end
