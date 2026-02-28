defmodule PrismaticMycelialNx.Cache.ComputationalCache.Stats do
  @moduledoc """
  Statistics tracking for computational cache.

  Tracks cache performance metrics including hits, misses, puts,
  invalidations, and derived statistics like hit rate.

  ## Tracked Metrics

  - **hits**: Number of cache hits
  - **misses**: Number of cache misses
  - **puts**: Number of put operations
  - **invalidations**: Number of invalidation operations
  - **l1_hits**: L1 cache hits
  - **l2_hits**: L2 cache hits
  - **l3_hits**: L3 cache hits
  - **compression_saves**: Bytes saved by compression

  ## Derived Metrics

  - **hit_rate**: hits / (hits + misses)
  - **throughput**: operations per second
  - **uptime_seconds**: Time since cache started

  ## Usage

      stats = Stats.new()
      stats = Stats.record_hit(stats, :l1)
      stats = Stats.record_miss(stats)

      computed = Stats.compute(stats, cache_state)
      computed.hit_rate
      # => 0.85
  """

  @type t :: %__MODULE__{
          hits: non_neg_integer(),
          misses: non_neg_integer(),
          puts: non_neg_integer(),
          invalidations: non_neg_integer(),
          l1_hits: non_neg_integer(),
          l2_hits: non_neg_integer(),
          l3_hits: non_neg_integer(),
          compression_saves: non_neg_integer(),
          started_at: DateTime.t() | nil
        }

  defstruct hits: 0,
            misses: 0,
            puts: 0,
            invalidations: 0,
            l1_hits: 0,
            l2_hits: 0,
            l3_hits: 0,
            compression_saves: 0,
            started_at: nil

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Creates a new stats struct with current timestamp.

  ## Examples

      stats = Stats.new()
      stats.started_at
      # => ~U[2025-01-26 10:30:00Z]
  """
  @spec new() :: t()
  def new do
    %__MODULE__{started_at: DateTime.utc_now() |> DateTime.truncate(:second)}
  end

  @doc """
  Records a cache hit.

  ## Parameters

  - `stats` - Current stats
  - `level` - Cache level that had the hit (optional)

  ## Examples

      stats = Stats.record_hit(stats)
      stats = Stats.record_hit(stats, :l1)
  """
  @spec record_hit(t(), atom()) :: t()
  def record_hit(stats, level \\ nil) do
    stats = %{stats | hits: stats.hits + 1}

    case level do
      :l1 -> %{stats | l1_hits: stats.l1_hits + 1}
      :l2 -> %{stats | l2_hits: stats.l2_hits + 1}
      :l3 -> %{stats | l3_hits: stats.l3_hits + 1}
      _ -> stats
    end
  end

  @doc """
  Records a cache miss.

  ## Examples

      stats = Stats.record_miss(stats)
  """
  @spec record_miss(t()) :: t()
  def record_miss(stats) do
    %{stats | misses: stats.misses + 1}
  end

  @doc """
  Records a put operation.

  ## Examples

      stats = Stats.record_put(stats)
  """
  @spec record_put(t()) :: t()
  def record_put(stats) do
    %{stats | puts: stats.puts + 1}
  end

  @doc """
  Records an invalidation operation.

  ## Examples

      stats = Stats.record_invalidation(stats)
  """
  @spec record_invalidation(t()) :: t()
  def record_invalidation(stats) do
    %{stats | invalidations: stats.invalidations + 1}
  end

  @doc """
  Records compression savings.

  ## Parameters

  - `stats` - Current stats
  - `bytes_saved` - Number of bytes saved by compression

  ## Examples

      stats = Stats.record_compression(stats, 1024)
  """
  @spec record_compression(t(), non_neg_integer()) :: t()
  def record_compression(stats, bytes_saved) do
    %{stats | compression_saves: stats.compression_saves + bytes_saved}
  end

  @doc """
  Computes derived statistics.

  ## Parameters

  - `stats` - Current stats
  - `state` - Cache state (optional, for additional metrics)

  ## Returns

  Map with all statistics including derived metrics.

  ## Examples

      computed = Stats.compute(stats, state)
      computed.hit_rate
      # => 0.85
  """
  @spec compute(t(), term()) :: map()
  def compute(stats, _state \\ nil) do
    total_requests = stats.hits + stats.misses

    hit_rate =
      if total_requests > 0 do
        Float.round(stats.hits / total_requests * 100, 2)
      else
        0.0
      end

    uptime_seconds =
      if stats.started_at do
        DateTime.diff(DateTime.utc_now(), stats.started_at)
      else
        0
      end

    throughput =
      if uptime_seconds > 0 do
        Float.round((stats.hits + stats.misses + stats.puts) / uptime_seconds, 2)
      else
        0.0
      end

    %{
      # Raw counters
      hits: stats.hits,
      misses: stats.misses,
      puts: stats.puts,
      invalidations: stats.invalidations,

      # Level-specific hits
      l1_hits: stats.l1_hits,
      l2_hits: stats.l2_hits,
      l3_hits: stats.l3_hits,

      # Compression
      compression_saves_bytes: stats.compression_saves,

      # Derived metrics
      hit_rate: hit_rate,
      miss_rate: 100.0 - hit_rate,
      total_requests: total_requests,
      throughput_per_second: throughput,
      uptime_seconds: uptime_seconds,

      # Level distribution
      l1_hit_rate: if(stats.hits > 0, do: Float.round(stats.l1_hits / stats.hits * 100, 2), else: 0.0),
      l2_hit_rate: if(stats.hits > 0, do: Float.round(stats.l2_hits / stats.hits * 100, 2), else: 0.0),
      l3_hit_rate: if(stats.hits > 0, do: Float.round(stats.l3_hits / stats.hits * 100, 2), else: 0.0),

      # Timestamps
      started_at: stats.started_at,
      computed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Resets all statistics.

  ## Examples

      stats = Stats.reset(stats)
  """
  @spec reset(t()) :: t()
  def reset(_stats) do
    new()
  end

  @doc """
  Merges two stats structs (for distributed aggregation).

  ## Parameters

  - `stats1` - First stats
  - `stats2` - Second stats

  ## Returns

  Merged stats with summed counters.

  ## Examples

      merged = Stats.merge(node1_stats, node2_stats)
  """
  @spec merge(t(), t()) :: t()
  def merge(stats1, stats2) do
    %__MODULE__{
      hits: stats1.hits + stats2.hits,
      misses: stats1.misses + stats2.misses,
      puts: stats1.puts + stats2.puts,
      invalidations: stats1.invalidations + stats2.invalidations,
      l1_hits: stats1.l1_hits + stats2.l1_hits,
      l2_hits: stats1.l2_hits + stats2.l2_hits,
      l3_hits: stats1.l3_hits + stats2.l3_hits,
      compression_saves: stats1.compression_saves + stats2.compression_saves,
      started_at: earlier_timestamp(stats1.started_at, stats2.started_at)
    }
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp earlier_timestamp(nil, ts2), do: ts2
  defp earlier_timestamp(ts1, nil), do: ts1

  defp earlier_timestamp(ts1, ts2) do
    if DateTime.compare(ts1, ts2) == :lt, do: ts1, else: ts2
  end
end
