defmodule Prismatic.Repo.Migrations.AddAdapterPerformanceIndexes do
  use Ecto.Migration

  def up do
    # Composite index for top performers query (healthy + operations_per_second)
    create index(:adapters, [:healthy, :operations_per_second],
             name: :adapters_healthy_ops_per_sec_idx,
             where: "healthy = true"
           )

    # Composite index for latency aggregation (healthy + average_latency_ms)
    create index(:adapters, [:healthy, :average_latency_ms],
             name: :adapters_healthy_latency_idx,
             where: "healthy = true"
           )

    # Index for total_operations aggregation (faster SUM queries)
    create index(:adapters, [:total_operations], name: :adapters_total_operations_idx)

    # Index for error_count aggregation (faster SUM queries)
    create index(:adapters, [:error_count], name: :adapters_error_count_idx)
  end

  def down do
    drop_if_exists index(:adapters, [:healthy, :operations_per_second],
                     name: :adapters_healthy_ops_per_sec_idx
                   )

    drop_if_exists index(:adapters, [:healthy, :average_latency_ms],
                     name: :adapters_healthy_latency_idx
                   )

    drop_if_exists index(:adapters, [:total_operations], name: :adapters_total_operations_idx)
    drop_if_exists index(:adapters, [:error_count], name: :adapters_error_count_idx)
  end

  def change do
    # Use up/down functions for better control
  end
end
