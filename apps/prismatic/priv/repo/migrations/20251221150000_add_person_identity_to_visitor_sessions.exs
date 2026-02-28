defmodule Prismatic.Repo.Migrations.AddPersonIdentityToVisitorSessions do
  use Ecto.Migration

  def change do
    alter table(:visitor_sessions) do
      # Person identification fields
      add :person_name, :string
      add :person_email, :string
      add :person_role, :string
      add :person_department, :string
      add :person_seniority, :string
      add :person_linkedin_url, :string
      add :person_phone, :string

      # Person enrichment metadata
      add :person_confidence, :float, default: 0.0
      # "enrichment", "form", "inferred", "manual"
      add :person_source, :string
      add :person_enriched_at, :utc_datetime
      # "rb2b", "clearbit", "apollo", etc.
      add :person_enrichment_provider, :string

      # Person verification status
      add :person_verified, :boolean, default: false
      add :person_verification_method, :string
    end

    # Indexes for efficient person queries
    create index(:visitor_sessions, [:person_email])
    create index(:visitor_sessions, [:person_name])
    create index(:visitor_sessions, [:person_confidence], where: "person_confidence > 0")

    create index(:visitor_sessions, [:metadata, :last_activity_at],
             name: :visitor_sessions_workspace_person_idx,
             where: "person_name IS NOT NULL OR person_email IS NOT NULL"
           )

    # Compound index for workspace + person queries
    execute """
              CREATE INDEX visitor_sessions_workspace_persons_idx
              ON visitor_sessions ((metadata->>'workspace_id'), last_activity_at DESC)
              WHERE person_name IS NOT NULL OR person_email IS NOT NULL;
            """,
            """
              DROP INDEX IF EXISTS visitor_sessions_workspace_persons_idx;
            """
  end
end
