defmodule Prismatic.Memory.Decay do
  @moduledoc """
  Temporal memory decay system for maintaining relevance and scalability.

  Implements time-based relevance decay with multiple factors:
  - **Recency**: Recent memories have higher scores
  - **Access frequency**: Frequently accessed memories decay slower
  - **Agent importance**: Important agents' memories decay slower
  - **Content relevance**: Higher-scoring content decays slower

  ## Decay Algorithm

  The decay score is calculated as:

      new_score = current_score * time_factor * access_factor * importance_factor

  Where each factor is calculated based on memory characteristics:

  - `time_factor`: Exponential decay based on age (0.99^days_old)
  - `access_factor`: Logarithmic boost for frequently accessed memories
  - `importance_factor`: Agent-specific weighting based on priority/role

  ## Configuration

  Default decay parameters can be configured via application config:

      config :prismatic, Prismatic.Memory.Decay,
        time_decay_rate: 0.99,
        access_boost_factor: 0.1,
        importance_weights: %{
          critical: 1.0,
          high: 0.95,
          normal: 0.9,
          low: 0.8
        },
        min_score_threshold: 0.1,
        decay_interval: :timer.hours(1)

  ## Examples

      # Apply decay to specific memory
      {:ok, result} = Decay.apply_decay("memory-123")

      # Apply decay with custom factors
      {:ok, result} = Decay.apply_decay("memory-123",
        time_factor: 0.95,
        access_factor: 0.8
      )

      # Perform bulk decay operation
      {:ok, results} = Decay.apply_bulk_decay(memory_ids)

      # Start periodic decay scheduler
      {:ok, pid} = Decay.Scheduler.start_link()
  """

  require Logger
  import Ecto.Query, warn: false
  alias Prismatic.LLM.MemoryManager
  alias Prismatic.Repo
  alias PrismaticCore.Schema.LLM.Memory

  @default_config %{
    time_decay_rate: 0.99,
    access_boost_factor: 0.1,
    importance_weights: %{
      critical: 1.0,
      high: 0.95,
      normal: 0.9,
      low: 0.8
    },
    min_score_threshold: 0.1,
    max_age_days: 365
  }

  @doc """
  Apply temporal decay to a specific memory.

  ## Parameters
  - `memory_id` - The memory identifier to decay
  - `options` - Decay configuration options

  ## Options
  - `:time_factor` - Override time decay factor
  - `:access_factor` - Override access frequency factor
  - `:importance_factor` - Override importance weighting
  - `:min_score` - Minimum score threshold (memories below this are purged)
  - `:dry_run` - If true, return calculation without applying changes

  ## Returns
  - `{:ok, decay_result}` on success with scores and metadata
  - `{:error, :not_found}` if memory doesn't exist
  - `{:error, reason}` on other failures
  """
  @spec apply_decay(String.t() | integer(), keyword()) :: {:ok, map()} | {:error, term()}
  def apply_decay(memory_id, options \\ []) do
    config = get_config()

    with {:ok, memory} <- get_memory_by_id(memory_id),
         {:ok, factors} <- calculate_decay_factors(memory, config, options),
         {:ok, new_score} <- calculate_new_score(memory.score, factors),
         {:ok, result} <- apply_decay_result(memory, new_score, factors, options) do
      Logger.debug("Applied decay to memory #{memory_id}: #{memory.score} -> #{new_score}")
      {:ok, result}
    else
      {:error, :not_found} ->
        Logger.warning("Memory #{memory_id} not found for decay")
        {:error, :not_found}

      {:error, reason} = error ->
        Logger.error("Failed to apply decay to memory #{memory_id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Apply decay to multiple memories in bulk for efficiency.

  ## Parameters
  - `memory_ids` - List of memory identifiers
  - `options` - Decay configuration options

  ## Options
  - Same as `apply_decay/2`
  - `:batch_size` - Number of memories to process per batch (default: 100)
  - `:parallel` - Whether to process batches in parallel (default: true)

  ## Returns
  - `{:ok, bulk_result}` with success/failure counts and details
  - `{:error, reason}` on configuration or system failure
  """
  @spec apply_bulk_decay(list(), keyword()) :: {:ok, map()} | {:error, term()}
  def apply_bulk_decay(memory_ids, options \\ []) when is_list(memory_ids) do
    batch_size = Keyword.get(options, :batch_size, 100)
    parallel = Keyword.get(options, :parallel, true)

    batches = Enum.chunk_every(memory_ids, batch_size)
    start_time = System.monotonic_time(:millisecond)

    results =
      if parallel do
        batches
        |> Task.async_stream(&process_decay_batch(&1, options),
          max_concurrency: 4,
          timeout: 30_000
        )
        |> Enum.to_list()
      else
        Enum.map(batches, &{:ok, process_decay_batch(&1, options)})
      end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    summary = summarize_bulk_results(results, memory_ids, duration)

    Logger.info(
      "Bulk decay completed: #{summary.successful}/#{summary.total} memories processed in #{duration}ms"
    )

    {:ok, summary}
  end

  @doc """
  Apply decay to all memories for a specific agent.

  ## Parameters
  - `agent_id` - Agent identifier
  - `options` - Decay configuration options

  ## Returns
  - `{:ok, agent_decay_result}` on success
  - `{:error, reason}` on failure
  """
  @spec apply_agent_decay(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def apply_agent_decay(agent_id, options \\ []) do
    with {:ok, memory_ids} <- get_agent_memory_ids(agent_id),
         {:ok, bulk_result} <- apply_bulk_decay(memory_ids, options) do
      {:ok, Map.put(bulk_result, :agent_id, agent_id)}
    end
  end

  @doc """
  Purge memories below minimum score threshold.

  ## Parameters
  - `options` - Purge configuration options

  ## Options
  - `:threshold` - Minimum score to keep (default: 0.1)
  - `:max_age_days` - Maximum age in days (default: 365)
  - `:dry_run` - If true, return count without deleting
  - `:agent_id` - Limit purge to specific agent (optional)

  ## Returns
  - `{:ok, purge_result}` with count of purged memories
  - `{:error, reason}` on failure
  """
  @spec purge_low_score_memories(keyword()) :: {:ok, map()} | {:error, term()}
  def purge_low_score_memories(options \\ []) do
    config = get_config()
    threshold = Keyword.get(options, :threshold, config.min_score_threshold)
    max_age_days = Keyword.get(options, :max_age_days, config.max_age_days)
    dry_run = Keyword.get(options, :dry_run, false)
    agent_id = Keyword.get(options, :agent_id)

    cutoff_date =
      DateTime.utc_now()
      |> DateTime.add(-max_age_days * 24 * 60 * 60, :second)
      |> DateTime.truncate(:second)

    query = build_purge_query(threshold, cutoff_date, agent_id)

    if dry_run do
      count = Repo.aggregate(query, :count, :id)

      Function.identity(
        {:ok, %{would_purge: count, threshold: threshold, max_age_days: max_age_days}}
      )
    else
      {deleted_count, _} = Repo.delete_all(query)
      Logger.info("Purged #{deleted_count} low-score memories (threshold: #{threshold})")

      Function.identity(
        {:ok, %{purged: deleted_count, threshold: threshold, max_age_days: max_age_days}}
      )
    end
  end

  @doc """
  Get decay statistics and health metrics.

  ## Returns
  - `{:ok, statistics}` containing memory counts, score distributions, and health metrics
  """
  @spec get_statistics() :: {:ok, map()}
  def get_statistics do
    with {:ok, total_memories} <- count_total_memories(),
         {:ok, score_distribution} <- get_score_distribution(),
         {:ok, age_distribution} <- get_age_distribution(),
         {:ok, access_patterns} <- get_access_patterns(),
         {:ok, health_metrics} <- calculate_health_metrics() do
      {:ok,
       %{
         total_memories: total_memories,
         score_distribution: score_distribution,
         age_distribution: age_distribution,
         access_patterns: access_patterns,
         health_metrics: health_metrics,
         timestamp: DateTime.utc_now()
       }}
    end
  end

  @doc """
  Perform maintenance operations for the decay system.

  ## Options
  - `:auto_decay` - Apply decay to eligible memories (default: true)
  - `:auto_purge` - Purge low-score memories (default: true)
  - `:update_statistics` - Update cached statistics (default: true)

  ## Returns
  - `{:ok, maintenance_result}` on success
  - `{:error, reason}` on failure
  """
  @spec perform_maintenance(keyword()) :: {:ok, map()} | {:error, term()}
  def perform_maintenance(options \\ []) do
    start_time = System.monotonic_time(:millisecond)
    results = %{}

    results =
      if Keyword.get(options, :auto_decay, true) do
        case apply_scheduled_decay() do
          {:ok, decay_result} -> Map.put(results, :decay, decay_result)
          {:error, reason} -> Map.put(results, :decay, {:error, reason})
        end
      else
        results
      end

    results =
      if Keyword.get(options, :auto_purge, true) do
        case purge_low_score_memories() do
          {:ok, purge_result} -> Map.put(results, :purge, purge_result)
          {:error, reason} -> Map.put(results, :purge, {:error, reason})
        end
      else
        results
      end

    results =
      if Keyword.get(options, :update_statistics, true) do
        case get_statistics() do
          {:ok, stats} -> Map.put(results, :statistics, stats)
          {:error, reason} -> Map.put(results, :statistics, {:error, reason})
        end
      else
        results
      end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    Logger.info("Memory decay maintenance completed in #{duration}ms")
    Function.identity({:ok, Map.put(results, :duration_ms, duration)})
  end

  ## Private Functions

  defp get_config do
    Application.get_env(:prismatic, __MODULE__, @default_config)
    |> Enum.into(@default_config)
  end

  defp get_memory_by_id(memory_id) do
    case Repo.get(Memory, memory_id) do
      nil -> {:error, :not_found}
      memory -> {:ok, memory}
    end
  end

  defp calculate_decay_factors(memory, config, options) do
    time_factor =
      options[:time_factor] || calculate_time_factor(memory.updated_at, config)

    access_factor =
      options[:access_factor] || calculate_access_factor(memory, config)

    importance_factor =
      options[:importance_factor] || calculate_importance_factor(memory, config)

    {:ok,
     %{
       time: time_factor,
       access: access_factor,
       importance: importance_factor
     }}
  end

  defp calculate_time_factor(last_updated, config) do
    now = DateTime.utc_now()
    days_old = DateTime.diff(now, last_updated, :day)

    # Exponential decay: score * (decay_rate ^ days_old)
    :math.pow(config.time_decay_rate, days_old)
  end

  defp calculate_access_factor(memory, config) do
    # Get access count from metadata or default to 0
    access_count = get_in(memory.metadata, ["access_count"]) || 0

    # Logarithmic boost for frequently accessed memories
    # access_factor = 1 + boost_factor * log(1 + access_count)
    1 + config.access_boost_factor * :math.log(1 + access_count)
  end

  defp calculate_importance_factor(memory, config) do
    # Get agent importance from metadata or default to normal
    agent_priority = get_in(memory.metadata, ["agent_priority"]) || :normal

    # Safe atom conversion using predefined map
    agent_priority =
      case agent_priority do
        priority when is_atom(priority) -> priority
        "critical" -> :critical
        "high" -> :high
        "normal" -> :normal
        "low" -> :low
        _ -> :normal
      end

    Map.get(config.importance_weights, agent_priority, config.importance_weights.normal)
  end

  defp calculate_new_score(current_score, factors) do
    new_score = current_score * factors.time * factors.access * factors.importance
    new_score = max(0.0, min(1.0, new_score))
    {:ok, new_score}
  end

  defp apply_decay_result(memory, new_score, factors, options) do
    dry_run = Keyword.get(options, :dry_run, false)
    min_score = Keyword.get(options, :min_score, get_config().min_score_threshold)

    result = %{
      memory_id: memory.id,
      old_score: memory.score,
      new_score: new_score,
      factors: factors,
      should_purge: new_score < min_score,
      dry_run: dry_run
    }

    if dry_run do
      {:ok, result}
    else
      if new_score < min_score do
        # Memory below threshold - purge it
        case Repo.delete(memory) do
          {:ok, _} ->
            {:ok, Map.put(result, :action, :purged)}

          {:error, reason} ->
            {:error, reason}
        end
      else
        # Update memory score
        case MemoryManager.update_memory_score(memory.id, new_score) do
          {:ok, _} ->
            {:ok, Map.put(result, :action, :updated)}

          {:error, reason} ->
            {:error, reason}
        end
      end
    end
  end

  defp process_decay_batch(memory_ids, options) do
    results =
      Enum.map(memory_ids, fn memory_id ->
        case apply_decay(memory_id, options) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, {memory_id, reason}}
        end
      end)

    {successes, failures} =
      Enum.split_with(results, fn
        {:ok, _} -> true
        {:error, _} -> false
      end)

    %{
      successful: length(successes),
      failed: length(failures),
      failures: Enum.map(failures, fn {:error, error} -> error end)
    }
  end

  defp summarize_bulk_results(batch_results, memory_ids, duration) do
    total_count = length(memory_ids)

    {successful_count, failed_count, all_failures} =
      Enum.reduce(batch_results, {0, 0, []}, fn
        {:ok, %{successful: s, failed: f, failures: fails}}, {acc_s, acc_f, acc_fails} ->
          {acc_s + s, acc_f + f, acc_fails ++ fails}

        _, {acc_s, acc_f, acc_fails} ->
          {acc_s, acc_f + 1, [{:batch_error, "Batch processing failed"} | acc_fails]}
      end)

    %{
      total: total_count,
      successful: successful_count,
      failed: failed_count,
      failures: all_failures,
      duration_ms: duration,
      success_rate: if(total_count > 0, do: successful_count / total_count, else: 0.0)
    }
  end

  defp get_agent_memory_ids(agent_id) do
    memory_ids =
      Memory
      |> where([m], m.agent_id == ^agent_id)
      |> select([m], m.id)
      |> limit(1000)
      |> Repo.all()

    {:ok, memory_ids}
  end

  defp build_purge_query(threshold, cutoff_date, agent_id) do
    query =
      Memory
      |> where([m], m.score < ^threshold)
      |> where([m], m.updated_at < ^cutoff_date)

    if agent_id do
      where(query, [m], m.agent_id == ^agent_id)
    else
      query
    end
  end

  defp apply_scheduled_decay do
    # Find memories eligible for decay (not updated in last hour)
    cutoff_time =
      DateTime.utc_now()
      |> DateTime.add(-1, :hour)
      |> DateTime.truncate(:second)

    memory_ids =
      Memory
      |> where([m], m.updated_at < ^cutoff_time)
      |> select([m], m.id)
      # Process in chunks
      |> limit(1000)
      |> Repo.all()

    Function.identity(apply_bulk_decay(memory_ids))
  end

  defp count_total_memories do
    count = Repo.aggregate(Memory, :count, :id)
    {:ok, count}
  end

  defp get_score_distribution do
    ranges = [
      {0.0, 0.2, "very_low"},
      {0.2, 0.4, "low"},
      {0.4, 0.6, "medium"},
      {0.6, 0.8, "high"},
      {0.8, 1.0, "very_high"}
    ]

    distribution =
      Enum.map(ranges, fn {min_score, max_score, label} ->
        count =
          Memory
          |> where([m], m.score >= ^min_score and m.score < ^max_score)
          |> Repo.aggregate(:count, :id)

        {label, count}
      end)
      |> Enum.into(%{})

    {:ok, distribution}
  end

  defp get_age_distribution do
    now = DateTime.utc_now()

    ranges = [
      {0, 1, "today"},
      {1, 7, "this_week"},
      {7, 30, "this_month"},
      {30, 90, "last_3_months"},
      {90, 365, "last_year"},
      {365, 999_999, "older"}
    ]

    distribution =
      Enum.map(ranges, fn {min_days, max_days, label} ->
        min_date = DateTime.add(now, -max_days * 24 * 60 * 60, :second)
        max_date = DateTime.add(now, -min_days * 24 * 60 * 60, :second)

        count =
          Memory
          |> where([m], m.inserted_at >= ^min_date and m.inserted_at < ^max_date)
          |> Repo.aggregate(:count, :id)

        {label, count}
      end)
      |> Enum.into(%{})

    {:ok, distribution}
  end

  defp get_access_patterns do
    # Get average access count from metadata
    avg_access =
      Memory
      |> select([m], fragment("AVG(COALESCE((metadata->>'access_count')::int, 0))"))
      |> Repo.one() || 0

    most_accessed =
      Memory
      |> select([m], %{
        id: m.id,
        agent_id: m.agent_id,
        access_count: fragment("COALESCE((metadata->>'access_count')::int, 0)")
      })
      |> order_by([m], desc: fragment("COALESCE((metadata->>'access_count')::int, 0)"))
      |> limit(10)
      |> Repo.all()

    {:ok,
     %{
       average_access_count: avg_access,
       most_accessed: most_accessed
     }}
  end

  defp calculate_health_metrics do
    config = get_config()

    with {:ok, total_count} <- count_total_memories(),
         {:ok, low_score_count} <- count_low_score_memories(config.min_score_threshold),
         {:ok, old_memories_count} <- count_old_memories(config.max_age_days) do
      health_score =
        calculate_overall_health_score(total_count, low_score_count, old_memories_count)

      {:ok,
       %{
         total_memories: total_count,
         low_score_memories: low_score_count,
         old_memories: old_memories_count,
         health_score: health_score,
         health_status: health_status_from_score(health_score)
       }}
    end
  end

  defp count_low_score_memories(threshold) do
    count =
      Memory
      |> where([m], m.score < ^threshold)
      |> Repo.aggregate(:count, :id)

    {:ok, count}
  end

  defp count_old_memories(max_age_days) do
    cutoff_date =
      DateTime.utc_now()
      |> DateTime.add(-max_age_days * 24 * 60 * 60, :second)
      |> DateTime.truncate(:second)

    count =
      Memory
      |> where([m], m.updated_at < ^cutoff_date)
      |> Repo.aggregate(:count, :id)

    {:ok, count}
  end

  defp calculate_overall_health_score(total, low_score, old) do
    if total == 0 do
      1.0
    else
      low_score_ratio = low_score / total
      old_ratio = old / total

      # Health score decreases with high ratios of low-score and old memories
      health = 1.0 - (low_score_ratio * 0.6 + old_ratio * 0.4)
      max(0.0, min(1.0, health))
    end
  end

  defp health_status_from_score(score) when score >= 0.8, do: :excellent
  defp health_status_from_score(score) when score >= 0.6, do: :good
  defp health_status_from_score(score) when score >= 0.4, do: :fair
  defp health_status_from_score(score) when score >= 0.2, do: :poor
  defp health_status_from_score(_), do: :critical
end
