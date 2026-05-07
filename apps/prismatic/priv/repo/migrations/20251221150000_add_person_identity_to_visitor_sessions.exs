defmodule Prismatic.Repo.Migrations.AddPersonIdentityToVisitorSessions do
  use Ecto.Migration

  def up do
    alter table(:visitor_sessions) do
      add(:person_name, :string)
      add(:person_email, :string)
      add(:person_role, :string)
      add(:person_department, :string)
      add(:person_seniority, :string)
      add(:person_linkedin_url, :string)
      add(:person_phone, :string)

      add(:person_confidence, :float, default: 0.0, null: false)
      add(:person_source, :string)
      add(:person_enriched_at, :utc_datetime)
      add(:person_enrichment_provider, :string)

      add(:person_verification_method, :string)
    end

    create(index(:visitor_sessions, [:person_email]))
    create(index(:visitor_sessions, [:person_name]))

    create(index(:visitor_sessions, [:person_confidence], where: "person_confidence > 0"))

    create(
      index(:visitor_sessions, [:last_activity_at],
        name: :visitor_sessions_person_activity_idx,
        where: "person_name IS NOT NULL OR person_email IS NOT NULL"
      )
    )

    execute(
      """
      CREATE INDEX visitor_sessions_workspace_persons_idx
      ON visitor_sessions ((metadata->>'workspace_id'), last_activity_at DESC)
      WHERE person_name IS NOT NULL OR person_email IS NOT NULL
      """,
      """
      DROP INDEX IF EXISTS visitor_sessions_workspace_persons_idx
      """
    )
  end

  def down do
    execute("""
    DROP INDEX IF EXISTS visitor_sessions_workspace_persons_idx
    """)

    drop_if_exists(
      index(:visitor_sessions, [:last_activity_at], name: :visitor_sessions_person_activity_idx)
    )

    drop_if_exists(index(:visitor_sessions, [:person_confidence]))
    drop_if_exists(index(:visitor_sessions, [:person_name]))
    drop_if_exists(index(:visitor_sessions, [:person_email]))

    alter table(:visitor_sessions) do
      remove(:person_verification_method)
      remove(:person_enrichment_provider)
      remove(:person_enriched_at)
      remove(:person_source)
      remove(:person_confidence)

      remove(:person_phone)
      remove(:person_linkedin_url)
      remove(:person_seniority)
      remove(:person_department)
      remove(:person_role)
      remove(:person_email)
      remove(:person_name)
    end
  end
end
