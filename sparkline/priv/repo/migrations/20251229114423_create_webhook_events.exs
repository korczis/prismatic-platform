defmodule Sparkline.Repo.Migrations.CreateWebhookEvents do
  use Ecto.Migration

  def change do
    create table(:webhook_events) do
      add :event_id, :string, null: false
      add :provider, :string, null: false
      add :processed_at, :utc_datetime, null: false

      timestamps()
    end

    create unique_index(:webhook_events, [:event_id, :provider])
  end
end
