defmodule Prismatic.Repo.Migrations.CreateContinuousAggregates do
  use Ecto.Migration

  def up do
    # Skip if TimescaleDB extension is not installed
    case repo().query("SELECT 1 FROM pg_extension WHERE extname = 'timescaledb'") do
      {:ok, %{num_rows: 0}} ->
        IO.puts(
          "⚠️  TimescaleDB not installed - skipping continuous aggregates (optional feature)"
        )

        :ok

      {:ok, _} ->
        create_timescaledb_aggregates()

      {:error, _} ->
        IO.puts("⚠️  Could not check for TimescaleDB - skipping continuous aggregates")
        :ok
    end
  end

  defp create_timescaledb_aggregates do
    # 1. Create weekly continuous aggregate
    # Automatically maintained materialized view that aggregates daily data into weekly buckets
    execute("""
    CREATE MATERIALIZED VIEW llm_prompt_weekly_analytics
    WITH (timescaledb.continuous) AS
    SELECT
      prompt_id,
      time_bucket('1 week'::interval, date) AS week,
      SUM(total_uses) as total_uses,
      SUM(successful_uses) as successful_uses,
      SUM(failed_uses) as failed_uses,
      AVG(avg_tokens) as avg_tokens,
      CAST(AVG(avg_response_time_ms) AS INTEGER) as avg_response_time_ms,
      SUM(total_cost) as total_cost,
      AVG(avg_rating) as avg_rating,
      SUM(total_ratings) as total_ratings
    FROM llm_prompt_analytics
    GROUP BY prompt_id, week
    WITH NO DATA
    """)

    # 2. Create monthly continuous aggregate
    # Aggregates daily data into monthly buckets for long-term trend analysis
    execute("""
    CREATE MATERIALIZED VIEW llm_prompt_monthly_analytics
    WITH (timescaledb.continuous) AS
    SELECT
      prompt_id,
      time_bucket('1 month'::interval, date) AS month,
      SUM(total_uses) as total_uses,
      SUM(successful_uses) as successful_uses,
      SUM(failed_uses) as failed_uses,
      AVG(avg_tokens) as avg_tokens,
      CAST(AVG(avg_response_time_ms) AS INTEGER) as avg_response_time_ms,
      SUM(total_cost) as total_cost,
      AVG(avg_rating) as avg_rating,
      SUM(total_ratings) as total_ratings
    FROM llm_prompt_analytics
    GROUP BY prompt_id, month
    WITH NO DATA
    """)

    # 3. Add refresh policy for weekly aggregates
    # Refreshes every day, processing data from last month to 1 hour ago
    execute("""
    SELECT add_continuous_aggregate_policy(
      'llm_prompt_weekly_analytics',
      start_offset => INTERVAL '1 month',
      end_offset => INTERVAL '1 hour',
      schedule_interval => INTERVAL '1 day'
    )
    """)

    # 4. Add refresh policy for monthly aggregates
    # Refreshes every day, processing data from last 6 months to 1 day ago
    execute("""
    SELECT add_continuous_aggregate_policy(
      'llm_prompt_monthly_analytics',
      start_offset => INTERVAL '6 months',
      end_offset => INTERVAL '1 day',
      schedule_interval => INTERVAL '1 day'
    )
    """)

    # 5. Create indexes on continuous aggregates for faster queries
    create(index(:llm_prompt_weekly_analytics, [:prompt_id]))
    create(index(:llm_prompt_weekly_analytics, [:week]))
    create(index(:llm_prompt_weekly_analytics, [:prompt_id, :week]))

    create(index(:llm_prompt_monthly_analytics, [:prompt_id]))
    create(index(:llm_prompt_monthly_analytics, [:month]))
    create(index(:llm_prompt_monthly_analytics, [:prompt_id, :month]))
  end

  def down do
    # Remove indexes first
    drop_if_exists(index(:llm_prompt_monthly_analytics, [:prompt_id, :month]))
    drop_if_exists(index(:llm_prompt_monthly_analytics, [:month]))
    drop_if_exists(index(:llm_prompt_monthly_analytics, [:prompt_id]))

    drop_if_exists(index(:llm_prompt_weekly_analytics, [:prompt_id, :week]))
    drop_if_exists(index(:llm_prompt_weekly_analytics, [:week]))
    drop_if_exists(index(:llm_prompt_weekly_analytics, [:prompt_id]))

    # Drop continuous aggregates (policies are automatically removed)
    execute("DROP MATERIALIZED VIEW IF EXISTS llm_prompt_monthly_analytics CASCADE")
    execute("DROP MATERIALIZED VIEW IF EXISTS llm_prompt_weekly_analytics CASCADE")
  end
end
