defmodule Prismatic.Repo.Migrations.CreateResourceMetrics do
  use Ecto.Migration

  def change do
    create table(:resource_metrics, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :metric_name, :string, null: false
      add :metric_value, :float, null: false
      add :metadata, :map, default: %{}
      add :timestamp, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    # Indexes for efficient querying
    create index(:resource_metrics, [:metric_name])
    create index(:resource_metrics, [:timestamp])
    create index(:resource_metrics, [:metric_name, :timestamp])

    # Composite index for time-series queries
    create index(:resource_metrics, [:metric_name, :timestamp],
      name: :resource_metrics_timeseries_idx)
  end
end
