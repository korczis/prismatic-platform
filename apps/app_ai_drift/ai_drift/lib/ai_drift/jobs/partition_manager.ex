defmodule AppAiDrift.Jobs.PartitionManager do
  @moduledoc """
  Background job for managing time-based table partitions.

  Runs monthly to:
  - Create new partitions for upcoming months
  - Archive old partitions that are no longer needed
  - Maintain optimal partition strategy for query performance
  """

  use Oban.Worker,
    queue: :maintenance,
    max_attempts: 3,
    priority: 3

  require Logger

  alias AppAiDrift.Repo

  # Create partitions 3 months in advance
  @months_ahead 3
  # Keep 12 months of partitions
  @months_to_keep 12
  @partition_tables ["ai_drift_events", "ai_drift_detections", "ai_drift_risk_scores"]

  @impl Oban.Worker
  def perform(%Oban.Job{} = job) do
    Logger.info("[PartitionManager] Starting partition management", job_id: job.id)

    with {:ok, created} <- create_future_partitions(),
         {:ok, archived} <- archive_old_partitions(),
         {:ok, stats} <- analyze_partition_health() do
      Logger.info("[PartitionManager] Partition management completed",
        created: created,
        archived: archived,
        stats: stats,
        job_id: job.id
      )

      :telemetry.execute(
        [:ai_drift, :jobs, :partition_manager, :completed],
        %{
          partitions_created: created,
          partitions_archived: archived
        },
        %{job_id: job.id}
      )

      {:ok,
       %{
         created: created,
         archived: archived,
         stats: stats,
         executed_at: DateTime.utc_now()
       }}
    else
      {:error, reason} = error ->
        Logger.error("[PartitionManager] Partition management failed",
          reason: reason,
          job_id: job.id
        )

        :telemetry.execute(
          [:ai_drift, :jobs, :partition_manager, :failed],
          %{count: 1},
          %{job_id: job.id, reason: reason}
        )

        error
    end
  end

  @doc """
  Create partitions for future months.
  """
  def create_future_partitions do
    now = DateTime.utc_now()

    created_count =
      Enum.reduce(@partition_tables, 0, fn table, acc ->
        acc + create_table_partitions(table, now)
      end)

    Logger.info("[PartitionManager] Created #{created_count} new partitions")
    {:ok, created_count}
  rescue
    error ->
      Logger.error("[PartitionManager] Failed to create partitions", error: inspect(error))
      {:error, :partition_creation_failed}
  end

  @doc """
  Archive old partitions beyond retention period.
  """
  def archive_old_partitions do
    cutoff_date =
      DateTime.utc_now()
      |> DateTime.add(-@months_to_keep * 30, :day)

    archived_count =
      Enum.reduce(@partition_tables, 0, fn table, acc ->
        acc + archive_table_partitions(table, cutoff_date)
      end)

    Logger.info("[PartitionManager] Archived #{archived_count} old partitions")
    {:ok, archived_count}
  rescue
    error ->
      Logger.error("[PartitionManager] Failed to archive partitions", error: inspect(error))
      {:error, :partition_archival_failed}
  end

  @doc """
  Analyze partition health and performance.
  """
  def analyze_partition_health do
    stats =
      Enum.map(@partition_tables, fn table ->
        {table, get_partition_stats(table)}
      end)
      |> Enum.into(%{})

    {:ok, stats}
  rescue
    error ->
      Logger.error("[PartitionManager] Failed to analyze partition health", error: inspect(error))
      {:error, :health_check_failed}
  end

  # Create partitions for a specific table
  defp create_table_partitions(table, reference_date) do
    Enum.reduce(0..@months_ahead, 0, fn month_offset, created ->
      partition_date =
        reference_date
        |> DateTime.add(month_offset * 30, :day)
        |> DateTime.to_date()

      partition_name = partition_name(table, partition_date)

      if not partition_exists?(partition_name) do
        case create_partition(table, partition_name, partition_date) do
          :ok ->
            Logger.debug("[PartitionManager] Created partition: #{partition_name}")
            created + 1

          {:error, reason} ->
            Logger.warning("[PartitionManager] Failed to create partition: #{partition_name}",
              reason: reason
            )

            created
        end
      else
        created
      end
    end)
  end

  # Archive old partitions for a specific table
  defp archive_table_partitions(table, cutoff_date) do
    # Get list of partitions older than cutoff
    old_partitions = get_old_partitions(table, cutoff_date)

    Enum.reduce(old_partitions, 0, fn partition_name, archived ->
      case archive_partition(partition_name) do
        :ok ->
          Logger.debug("[PartitionManager] Archived partition: #{partition_name}")
          archived + 1

        {:error, reason} ->
          Logger.warning("[PartitionManager] Failed to archive partition: #{partition_name}",
            reason: reason
          )

          archived
      end
    end)
  end

  # Generate partition name
  defp partition_name(table, %Date{year: year, month: month}) do
    "#{table}_y#{year}_m#{String.pad_leading(to_string(month), 2, "0")}"
  end

  # Check if partition exists
  defp partition_exists?(partition_name) do
    query = """
    SELECT EXISTS (
      SELECT 1
      FROM pg_class c
      JOIN pg_namespace n ON n.oid = c.relnamespace
      WHERE c.relname = $1
      AND n.nspname = 'public'
      AND c.relkind = 'r'
    )
    """

    case Repo.query(query, [partition_name]) do
      {:ok, %{rows: [[exists]]}} -> exists
      _ -> false
    end
  end

  # Create a new partition
  defp create_partition(parent_table, partition_name, %Date{} = partition_date) do
    start_date = partition_date |> Date.beginning_of_month()

    end_date =
      partition_date
      |> Date.end_of_month()
      # Exclusive upper bound
      |> Date.add(1)

    query = """
    CREATE TABLE IF NOT EXISTS #{partition_name}
    PARTITION OF #{parent_table}
    FOR VALUES FROM ('#{start_date}') TO ('#{end_date}')
    """

    case Repo.query(query) do
      {:ok, _} ->
        # Create indexes on the partition
        create_partition_indexes(partition_name, parent_table)
        :ok

      {:error, error} ->
        Logger.error("[PartitionManager] Failed to create partition",
          partition: partition_name,
          error: inspect(error)
        )

        {:error, error}
    end
  end

  # Create indexes on a partition
  defp create_partition_indexes(partition_name, parent_table) do
    # Define indexes based on parent table
    indexes =
      case parent_table do
        "ai_drift_events" ->
          [
            "CREATE INDEX IF NOT EXISTS #{partition_name}_tenant_system_idx ON #{partition_name} (tenant_id, system_id)",
            "CREATE INDEX IF NOT EXISTS #{partition_name}_timestamp_idx ON #{partition_name} (timestamp DESC)",
            "CREATE INDEX IF NOT EXISTS #{partition_name}_event_type_idx ON #{partition_name} (event_type)"
          ]

        "ai_drift_detections" ->
          [
            "CREATE INDEX IF NOT EXISTS #{partition_name}_system_idx ON #{partition_name} (system_id)",
            "CREATE INDEX IF NOT EXISTS #{partition_name}_detected_at_idx ON #{partition_name} (detected_at DESC)",
            "CREATE INDEX IF NOT EXISTS #{partition_name}_magnitude_idx ON #{partition_name} (magnitude) WHERE magnitude > 0.5"
          ]

        "ai_drift_risk_scores" ->
          [
            "CREATE INDEX IF NOT EXISTS #{partition_name}_drift_idx ON #{partition_name} (drift_detection_id)",
            "CREATE INDEX IF NOT EXISTS #{partition_name}_severity_idx ON #{partition_name} (severity)",
            "CREATE INDEX IF NOT EXISTS #{partition_name}_calculated_at_idx ON #{partition_name} (calculated_at DESC)"
          ]

        _ ->
          []
      end

    Enum.each(indexes, fn index_query ->
      case Repo.query(index_query) do
        {:ok, _} ->
          :ok

        {:error, error} ->
          Logger.warning("[PartitionManager] Failed to create index",
            partition: partition_name,
            error: inspect(error)
          )
      end
    end)
  end

  # Get list of old partitions
  defp get_old_partitions(table, cutoff_date) do
    cutoff_string =
      cutoff_date
      |> DateTime.to_date()
      |> Date.to_string()
      |> String.replace("-", "")

    query = """
    SELECT c.relname
    FROM pg_class c
    JOIN pg_inherits i ON i.inhrelid = c.oid
    JOIN pg_class p ON p.oid = i.inhparent
    WHERE p.relname = $1
    AND c.relname < $2
    """

    case Repo.query(query, [table, "#{table}_#{cutoff_string}"]) do
      {:ok, %{rows: rows}} -> Enum.map(rows, fn [name] -> name end)
      _ -> []
    end
  end

  # Archive a partition (move to archive schema or detach)
  defp archive_partition(partition_name) do
    # For now, we'll just detach the partition
    # In production, you might want to move it to cold storage
    query = """
    ALTER TABLE #{String.split(partition_name, "_") |> Enum.take(3) |> Enum.join("_")}
    DETACH PARTITION #{partition_name}
    """

    case Repo.query(query) do
      {:ok, _} ->
        # Optionally drop the detached table or move to archive
        # For safety, we'll keep it but rename it
        rename_query = "ALTER TABLE #{partition_name} RENAME TO archived_#{partition_name}"

        case Repo.query(rename_query) do
          {:ok, _} -> :ok
          # Ignore rename errors
          {:error, _} -> :ok
        end

      {:error, error} ->
        Logger.error("[PartitionManager] Failed to archive partition",
          partition: partition_name,
          error: inspect(error)
        )

        {:error, error}
    end
  end

  # Get partition statistics
  defp get_partition_stats(table) do
    query = """
    SELECT
      c.relname as partition_name,
      pg_size_pretty(pg_total_relation_size(c.oid)) as size,
      n.nspname as schema_name,
      pg_stat_get_live_tuples(c.oid) as row_count
    FROM pg_class c
    JOIN pg_inherits i ON i.inhrelid = c.oid
    JOIN pg_class p ON p.oid = i.inhparent
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE p.relname = $1
    ORDER BY c.relname DESC
    """

    case Repo.query(query, [table]) do
      {:ok, %{rows: rows}} ->
        Enum.map(rows, fn [name, size, schema, count] ->
          %{
            name: name,
            size: size,
            schema: schema,
            row_count: count
          }
        end)

      _ ->
        []
    end
  end

  @doc """
  Manually trigger partition management.
  """
  def manage_now do
    %{}
    |> __MODULE__.new()
    |> Oban.insert()
  end

  @doc """
  Get current partition status for all tables.
  """
  def partition_status do
    Enum.map(@partition_tables, fn table ->
      stats = get_partition_stats(table)

      {table,
       %{
         partition_count: length(stats),
         total_rows: Enum.sum(Enum.map(stats, & &1.row_count)),
         partitions: stats
       }}
    end)
    |> Enum.into(%{})
  end
end
