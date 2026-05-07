defmodule Sparkline.Repo.Migrations.CreateWorkspaces do
  use Ecto.Migration

  def change do
    # Workspaces table (multi-tenancy)
    create table(:workspaces, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :name, :string, null: false
      add :slug, :string, null: false
      add :owner_id, references(:users, type: :uuid, on_delete: :restrict), null: false
      add :subscription_status, :string, default: "trial", null: false
      add :subscription_plan, :string, default: "free"
      add :subscription_expires_at, :utc_datetime_usec
      add :trial_expires_at, :utc_datetime_usec
      add :settings, :map, default: %{}
      add :metadata, :map, default: %{}
      add :archived_at, :utc_datetime_usec
      add :max_users, :integer, default: 5
      add :max_analyses_per_month, :integer, default: 100
      add :max_api_calls_per_month, :integer, default: 10_000
      add :features, {:array, :string}, default: []

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:workspaces, [:slug])
    create index(:workspaces, [:owner_id])
    create index(:workspaces, [:subscription_status])
    create index(:workspaces, [:archived_at])
    create index(:workspaces, [:inserted_at])

    # Workspace memberships (users belonging to workspaces)
    create table(:workspace_memberships, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :workspace_id, references(:workspaces, type: :uuid, on_delete: :delete_all), null: false
      add :user_id, references(:users, type: :uuid, on_delete: :delete_all), null: false
      add :role, :string, null: false, default: "member"
      add :permissions, {:array, :string}, default: []
      add :invited_by_id, references(:users, type: :uuid, on_delete: :nilify_all)
      add :invited_at, :utc_datetime_usec
      add :accepted_at, :utc_datetime_usec
      add :deactivated_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:workspace_memberships, [:workspace_id, :user_id])
    create index(:workspace_memberships, [:workspace_id])
    create index(:workspace_memberships, [:user_id])
    create index(:workspace_memberships, [:role])

    # Add trigger to validate role
    execute """
            CREATE OR REPLACE FUNCTION validate_membership_role() RETURNS trigger AS $$
            BEGIN
              IF NEW.role NOT IN ('owner', 'admin', 'member', 'viewer') THEN
                RAISE EXCEPTION 'Invalid role: %', NEW.role;
              END IF;
              RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
            """,
            "DROP FUNCTION IF EXISTS validate_membership_role()"

    execute """
            CREATE TRIGGER validate_membership_role_trigger
            BEFORE INSERT OR UPDATE ON workspace_memberships
            FOR EACH ROW EXECUTE FUNCTION validate_membership_role();
            """,
            "DROP TRIGGER IF EXISTS validate_membership_role_trigger ON workspace_memberships"
  end
end
