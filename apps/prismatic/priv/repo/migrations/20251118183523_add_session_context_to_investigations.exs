defmodule Prismatic.Repo.Migrations.AddSessionContextToInvestigations do
  use Ecto.Migration

  def change do
    # Add session_context_id to investigations table
    alter table(:investigations) do
      add :session_context_id,
          references(:session_contexts, type: :binary_id, on_delete: :nilify_all)
    end

    # Add index for faster lookups
    create index(:investigations, [:session_context_id])

    # Add session_context_id to epistemic_runs table (M1 foundation integration)
    alter table(:epistemic_runs) do
      add :session_context_id,
          references(:session_contexts, type: :binary_id, on_delete: :nilify_all)
    end

    # Add index for faster lookups on epistemic_runs
    create index(:epistemic_runs, [:session_context_id])
  end
end
