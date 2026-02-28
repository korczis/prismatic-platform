defmodule PrismaticIrPvm.Repo.Migrations.CreateSessionAnalyses do
  use Ecto.Migration

  def change do
    create table(:session_analyses, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :session_id, :string, null: false
      add :ai_summary, :text
      add :insights, {:array, :text}, default: []
      add :quality_score, :integer
      add :recommendations, {:array, :text}, default: []
      add :analysis_model, :string
      add :analysis_version, :string
      add :semantic_tags, {:array, :string}, default: []
      add :key_decisions, {:array, :map}, default: []
      add :technical_debt_identified, {:array, :map}, default: []
      add :code_patterns, {:array, :map}, default: []
      add :agent_recommendations, {:array, :map}, default: []
      add :estimated_complexity, :string
      add :risk_assessment, :map
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:session_analyses, [:session_id])
    create index(:session_analyses, [:quality_score])
    create index(:session_analyses, [:analysis_model])
    create index(:session_analyses, [:estimated_complexity])
    create index(:session_analyses, [:semantic_tags], using: :gin)
    create index(:session_analyses, [:inserted_at])
  end
end
