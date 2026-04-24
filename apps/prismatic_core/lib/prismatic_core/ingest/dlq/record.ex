defmodule PrismaticCore.Ingest.Dlq.Record do
  @moduledoc """
  Ecto schema for the `ingest_outbox_dlq` table.

  Mirrors `apps/prismatic/priv/repo/migrations/
  20260424214739_create_ingest_outbox_dlq.exs`. Lives in `prismatic_core`
  (not `prismatic`) so it can be read/written by cross-cutting dispatcher
  logic without introducing a circular dep.

  See `docs/executive/CONSISTENCY_MODEL.md` §5.5 for DLQ semantics.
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
          original_inserted_at: DateTime.t(),
          original_retry_count: non_neg_integer(),
          original_outbox_id: pos_integer(),
          dlq_reason: binary(),
          moved_to_dlq_at: DateTime.t() | nil,
          abandoned_at: DateTime.t() | nil,
          abandon_reason: binary() | nil,
          abandon_actor: binary() | nil,
          handler_results: map() | nil
        }

  @primary_key {:id, :id, autogenerate: true}

  schema "ingest_outbox_dlq" do
    field :envelope_id, :string
    field :envelope, :map
    field :kind, :string
    field :domain, :string
    field :correlation_id, :string
    field :schema_version, :integer, default: 1
    field :original_inserted_at, :utc_datetime_usec
    field :original_retry_count, :integer
    field :original_outbox_id, :integer
    field :dlq_reason, :string
    field :moved_to_dlq_at, :utc_datetime_usec
    field :abandoned_at, :utc_datetime_usec
    field :abandon_reason, :string
    field :abandon_actor, :string
    field :handler_results, :map
  end

  @required ~w(
    envelope_id envelope kind domain schema_version
    original_inserted_at original_retry_count
    original_outbox_id dlq_reason
  )a

  @optional ~w(correlation_id handler_results)a

  @doc """
  Insert changeset — called by `Dlq.move_to_dlq/3` when the Dispatcher has
  exhausted retries on an outbox row.
  """
  @spec insert_changeset(t(), map()) :: Ecto.Changeset.t()
  def insert_changeset(record, attrs) do
    record
    |> cast(attrs, @required ++ @optional)
    |> validate_required(@required)
    |> validate_inclusion(:kind, ~w(event action outcome))
    |> validate_number(:schema_version, greater_than_or_equal_to: 1)
    |> validate_number(:original_retry_count, greater_than_or_equal_to: 0)
    |> unique_constraint(:envelope_id, name: :ingest_outbox_dlq_envelope_id_uq)
  end

  @doc """
  Abandon changeset — called by `Dlq.abandon/4` when an operator declares
  the envelope permanently unrecoverable.
  """
  @spec abandon_changeset(t(), map()) :: Ecto.Changeset.t()
  def abandon_changeset(record, attrs) do
    record
    |> cast(attrs, ~w(abandoned_at abandon_reason abandon_actor)a)
    |> validate_required(~w(abandoned_at abandon_reason abandon_actor)a)
  end
end
