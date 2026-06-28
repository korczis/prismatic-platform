defmodule Prismatic.Repo.Migrations.CreateIngestOutbox do
  @moduledoc """
  Phase 2A of the unified data triad — outbox table + NOTIFY trigger.

  See `docs/executive/CONSISTENCY_MODEL.md` §3 for the design rationale.

  The `ingest_outbox` table is the only primitive that makes "at-least-once to
  derived stores" a real guarantee. Domain code writes a row into this table in
  the same transaction as the domain write, so either both commit or both roll
  back. The `PrismaticCore.Ingest.Dispatcher` (Phase 2B) will claim rows via
  `FOR UPDATE SKIP LOCKED` and fan out to Kuzu + Meilisearch.

  ## Design choices (differ from repo UUID convention, deliberately)

  * **BIGSERIAL id**: gives monotonic insertion order for the Dispatcher, free of
    clock-skew concerns. The outbox is an internal queue, never exposed via
    external API, so UUID is overkill.
  * **`inserted_at DEFAULT now()`**: ordering reflects commit time, not
    changeset-build time. Set by Postgres, not Ecto.
  * **Partial index** on pending rows: keeps Dispatcher claim queries O(pending)
    not O(total).
  * **AFTER INSERT trigger**: emits `pg_notify('ingest_outbox', NEW.id::text)`
    for sub-second latency. The Dispatcher's 5s poll loop is the correctness
    fallback; NOTIFY is a latency optimization.
  """

  use Ecto.Migration

  def up do
    create table(:ingest_outbox, primary_key: false) do
      add(:id, :bigserial, primary_key: true)
      add(:envelope_id, :string, null: false)
      add(:envelope, :map, null: false)
      add(:kind, :string, null: false)
      add(:domain, :string, null: false)
      add(:correlation_id, :string)
      add(:schema_version, :integer, null: false, default: 1)

      add(:inserted_at, :utc_datetime_usec,
        null: false,
        default: fragment("NOW()")
      )

      add(:dispatched_at, :utc_datetime_usec)
      add(:retry_count, :integer, null: false, default: 0)
      add(:last_error, :text)
      add(:last_attempt_at, :utc_datetime_usec)
      add(:handler_results, :map)
    end

    # One row per domain record (via deterministic envelope.id) — retry-safe.
    create(unique_index(:ingest_outbox, [:envelope_id], name: :ingest_outbox_envelope_id_uq))

    # Hot path: Dispatcher claims pending rows in id order. Partial index keeps
    # this fast even when the outbox accumulates millions of dispatched rows.
    create(
      index(:ingest_outbox, [:id],
        where: "dispatched_at IS NULL",
        name: :ingest_outbox_pending_idx
      )
    )

    # Operational queries — filtering by domain/kind on stuck rows.
    create(
      index(:ingest_outbox, [:domain, :kind],
        where: "dispatched_at IS NULL",
        name: :ingest_outbox_pending_by_domain_idx
      )
    )

    # NOTIFY plumbing — Dispatcher listens on 'ingest_outbox' channel for
    # low-latency wake-ups. The id is passed as payload so the listener can
    # verify it's a fresh insert (vs a spurious notify from somewhere else).
    execute("""
    CREATE OR REPLACE FUNCTION notify_ingest_outbox() RETURNS TRIGGER AS $$
    BEGIN
      PERFORM pg_notify('ingest_outbox', NEW.id::text);
      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """)

    execute("""
    CREATE TRIGGER ingest_outbox_notify
      AFTER INSERT ON ingest_outbox
      FOR EACH ROW EXECUTE FUNCTION notify_ingest_outbox();
    """)
  end

  def down do
    execute("DROP TRIGGER IF EXISTS ingest_outbox_notify ON ingest_outbox;")
    execute("DROP FUNCTION IF EXISTS notify_ingest_outbox();")
    drop(table(:ingest_outbox))
  end
end
