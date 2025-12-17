defmodule Prismatic.Repo.Migrations.AddBehavioralFeaturesToVisitorSessions do
  use Ecto.Migration

  def change do
    alter table(:visitor_sessions) do
      add :behavioral_features, :jsonb, default: "{}"
    end

    # Add GIN index for efficient JSONB queries
    create index(:visitor_sessions, [:behavioral_features], using: :gin)

    # Add index for high-intent sessions
    create index(:visitor_sessions, [:intent_score, :engagement_score])

    # Add index for company sessions
    create index(:visitor_sessions, [:company_profile_id, :last_activity_at])

    # Add index for active sessions
    create index(:visitor_sessions, [:is_active, :last_activity_at])
  end
end