defmodule Prismatic.Repo.Migrations.CreateIngestOutboxDlq do
  @moduledoc """
  Phase 2D of the unified data triad — the dead-letter queue for envelopes
  whose fan-out exhausted `retry_count`.

  See `docs/executive/CONSISTENCY_MODEL.md` §5.5 for the DLQ design.

  ## Shape

  Mirrors the `ingest_outbox` schema (same envelope, same kind/domain/etc.)
  with four DLQ-specific columns added:

    * `original_outbox_id` — the `ingest_outbox.id` the row came from, for
      audit traceability.
    * `dlq_reason`         — the `last_error` that tipped retry_count over
      `max_retries`, preserved verbatim.
    * `moved_to_dlq_at`    — when the Dispatcher moved this row (DEFAULT NOW()).
    * `abandoned_at` + `abandon_reason` + `abandon_actor` — set when an
      operator declares the envelope permanently unrecoverable. Nullable;
      if null, the row is replayable via `mix ingest.dlq.replay`.

  Full column duplication (not serialized-payload reference) so operators
  can query by `domain`, `kind`, `envelope_id` when triaging poisoned
  messages. The `envelope` JSONB column carries the complete serialized
  envelope just like in `ingest_outbox`.

  ## Atomicity

  Rows arrive via `Ecto.Multi.insert(dlq) |> Ecto.Multi.delete(outbox) |>
  Repo.transaction/1` — atomic transfer. Either the row is in DLQ and gone
  from outbox, or neither changed. This is stricter than the existing
  `llm_archived_conversations` pattern, which is not wrapped in Multi and
  can orphan on partial failure.

  ## Retention

  Rows stay forever by default; a future cleanup task can purge
  `abandoned_at < now() - interval '365 days'`. Replayed rows (the ones
  that go back to `ingest_outbox` via the Replay task) are deleted from
  the DLQ as part of the same Multi that re-inserts them into the outbox.
  """

  use Ecto.Migration

  def up do
    create table(:ingest_outbox_dlq, primary_key: false) do
      add(:id, :bigserial, primary_key: true)

      # --- Envelope columns (mirror ingest_outbox) ---
      add(:envelope_id, :string, null: false)
      add(:envelope, :map, null: false)
      add(:kind, :string, null: false)
      add(:domain, :string, null: false)
      add(:correlation_id, :string)
      add(:schema_version, :integer, null: false, default: 1)

      # Original timestamps copied from the outbox row (not generated here).
      add(:original_inserted_at, :utc_datetime_usec, null: false)
      add(:original_retry_count, :integer, null: false)

      # --- DLQ-specific columns ---
      add(:original_outbox_id, :bigint, null: false)
      add(:dlq_reason, :text, null: false)

      add(:moved_to_dlq_at, :utc_datetime_usec,
        null: false,
        default: fragment("NOW()")
      )

      add(:abandoned_at, :utc_datetime_usec)
      add(:abandon_reason, :text)
      add(:abandon_actor, :string)

      # Full serialized handler_results from the last attempt, for diagnostics.
      add(:handler_results, :map)
    end

    # One row per envelope in the DLQ — if somehow the same envelope hits
    # max_retries twice, the unique constraint catches it (should be
    # impossible because the outbox row is deleted as part of the move,
    # but defensive).
    create(
      unique_index(:ingest_outbox_dlq, [:envelope_id], name: :ingest_outbox_dlq_envelope_id_uq)
    )

    # Operator queries: "show me all pending DLQ rows for domain X".
    create(
      index(:ingest_outbox_dlq, [:domain, :kind],
        where: "abandoned_at IS NULL",
        name: :ingest_outbox_dlq_pending_by_domain_idx
      )
    )

    # Retention cleanup: find abandoned rows older than N days.
    create(
      index(:ingest_outbox_dlq, [:abandoned_at],
        where: "abandoned_at IS NOT NULL",
        name: :ingest_outbox_dlq_abandoned_idx
      )
    )

    # Back-reference in case operators need to trace a DLQ row to its
    # original outbox id (which may or may not still be relevant).
    create(
      index(:ingest_outbox_dlq, [:original_outbox_id],
        name: :ingest_outbox_dlq_original_outbox_id_idx
      )
    )
  end

  def down do
    drop(table(:ingest_outbox_dlq))
  end
end
