defmodule PrismaticWeb.Repo.Migrations.CreateConversionEvents do
  use Ecto.Migration

  def change do
    create table(:conversion_events, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, on_delete: :nothing, type: :binary_id)

      add :event_type, :string, null: false
      add :page_path, :string
      add :referrer, :string
      add :utm_source, :string
      add :utm_medium, :string
      add :utm_campaign, :string
      add :utm_content, :string

      add :session_id, :string
      add :ip_address, :string
      add :user_agent, :text

      add :metadata, :map
      add :occurred_at, :utc_datetime, null: false

      timestamps()
    end

    create index(:conversion_events, [:user_id])
    create index(:conversion_events, [:event_type])
    create index(:conversion_events, [:occurred_at])
    create index(:conversion_events, [:utm_source])
    create index(:conversion_events, [:session_id])
  end
end
