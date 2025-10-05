defmodule PrismaticWeb.Repo.Migrations.CreateAuditEvents do
  use Ecto.Migration

  def change do
    create table(:audit_events) do
      add :action, :string, null: false
      add :subject_type, :string
      add :subject_id, :integer
      add :meta, :map, default: %{}
      add :actor_id, references(:users, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create index(:audit_events, [:actor_id])
    create index(:audit_events, [:subject_type, :subject_id])
    create index(:audit_events, [:inserted_at])
  end
end
