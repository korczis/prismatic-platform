defmodule Prismatic.Repo.Migrations.CreateErrorIntelligenceTables do
  @moduledoc """
  Creates tables for the Error Intelligence system.

  Three tables:
  - `error_intelligence_incidents` - Grouped error incidents by fingerprint
  - `error_intelligence_events` - Raw individual error occurrences
  - `error_intelligence_remediations` - Remediation actions taken

  Includes indexes for efficient filtering, pagination, and pruning.
  """

  use Ecto.Migration

  def change do
    # ── Incidents ──────────────────────────────────────────────────

    create table(:error_intelligence_incidents, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:fingerprint, :string, size: 64, null: false)
      add(:first_seen_at, :utc_datetime, null: false)
      add(:last_seen_at, :utc_datetime, null: false)
      add(:count, :integer, null: false, default: 1)
      add(:severity, :string, size: 20, null: false)
      add(:source, :string, size: 30, null: false)
      add(:route, :string, size: 512)
      add(:status, :string, size: 20, null: false, default: "open")
      add(:probable_cause, :string, size: 128)
      add(:suggested_fix, :text)
      add(:auto_fix_available, :boolean, default: false)
      add(:seo_impact, :boolean, default: false)
      add(:ux_impact, :boolean, default: false)
      add(:sample_message, :text)
      add(:sample_stack, :text)
      add(:evidence, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:error_intelligence_incidents, [:fingerprint]))
    create(index(:error_intelligence_incidents, [:status]))
    create(index(:error_intelligence_incidents, [:severity]))
    create(index(:error_intelligence_incidents, [:source]))
    create(index(:error_intelligence_incidents, [:last_seen_at]))
    create(index(:error_intelligence_incidents, [:status, :severity]))
    create(index(:error_intelligence_incidents, [:status, :last_seen_at]))

    # ── Events ─────────────────────────────────────────────────────

    create table(:error_intelligence_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:fingerprint, :string, size: 64, null: false)
      add(:source, :string, size: 30, null: false)
      add(:message, :text, null: false)
      add(:stack, :text)
      add(:file, :string, size: 512)
      add(:line, :integer)
      add(:column, :integer)
      add(:route, :string, size: 512)
      add(:url, :text)
      add(:severity, :string, size: 20, null: false)
      add(:probable_cause, :string, size: 128)
      add(:context, :map, default: %{})
      add(:occurred_at, :utc_datetime, null: false)

      add(
        :incident_id,
        references(:error_intelligence_incidents, type: :binary_id, on_delete: :delete_all)
      )

      timestamps(type: :utc_datetime)
    end

    create(index(:error_intelligence_events, [:incident_id]))
    create(index(:error_intelligence_events, [:fingerprint]))
    create(index(:error_intelligence_events, [:occurred_at]))
    create(index(:error_intelligence_events, [:source]))

    # ── Remediations ───────────────────────────────────────────────

    create table(:error_intelligence_remediations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:action, :text, null: false)
      add(:action_type, :string, size: 20, null: false)
      add(:status, :string, size: 20, null: false, default: "pending")
      add(:result, :text)
      add(:initiated_by, :string, size: 256)
      add(:metadata, :map, default: %{})

      add(
        :incident_id,
        references(:error_intelligence_incidents, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      timestamps(type: :utc_datetime)
    end

    create(index(:error_intelligence_remediations, [:incident_id]))
    create(index(:error_intelligence_remediations, [:status]))
  end
end
