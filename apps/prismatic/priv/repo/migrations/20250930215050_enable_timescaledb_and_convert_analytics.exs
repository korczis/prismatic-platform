defmodule Prismatic.Repo.Migrations.EnableTimescaledbAndConvertAnalytics do
  use Ecto.Migration

  def up do
    # Check if TimescaleDB extension is available before proceeding
    result = repo().query("SELECT 1 FROM pg_available_extensions WHERE name = 'timescaledb'")

    case result do
      {:ok, %{rows: []}} ->
        IO.puts(
          "⚠️  TimescaleDB extension not available. Skipping TimescaleDB-specific optimizations."
        )

        IO.puts("   The llm_prompt_analytics table will work as a regular PostgreSQL table.")

      {:ok, _} ->
        IO.puts("✅ TimescaleDB extension available. Applying TimescaleDB optimizations.")

        # 1. Enable TimescaleDB extension
        execute "CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE"

        # Check if table exists before creating hypertable
        table_exists_result = repo().query("SELECT to_regclass('llm_prompt_analytics')")

        case table_exists_result do
          {:ok, %{rows: [[table_name]]}} when not is_nil(table_name) ->
            # 2. Convert llm_prompt_analytics to hypertable
            execute """
            SELECT create_hypertable(
              'llm_prompt_analytics',
              'date',
              chunk_time_interval => INTERVAL '1 month',
              if_not_exists => TRUE
            )
            """

            # 3. Configure compression
            execute """
            ALTER TABLE llm_prompt_analytics SET (
              timescaledb.compress,
              timescaledb.compress_segmentby = 'prompt_id',
              timescaledb.compress_orderby = 'date DESC'
            )
            """

            # 4. Add compression policy
            execute """
            SELECT add_compression_policy(
              'llm_prompt_analytics',
              INTERVAL '7 days'
            )
            """

            # 5. Add retention policy
            execute """
            SELECT add_retention_policy(
              'llm_prompt_analytics',
              INTERVAL '90 days'
            )
            """

          _ ->
            IO.puts("⚠️  llm_prompt_analytics table not found. Skipping hypertable conversion.")
        end

      {:error, _} ->
        IO.puts(
          "⚠️  Could not check TimescaleDB availability. Skipping TimescaleDB optimizations."
        )
    end
  end

  def down do
    # Remove policies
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
