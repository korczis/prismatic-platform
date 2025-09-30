defmodule PrismaticWeb.Repo.Migrations.EnableTimescaledbAndConvertAnalytics do
  use Ecto.Migration

  def up do
    # 1. Enable TimescaleDB extension
    execute "CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE"

    # 2. Convert llm_prompt_analytics to hypertable
    # Partitions by month for optimal query performance
    execute """
    SELECT create_hypertable(
      'llm_prompt_analytics',
      'date',
      chunk_time_interval => INTERVAL '1 month',
      if_not_exists => TRUE
    )
    """

    # 3. Configure compression
    # Segment by prompt_id to keep related data together
    # Order by date DESC for efficient time-series queries
    execute """
    ALTER TABLE llm_prompt_analytics SET (
      timescaledb.compress,
      timescaledb.compress_segmentby = 'prompt_id',
      timescaledb.compress_orderby = 'date DESC'
    )
    """

    # 4. Add compression policy
    # Automatically compress data older than 7 days
    # Provides 10x-20x storage reduction with minimal query impact
    execute """
    SELECT add_compression_policy(
      'llm_prompt_analytics',
      INTERVAL '7 days'
    )
    """

    # 5. Add retention policy
    # Automatically delete data older than 90 days
    # Keeps database size manageable
    execute """
    SELECT add_retention_policy(
      'llm_prompt_analytics',
      INTERVAL '90 days'
    )
    """

    # 6. Add unique constraint AFTER hypertable conversion
    # TimescaleDB requires unique indexes to include partitioning column
    # This ensures one analytics record per prompt per day
    create unique_index(:llm_prompt_analytics, [:prompt_id, :date])
  end

  def down do
    # Remove policies first
    execute "SELECT remove_retention_policy('llm_prompt_analytics', if_exists => true)"
    execute "SELECT remove_compression_policy('llm_prompt_analytics', if_exists => true)"

    # Note: Cannot easily revert hypertable to regular table
    # Would require creating new table and copying data
    # For rollback, recommend backup/restore procedure
    IO.puts("""
    WARNING: Reverting hypertable to regular table requires manual intervention:
    1. Backup data: pg_dump --table=llm_prompt_analytics
    2. Drop hypertable: DROP TABLE llm_prompt_analytics CASCADE;
    3. Recreate as regular table
    4. Restore data
    """)

    # Disable extension (only if no other hypertables exist)
    # execute "DROP EXTENSION IF EXISTS timescaledb CASCADE"
  end
end
