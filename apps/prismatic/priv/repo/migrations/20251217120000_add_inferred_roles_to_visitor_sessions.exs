defmodule Prismatic.Repo.Migrations.AddInferredRolesToVisitorSessions do
  use Ecto.Migration

  def change do
    alter table(:visitor_sessions) do
      add :inferred_roles, :jsonb, default: "[]"
    end

    # Create GIN index for efficient JSONB queries
    create index(:visitor_sessions, [:inferred_roles], using: :gin)

    # Add index for filtering by confidence scores
    execute """
            CREATE INDEX visitor_sessions_inferred_roles_confidence_idx
            ON visitor_sessions (((inferred_roles->0->>'confidence')::float));
            """,
            """
            DROP INDEX IF EXISTS visitor_sessions_inferred_roles_confidence_idx;
            """
  end
end
