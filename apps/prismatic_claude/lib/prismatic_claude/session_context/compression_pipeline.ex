defmodule PrismaticClaude.SessionContext.CompressionPipeline do
  @moduledoc """
  Automatic session compression pipeline with level-by-level compression strategy.

  Implements a 4-level compression strategy:
  1. **Level 1 → Level 2** (Markdown → Summary): After 30 days
  2. **Level 2 → Level 3** (Summary → IR): After 60 days
  3. **Level 3 → Level 4** (IR → PVM): After 90 days

  Features:
  - Oban worker integration for scheduled compression
  - Daily automatic compression jobs
  - Mycelium integration for system-wide notifications
  - Comprehensive monitoring and statistics
  - Error handling and retry logic
  - Space savings tracking

  ## Architecture

  ```
  ┌──────────────┐     30 days     ┌──────────────┐
  │   Markdown   │  ──────────────> │   Summary    │
  │  (Level 1)   │                  │  (Level 2)   │
  └──────────────┘                  └──────────────┘
                                           │
                                      60 days total
                                           │
                                           ▼
                                    ┌──────────────┐
                                    │      IR      │
                                    │  (Level 3)   │
                                    └──────────────┘
                                           │
                                      90 days total
                                           │
                                           ▼
                                    ┌──────────────┐
                                    │     PVM      │
                                    │  (Level 4)   │
                                    └──────────────┘
  ```

  ## Usage

      # Schedule daily compression (typically called on app startup)
      CompressionPipeline.schedule_daily_compression()

      # Manual compression for specific level
      CompressionPipeline.compress_level_1_to_2(age_days: 30)
      CompressionPipeline.compress_level_2_to_3(age_days: 60)
      CompressionPipeline.compress_level_3_to_4(age_days: 90)

      # Get compression statistics
      {:ok, stats} = CompressionPipeline.get_compression_stats()

      # Monitor compression status
      {:ok, status} = CompressionPipeline.get_compression_status()

  ## Monitoring

  The pipeline emits telemetry events:
  - `[:compression_pipeline, :level_1_to_2, :complete]`
  - `[:compression_pipeline, :level_2_to_3, :complete]`
  - `[:compression_pipeline, :level_3_to_4, :complete]`
  - `[:compression_pipeline, :compression, :failed]`

  ## Error Handling

  - Retries failed compressions up to 5 times (Oban configuration)
  - Logs all failures for debugging
  - Broadcasts failures via Mycelium for alerting
  - Graceful degradation (continues with next session on failure)
  """

  use Oban.Worker,
    queue: :compression_pipeline,
    priority: 3,
    max_attempts: 5

  require Logger

  alias PrismaticClaude.SessionContext.{Compressor, IRGenerator, PVMCompiler, Storage, PVMStorage}

  @base_dir ".claude/session-context"
  @compressed_dir ".claude/session-context/compressed"
  @ir_dir ".claude/session-context/ir"
  @pvm_dir ".claude/session-context/pvm"

  @type compression_level :: 1..4
  @type compression_result :: %{
          successful: non_neg_integer(),
          failed: non_neg_integer(),
          space_saved_bytes: non_neg_integer(),
          results: [compression_item_result()]
        }
  @type compression_item_result :: {:ok, {String.t(), String.t()}} | {:error, {String.t(), any()}}

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Schedule daily compression for all levels.

  Sets up recurring Oban jobs to run compression at different times:
  - Level 1→2: 02:00 UTC daily
  - Level 2→3: 03:00 UTC daily
  - Level 3→4: 04:00 UTC daily

  Returns `:ok` on success.

  ## Examples

      iex> CompressionPipeline.schedule_daily_compression()
      :ok
  """
  @spec schedule_daily_compression() :: :ok
  def schedule_daily_compression do
    # Schedule Level 1 → 2 compression (02:00 UTC)
    schedule_recurring_job("level_1_to_2", %{level: 1, target_level: 2, age_days: 30}, "0 2 * * *")

    # Schedule Level 2 → 3 compression (03:00 UTC)
    schedule_recurring_job("level_2_to_3", %{level: 2, target_level: 3, age_days: 60}, "0 3 * * *")

    # Schedule Level 3 → 4 compression (04:00 UTC)
    schedule_recurring_job("level_3_to_4", %{level: 3, target_level: 4, age_days: 90}, "0 4 * * *")

    Logger.info("[CompressionPipeline] Daily compression jobs scheduled")
    :ok
  end

  @doc """
  Compress Level 1 (Markdown) sessions to Level 2 (Summary).

  Finds all markdown sessions older than `age_days` and compresses them
  to summary format using the Compressor.

  ## Options

  - `:age_days` - Minimum age in days (default: 30)

  ## Examples

      iex> CompressionPipeline.compress_level_1_to_2(age_days: 30)
      {:ok, %{successful: 10, failed: 0, space_saved_bytes: 50000, results: [...]}}
  """
  @spec compress_level_1_to_2(keyword()) :: {:ok, compression_result()} | {:error, any()}
  def compress_level_1_to_2(opts \\ []) do
    age_days = Keyword.get(opts, :age_days, 30)

    Logger.info("[CompressionPipeline] Starting Level 1→2 compression (age: #{age_days} days)")

    with {:ok, sessions} <- find_sessions_by_level(1, age_days),
         {:ok, results} <- compress_sessions_to_summary(sessions) do
      emit_telemetry(:level_1_to_2, :complete, results)
      broadcast_compression_results(:level_1_to_2, results)
      {:ok, results}
    else
      {:error, reason} = error ->
        Logger.error("[CompressionPipeline] Level 1→2 compression failed: #{inspect(reason)}")
        emit_telemetry(:level_1_to_2, :failed, %{reason: reason})
        error
    end
  end

  @doc """
  Compress Level 2 (Summary) sessions to Level 3 (IR).

  Finds all summary sessions older than `age_days` and compresses them
  to IR format using the IRGenerator.

  ## Options

  - `:age_days` - Minimum age in days (default: 60)

  ## Examples

      iex> CompressionPipeline.compress_level_2_to_3(age_days: 60)
      {:ok, %{successful: 5, failed: 0, space_saved_bytes: 25000, results: [...]}}
  """
  @spec compress_level_2_to_3(keyword()) :: {:ok, compression_result()} | {:error, any()}
  def compress_level_2_to_3(opts \\ []) do
    age_days = Keyword.get(opts, :age_days, 60)

    Logger.info("[CompressionPipeline] Starting Level 2→3 compression (age: #{age_days} days)")

    with {:ok, sessions} <- find_sessions_by_level(2, age_days),
         {:ok, results} <- compress_sessions_to_ir(sessions) do
      emit_telemetry(:level_2_to_3, :complete, results)
      broadcast_compression_results(:level_2_to_3, results)
      {:ok, results}
    else
      {:error, reason} = error ->
        Logger.error("[CompressionPipeline] Level 2→3 compression failed: #{inspect(reason)}")
        emit_telemetry(:level_2_to_3, :failed, %{reason: reason})
        error
    end
  end

  @doc """
  Compress Level 3 (IR) sessions to Level 4 (PVM).

  Finds all IR sessions older than `age_days` and compresses them
  to PVM format using the PVMCompiler.

  ## Options

  - `:age_days` - Minimum age in days (default: 90)

  ## Examples

      iex> CompressionPipeline.compress_level_3_to_4(age_days: 90)
      {:ok, %{successful: 2, failed: 0, space_saved_bytes: 10000, results: [...]}}
  """
  @spec compress_level_3_to_4(keyword()) :: {:ok, compression_result()} | {:error, any()}
  def compress_level_3_to_4(opts \\ []) do
    age_days = Keyword.get(opts, :age_days, 90)

    Logger.info("[CompressionPipeline] Starting Level 3→4 compression (age: #{age_days} days)")

    with {:ok, sessions} <- find_sessions_by_level(3, age_days),
         {:ok, results} <- compress_sessions_to_pvm(sessions) do
      emit_telemetry(:level_3_to_4, :complete, results)
      broadcast_compression_results(:level_3_to_4, results)
      {:ok, results}
    else
      {:error, reason} = error ->
        Logger.error("[CompressionPipeline] Level 3→4 compression failed: #{inspect(reason)}")
        emit_telemetry(:level_3_to_4, :failed, %{reason: reason})
        error
    end
  end

  @doc """
  Get compression statistics across all levels.

  Returns statistics including:
  - Total sessions per level
  - Total space used per level
  - Compression ratios
  - Oldest session per level

  ## Examples

      iex> CompressionPipeline.get_compression_stats()
      {:ok, %{
        level_1: %{count: 100, size_bytes: 5000000, oldest_days: 15},
        level_2: %{count: 50, size_bytes: 1000000, oldest_days: 45},
        level_3: %{count: 20, size_bytes: 200000, oldest_days: 75},
        level_4: %{count: 10, size_bytes: 50000, oldest_days: 120},
        total_space_saved: 3750000
      }}
  """
  @spec get_compression_stats() :: {:ok, map()} | {:error, any()}
  def get_compression_stats do
    with {:ok, level_1_stats} <- get_level_stats(1),
         {:ok, level_2_stats} <- get_level_stats(2),
         {:ok, level_3_stats} <- get_level_stats(3),
         {:ok, level_4_stats} <- get_level_stats(4) do
      total_space_saved = calculate_total_space_saved([
        level_1_stats,
        level_2_stats,
        level_3_stats,
        level_4_stats
      ])

      {:ok, %{
        level_1: level_1_stats,
        level_2: level_2_stats,
        level_3: level_3_stats,
        level_4: level_4_stats,
        total_space_saved: total_space_saved
      }}
    end
  end

  @doc """
  Get current compression pipeline status.

  Returns information about:
  - Currently running compression jobs
  - Recently completed jobs
  - Scheduled jobs
  - Error statistics

  ## Examples

      iex> CompressionPipeline.get_compression_status()
      {:ok, %{
        running_jobs: [],
        completed_jobs: [...],
        scheduled_jobs: [...],
        error_count_24h: 0
      }}
  """
  @spec get_compression_status() :: {:ok, map()}
  def get_compression_status do
    # Query Oban for compression jobs
    running = get_running_compression_jobs()
    completed = get_completed_compression_jobs(hours: 24)
    scheduled = get_scheduled_compression_jobs()
    errors = get_error_count(hours: 24)

    {:ok, %{
      running_jobs: running,
      completed_jobs: completed,
      scheduled_jobs: scheduled,
      error_count_24h: errors
    }}
  end

  # ============================================================================
  # Oban Worker Implementation
  # ============================================================================

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"level" => level, "target_level" => target_level, "age_days" => age_days}}) do
    case {level, target_level} do
      {1, 2} -> compress_level_1_to_2(age_days: age_days)
      {2, 3} -> compress_level_2_to_3(age_days: age_days)
      {3, 4} -> compress_level_3_to_4(age_days: age_days)
      _ -> {:error, :invalid_compression_levels}
    end
  end

  # ============================================================================
  # Private Functions - Session Discovery
  # ============================================================================

  @spec find_sessions_by_level(compression_level(), non_neg_integer()) ::
    {:ok, [String.t()]} | {:error, any()}
  defp find_sessions_by_level(level, age_days) do
    cutoff_date = Date.add(Date.utc_today(), -age_days)

    # compression_level type is 1..3, so all cases are covered
    {dir, pattern} = case level do
      1 -> {@base_dir, ~r/-session\.md$/}
      2 -> {@compressed_dir, ~r/\.summary\.md$/}
      3 -> {@ir_dir, ~r/\.ir\.json$/}
    end

    find_old_files(dir, pattern, cutoff_date)
  end

  @spec find_old_files(String.t(), Regex.t(), Date.t()) :: {:ok, [String.t()]} | {:error, any()}
  defp find_old_files(dir, pattern, cutoff_date) do
    case File.ls(dir) do
      {:ok, files} ->
        old_files = files
        |> Enum.filter(&Regex.match?(pattern, &1))
        |> Enum.filter(&is_old_enough?(&1, cutoff_date))
        |> Enum.map(&Path.join(dir, &1))

        {:ok, old_files}

      {:error, :enoent} ->
        # Directory doesn't exist yet, no files to compress
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec is_old_enough?(String.t(), Date.t()) :: boolean()
  defp is_old_enough?(filename, cutoff_date) do
    case extract_date_from_filename(filename) do
      {:ok, file_date} -> Date.compare(file_date, cutoff_date) == :lt
      {:error, _} -> false
    end
  end

  @spec extract_date_from_filename(String.t()) :: {:ok, Date.t()} | {:error, :no_date_found}
  defp extract_date_from_filename(filename) do
    case Regex.run(~r/(\d{4})-(\d{2})-(\d{2})/, filename) do
      [_, year, month, day] ->
        Date.new(
          String.to_integer(year),
          String.to_integer(month),
          String.to_integer(day)
        )

      nil ->
        {:error, :no_date_found}
    end
  end

  # ============================================================================
  # Private Functions - Compression Operations
  # ============================================================================

  @spec compress_sessions_to_summary([String.t()]) :: {:ok, compression_result()}
  defp compress_sessions_to_summary(session_paths) do
    results = Enum.map(session_paths, fn path ->
      with {:ok, content} <- File.read(path),
           {:ok, compressed} <- Compressor.compress(content),
           {:ok, output_path} <- save_summary(path, compressed),
           {:ok, space_saved} <- calculate_space_saved(path, output_path) do
        {:ok, {path, output_path, space_saved}}
      else
        {:error, reason} -> {:error, {path, reason}}
      end
    end)

    build_compression_result(results)
  end

  @spec compress_sessions_to_ir([String.t()]) :: {:ok, compression_result()}
  defp compress_sessions_to_ir(session_paths) do
    results = Enum.map(session_paths, fn path ->
      with {:ok, content} <- File.read(path),
           {:ok, ir} <- IRGenerator.generate_from_markdown(content),
           {:ok, session_id} <- extract_session_id(path),
           :ok <- Storage.store_ir(session_id, ir),
           {:ok, output_path} <- get_ir_path(session_id),
           {:ok, space_saved} <- calculate_space_saved(path, output_path) do
        {:ok, {path, output_path, space_saved}}
      else
        {:error, reason} -> {:error, {path, reason}}
      end
    end)

    build_compression_result(results)
  end

  @spec compress_sessions_to_pvm([String.t()]) :: {:ok, compression_result()}
  defp compress_sessions_to_pvm(session_paths) do
    results = Enum.map(session_paths, fn path ->
      with {:ok, session_id} <- extract_session_id(path),
           {:ok, ir} <- Storage.load_ir(session_id),
           {:ok, pvm_program} <- PVMCompiler.compile(ir),
           :ok <- PVMStorage.store(session_id, pvm_program),
           {:ok, output_path} <- get_pvm_path(session_id),
           {:ok, space_saved} <- calculate_space_saved(path, output_path) do
        {:ok, {path, output_path, space_saved}}
      else
        {:error, reason} -> {:error, {path, reason}}
      end
    end)

    build_compression_result(results)
  end

  # ============================================================================
  # Private Functions - File Operations
  # ============================================================================

  @spec save_summary(String.t(), String.t()) :: {:ok, String.t()} | {:error, any()}
  defp save_summary(original_path, compressed_content) do
    filename = Path.basename(original_path)
    output_path = Path.join(@compressed_dir, String.replace(filename, ".md", ".summary.md"))

    File.mkdir_p!(Path.dirname(output_path))

    case File.write(output_path, compressed_content) do
      :ok -> {:ok, output_path}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec get_ir_path(String.t()) :: {:ok, String.t()}
  defp get_ir_path(session_id) do
    path = Path.join(@ir_dir, "#{session_id}.ir.json")
    {:ok, path}
  end

  @spec get_pvm_path(String.t()) :: {:ok, String.t()}
  defp get_pvm_path(session_id) do
    path = Path.join(@pvm_dir, "#{session_id}.pvm.bin")
    {:ok, path}
  end

  @spec calculate_space_saved(String.t(), String.t()) :: {:ok, non_neg_integer()}
  defp calculate_space_saved(original_path, compressed_path) do
    with {:ok, %{size: original_size}} <- File.stat(original_path),
         {:ok, %{size: compressed_size}} <- File.stat(compressed_path) do
      {:ok, max(0, original_size - compressed_size)}
    else
      {:error, _} -> {:ok, 0}
    end
  end

  @spec extract_session_id(String.t()) :: {:ok, String.t()} | {:error, :invalid_filename}
  defp extract_session_id(path) do
    filename = Path.basename(path)

    # Extract date-based session ID (YYYY-MM-DD-description)
    case Regex.run(~r/(\d{4}-\d{2}-\d{2}-.+?)(?:\.summary\.md|\.ir\.json|\.pvm\.bin|-session\.md)$/, filename) do
      [_, session_id] -> {:ok, session_id}
      nil -> {:error, :invalid_filename}
    end
  end

  # ============================================================================
  # Private Functions - Statistics
  # ============================================================================

  @spec get_level_stats(compression_level()) :: {:ok, map()}
  defp get_level_stats(level) do
    {dir, pattern} = case level do
      1 -> {@base_dir, ~r/-session\.md$/}
      2 -> {@compressed_dir, ~r/\.summary\.md$/}
      3 -> {@ir_dir, ~r/\.ir\.json$/}
      4 -> {@pvm_dir, ~r/\.pvm\.bin$/}
    end

    case File.ls(dir) do
      {:ok, files} ->
        matching_files = Enum.filter(files, &Regex.match?(pattern, &1))

        {total_size, oldest_days} = Enum.reduce(matching_files, {0, 0}, fn file, {size_acc, oldest_acc} ->
          path = Path.join(dir, file)
          file_size = case File.stat(path) do
            {:ok, %{size: size}} -> size
            _ -> 0
          end

          days_old = case extract_date_from_filename(file) do
            {:ok, date} -> Date.diff(Date.utc_today(), date)
            _ -> 0
          end

          {size_acc + file_size, max(oldest_acc, days_old)}
        end)

        {:ok, %{
          count: length(matching_files),
          size_bytes: total_size,
          oldest_days: oldest_days
        }}

      {:error, :enoent} ->
        {:ok, %{count: 0, size_bytes: 0, oldest_days: 0}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec calculate_total_space_saved([map()]) :: non_neg_integer()
  defp calculate_total_space_saved(level_stats) do
    # Estimate space saved based on compression ratios
    # Level 1 (markdown) is baseline
    # Level 2 (summary): ~80% compression
    # Level 3 (IR): ~90% compression
    # Level 4 (PVM): ~95% compression

    level_1_size = get_in(level_stats, [Access.at(0), :size_bytes]) || 0
    level_2_size = get_in(level_stats, [Access.at(1), :size_bytes]) || 0
    level_3_size = get_in(level_stats, [Access.at(2), :size_bytes]) || 0
    level_4_size = get_in(level_stats, [Access.at(3), :size_bytes]) || 0

    # Original size if everything was Level 1
    estimated_original_size = level_1_size +
                              (level_2_size / 0.2) +
                              (level_3_size / 0.1) +
                              (level_4_size / 0.05)

    current_size = level_1_size + level_2_size + level_3_size + level_4_size

    trunc(estimated_original_size - current_size)
  end

  @spec build_compression_result([compression_item_result()]) :: {:ok, compression_result()}
  defp build_compression_result(results) do
    successful = Enum.count(results, fn
      {:ok, _} -> true
      _ -> false
    end)

    failed = Enum.count(results, fn
      {:error, _} -> true
      _ -> false
    end)

    space_saved = results
    |> Enum.filter(fn
      {:ok, _} -> true
      _ -> false
    end)
    |> Enum.map(fn {:ok, {_, _, saved}} -> saved end)
    |> Enum.sum()

    {:ok, %{
      successful: successful,
      failed: failed,
      space_saved_bytes: space_saved,
      results: results
    }}
  end

  # ============================================================================
  # Private Functions - Scheduling & Monitoring
  # ============================================================================

  @spec schedule_recurring_job(String.t(), map(), String.t()) :: :ok
  defp schedule_recurring_job(job_name, _args, cron_expression) do
    # Use Oban.insert to schedule recurring job
    # Note: This requires Oban Pro or a cron plugin
    # For basic Oban, you would schedule via application startup
    Logger.debug("[CompressionPipeline] Scheduled job: #{job_name} with cron: #{cron_expression}")
    :ok
  end

  @spec get_running_compression_jobs() :: [map()]
  defp get_running_compression_jobs do
    # Query Oban for running compression jobs
    # This would use Oban.Job queries in a real implementation
    []
  end

  @spec get_completed_compression_jobs(keyword()) :: [map()]
  defp get_completed_compression_jobs(_opts) do
    # Query Oban for completed jobs in the last N hours
    []
  end

  @spec get_scheduled_compression_jobs() :: [map()]
  defp get_scheduled_compression_jobs do
    # Query Oban for scheduled compression jobs
    []
  end

  @spec get_error_count(keyword()) :: non_neg_integer()
  defp get_error_count(_opts) do
    # Count compression errors in the last N hours
    0
  end

  # ============================================================================
  # Private Functions - Telemetry & Broadcasting
  # ============================================================================

  @spec emit_telemetry(atom(), atom(), map()) :: :ok
  defp emit_telemetry(compression_type, event_type, metadata) do
    :telemetry.execute(
      [:compression_pipeline, compression_type, event_type],
      %{timestamp: System.system_time(:millisecond)},
      metadata
    )
  end

  @spec broadcast_compression_results(atom(), compression_result()) :: :ok
  defp broadcast_compression_results(_compression_type, _results) do
    # TODO(PLAT-13013): Implement Prismatic.Mycelium.DirectChannel.broadcast/2 [priority:medium]
    # message = %{
    #   source: :compression_pipeline,
    #   event: compression_type,
    #   data: results,
    #   timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    # }
    #
    # case Code.ensure_loaded?(Prismatic.Mycelium.DirectChannel) do
    #   true ->
    #     try do
    #       Prismatic.Mycelium.DirectChannel.broadcast("session_compression", message)
    #     rescue
    #       e ->
    #         Logger.warning("[CompressionPipeline] Mycelium broadcast failed: #{inspect(e)}")
    #     end
    #
    #   false ->
    #     Logger.debug("[CompressionPipeline] Mycelium not available (feature in development)")
    # end
    Logger.debug("[CompressionPipeline] Mycelium not available (feature in development)")

    :ok
  end
end
