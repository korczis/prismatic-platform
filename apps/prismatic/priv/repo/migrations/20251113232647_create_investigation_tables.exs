defmodule Prismatic.Repo.Migrations.CreateInvestigationTables do
  use Ecto.Migration

  def change do
    # Investigation Cases table
    create table(:investigation_cases, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:identifier, :string, null: false)
      add(:identifier_type, :string, null: false)
      add(:status, :string, null: false, default: "initialized")
      add(:priority, :string, null: false, default: "normal")
      add(:title, :string)
      add(:description, :text)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(
      unique_index(:investigation_cases, [:identifier, :identifier_type],
        name: :investigation_cases_identifier_type_index
      )
    )

    create(index(:investigation_cases, [:status]))
    create(index(:investigation_cases, [:priority]))
    create(index(:investigation_cases, [:inserted_at]))

    # Epistemic Runs table
    create table(:epistemic_runs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:case_id, references(:investigation_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:status, :string, null: false, default: "pending")

      add(:progress, :map,
        default: %{
          current_phase: "init",
          completion_pct: 0,
          agents_active: [],
          agents_completed: [],
          artifacts_collected: 0
        }
      )

      add(:mcp_context, :map, default: %{})
      add(:agents_used, {:array, :string}, default: [])
      add(:error_message, :text)
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:duration_ms, :integer)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(index(:epistemic_runs, [:case_id]))
    create(index(:epistemic_runs, [:status]))
    create(index(:epistemic_runs, [:started_at]))
    create(index(:epistemic_runs, [:completed_at]))

    # IR Results table
    create table(:ir_results, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:run_id, references(:epistemic_runs, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:agent_id, :string, null: false)
      add(:artifact_type, :string, null: false)
      add(:confidence, :float, null: false)
      add(:data, :map, null: false)
      add(:source, :string)
      add(:timestamp, :utc_datetime, null: false)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(index(:ir_results, [:run_id]))
    create(index(:ir_results, [:agent_id]))
    create(index(:ir_results, [:artifact_type]))
    create(index(:ir_results, [:confidence]))
    create(index(:ir_results, [:timestamp]))

    # Add GIN index for JSON search on data field
    execute(
      "CREATE INDEX ir_results_data_gin_index ON ir_results USING gin (data)",
      "DROP INDEX IF EXISTS ir_results_data_gin_index"
    )

    # Epistemic Reports table
    create table(:epistemic_reports, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:case_id, references(:investigation_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:run_id, references(:epistemic_runs, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:summary, :text, null: false)
      add(:sections, :jsonb, null: false, default: "[]")
      add(:sources, :jsonb, null: false, default: "[]")
      add(:risk_assessment, :jsonb, null: false, default: "{}")
      add(:evidence, :jsonb, null: false, default: "[]")
      add(:export_formats, {:array, :string}, default: ["markdown"])
      add(:generated_at, :utc_datetime, null: false)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(index(:epistemic_reports, [:case_id]))
    create(index(:epistemic_reports, [:run_id]))
    create(index(:epistemic_reports, [:generated_at]))

    # Add GIN indexes for JSONB search
    execute(
      "CREATE INDEX epistemic_reports_sections_gin_index ON epistemic_reports USING gin (sections)",
      "DROP INDEX IF EXISTS epistemic_reports_sections_gin_index"
    )

    execute(
      "CREATE INDEX epistemic_reports_sources_gin_index ON epistemic_reports USING gin (sources)",
      "DROP INDEX IF EXISTS epistemic_reports_sources_gin_index"
    )

    # Add full-text search index on summary
    execute(
      "CREATE INDEX epistemic_reports_summary_search_index ON epistemic_reports USING gin (to_tsvector('english', summary))",
      "DROP INDEX IF EXISTS epistemic_reports_summary_search_index"
    )
  end
end
