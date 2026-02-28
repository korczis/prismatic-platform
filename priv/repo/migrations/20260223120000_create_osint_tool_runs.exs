defmodule Prismatic.Repo.Migrations.CreateOsintToolRuns do
  use Ecto.Migration

  def change do
    create table(:osint_tool_runs, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :tool_slug, :string, null: false
      add :tool_module, :string, null: false
      add :user_id, :string
      add :query, :text, null: false
      add :params, :map, default: %{}
      add :status, :string, null: false, default: "pending"
      add :result, :map
      add :error, :text
      add :started_at, :utc_datetime, null: false
      add :completed_at, :utc_datetime

      timestamps()
    end

    create index(:osint_tool_runs, [:tool_slug])
    create index(:osint_tool_runs, [:tool_module])
    create index(:osint_tool_runs, [:user_id])
    create index(:osint_tool_runs, [:status])
    create index(:osint_tool_runs, [:started_at])
    create index(:osint_tool_runs, [:tool_slug, :user_id])
  end
end
