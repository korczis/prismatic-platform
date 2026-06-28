defmodule Prismatic.Repo.Migrations.CreateEnrichmentUsageEvents do
  use Ecto.Migration

  def change do
    create table(:enrichment_usage_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:workspace_id, :string, null: false)
      # ip_info, company, etc
      add(:enrichment_type, :string, null: false)
      # enrichment.api_call
      add(:event_type, :string, null: false)
      add(:source, :string, default: "ipinfo")
      add(:amount, :decimal, precision: 10, scale: 2)
      add(:currency, :string, default: "usd")
      add(:billed, :boolean, default: true)
      add(:dodo_reported, :boolean, default: false)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create(index(:enrichment_usage_events, [:workspace_id]))
    create(index(:enrichment_usage_events, [:inserted_at]))
    create(index(:enrichment_usage_events, [:workspace_id, :inserted_at]))
  end
end
