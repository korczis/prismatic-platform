defmodule PrismaticIrPvm.Repo.Migrations.CreateDarwinLineages do
  @moduledoc """
  Creates the darwin_lineages table for persistent lineage storage.

  This table stores lineage definitions from the Darwin Engine evolutionary
  optimization system, enabling durable persistence and complex queries.
  """

  use Ecto.Migration

  def change do
    create table(:darwin_lineages, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :lineage_id, :string, null: false, size: 100
      add :name, :string, null: false, size: 255
      add :version, :string, null: false, size: 20
      add :origin, :string, size: 100
      add :task_type, :string, null: false, size: 100
      add :ir_case_ref, :jsonb
      add :pvm_strategy, :jsonb
      add :status, :string, null: false, default: "experimental", size: 20
      add :metadata, :jsonb, default: "{}"

      timestamps(type: :utc_datetime_usec, inserted_at: :created_at)
    end

    # Unique index on lineage_id
    create unique_index(:darwin_lineages, [:lineage_id])

    # Index on task_type for task-based queries
    create index(:darwin_lineages, [:task_type])

    # Index on status for status filtering
    create index(:darwin_lineages, [:status])

    # Composite index on (task_type, status) for selection queries
    create index(:darwin_lineages, [:task_type, :status])
  end
end
