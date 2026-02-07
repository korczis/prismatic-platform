defmodule AppAiDrift.Repo.Migrations.CreateAlertsTable do
  use Ecto.Migration

  def change do
    create table(:alerts, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :alert_type, :string, null: false
      add :severity, :string, null: false
      add :name, :string, null: false
      add :description, :text
      add :threshold, :map, default: %{}
      add :conditions, :map, default: %{}
      add :webhook_url, :string
      add :email_recipients, {:array, :string}, default: []
      add :slack_channel, :string
      add :enabled, :boolean, default: true
      add :status, :string, default: "active"
      add :last_triggered_at, :utc_datetime
      add :trigger_count, :integer, default: 0
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    # Indexes for querying
    create index(:alerts, [:tenant_id])
    create index(:alerts, [:system_id])
    create index(:alerts, [:alert_type])
    create index(:alerts, [:severity])
    create index(:alerts, [:status])
    create index(:alerts, [:enabled])
    create index(:alerts, [:tenant_id, :system_id])
    create index(:alerts, [:tenant_id, :status, :enabled])
  end
end
