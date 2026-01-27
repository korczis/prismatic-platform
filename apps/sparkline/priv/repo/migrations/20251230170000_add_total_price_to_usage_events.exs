defmodule Sparkline.Repo.Migrations.AddTotalPriceToUsageEvents do
  use Ecto.Migration

  def change do
    # Add total_price column to usage_events table
    alter table(:usage_events) do
      add :total_price, :decimal, default: 0
    end

    # Add index for performance when aggregating by total_price
    create index(:usage_events, [:workspace_id, :total_price])
  end
end
