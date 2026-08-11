defmodule Prismatic.Repo.Migrations.CreateObservabilityEvents do
  @moduledoc """
  Persistent storage for the platform observability event stream.

  Backs `Prismatic.Observability.LogEvent` — every Logger event,
  every telemetry-captured failure, every startup phase report ends
  up here so that the LiveView UI explorer, autoheal, and ad-hoc
  postgres queries have a single source of truth.

  Indexes are picked to support the canonical query shapes:

    * "tail recent events" → (timestamp DESC)
    * "find by request/trace/case" → individual btrees
    * "fingerprint cluster lookup" → btree on fingerprint
    * "autoheal candidate dashboard" → partial index on
      autoheal_candidate=true
    * "search messages" → GIN trigram on `message`
    * "filter by metadata field" → GIN on `metadata` JSONB
  """

  use Ecto.Migration

  def up do
    # Trigram support for fast LIKE searches on `message`. Optional —
    # if pg_trgm isn't available the GIN trgm index just fails to
    # create and we fall back to plain ILIKE seq scan. Wrap in DO
    # block so missing extension doesn't kill the migration.
    execute("""
    DO $$
    BEGIN
      CREATE EXTENSION IF NOT EXISTS pg_trgm;
    EXCEPTION
      WHEN insufficient_privilege THEN NULL;
      WHEN OTHERS THEN NULL;
    END $$;
    """)

    create table(:observability_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:timestamp, :utc_datetime_usec, null: false)
      add(:level, :string, null: false)
      add(:message, :text, null: false)
      add(:event_type, :string)
      add(:kind, :string)
      add(:source, :string)
      add(:app, :string)
      add(:subsystem, :string)
      add(:domain, :string)
      add(:module, :string)
      add(:function, :string)
      add(:line, :integer)
      add(:node, :string)
      add(:hostname, :string)
      add(:pid, :string)
      add(:process_label, :string)
      add(:request_id, :string)
      add(:trace_id, :string)
      add(:span_id, :string)
      add(:session_id, :string)
      add(:user_id, :string)
      add(:case_id, :string)
      add(:entity_id, :string)
      add(:liveview, :string)
      add(:route, :string)
      add(:method, :string)
      add(:status, :integer)
      add(:duration_ms, :integer)
      add(:metadata, :map, default: %{})
      add(:tags, {:array, :string}, default: [])
      add(:fingerprint, :string)
      add(:severity_score, :integer, default: 0)
      add(:autoheal_candidate, :boolean, default: false)
      add(:autoheal_status, :string)

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create(index(:observability_events, [:timestamp]))
    create(index(:observability_events, [:level]))
    create(index(:observability_events, [:subsystem]))
    create(index(:observability_events, [:event_type]))
    create(index(:observability_events, [:request_id]))
    create(index(:observability_events, [:trace_id]))
    create(index(:observability_events, [:case_id]))
    create(index(:observability_events, [:fingerprint]))
    create(index(:observability_events, [:severity_score]))

    create(
      index(:observability_events, [:autoheal_candidate],
        where: "autoheal_candidate = TRUE",
        name: :observability_events_autoheal_candidates_idx
      )
    )

    # GIN on tags + metadata JSONB. JSONB GIN supports
    # `metadata @> '{"key": "value"}'` style queries.
    create(index(:observability_events, [:tags], using: :gin))
    create(index(:observability_events, [:metadata], using: :gin))

    # Best-effort trigram index for full-text-ish search on message.
    # Wrapped in DO block so a missing pg_trgm extension doesn't kill
    # the migration on managed Postgres without superuser.
    execute("""
    DO $$
    BEGIN
      CREATE INDEX IF NOT EXISTS observability_events_message_trgm_idx
        ON observability_events USING gin (message gin_trgm_ops);
    EXCEPTION
      WHEN undefined_object THEN NULL;
      WHEN OTHERS THEN NULL;
    END $$;
    """)
  end

  def down do
    execute("DROP INDEX IF EXISTS observability_events_message_trgm_idx")
    drop(table(:observability_events))
  end
end
