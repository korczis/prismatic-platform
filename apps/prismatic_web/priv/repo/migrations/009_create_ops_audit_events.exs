defmodule PrismaticWeb.Repo.Migrations.CreateOpsAuditEvents do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:ops_audit_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:event_type, :string, null: false)
      add(:metadata, :map, null: false)
      add(:actor_id, :binary_id)
      add(:correlation_id, :string, null: false)
      add(:signature, :text, null: false)
      add(:node, :string)
      add(:process_id, :string)

      timestamps(type: :utc_datetime, updated_at: false)
    end

    # Indexes for efficient querying
    create_if_not_exists(index(:ops_audit_events, [:event_type]))
    create_if_not_exists(index(:ops_audit_events, [:actor_id]))
    create_if_not_exists(index(:ops_audit_events, [:correlation_id]))
    create_if_not_exists(index(:ops_audit_events, [:inserted_at]))

    # Compound indexes for common audit queries
    create_if_not_exists(index(:ops_audit_events, [:event_type, :inserted_at]))
    create_if_not_exists(index(:ops_audit_events, [:actor_id, :inserted_at]))
    create_if_not_exists(index(:ops_audit_events, [:correlation_id, :inserted_at]))

    # Full-text search support (PostgreSQL specific)
    execute(
      "CREATE INDEX ops_audit_events_search_idx ON ops_audit_events USING gin(to_tsvector('english', metadata::text))"
    )
  end

  def down do
    execute("DROP INDEX IF EXISTS ops_audit_events_search_idx")
    drop(table(:ops_audit_events))
  end
end
