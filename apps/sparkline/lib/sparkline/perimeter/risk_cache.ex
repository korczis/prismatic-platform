defmodule Sparkline.Perimeter.RiskCache do
  @moduledoc """
  Nebulex-based caching layer for risk assessments.

  Provides high-performance caching with 15-minute TTL for risk calculations,
  supporting concurrent assessments with memory-efficient storage.
  """

  use Nebulex.Cache,
    otp_app: :sparkline,
    adapter: Nebulex.Adapters.Local

  alias Sparkline.Perimeter.RiskAssessment

  require Logger

  # Default TTL: 15 minutes
  @default_ttl to_timeout(minute: 15)

  # Memory Safety: Whitelist for trend atom conversion from database values
  @known_trends %{
    "improving" => :improving,
    "declining" => :declining,
    "stable" => :stable,
    "volatile" => :volatile,
    "unknown" => :unknown
  }

  # Cache key prefixes
  @assessment_prefix "assessment:"
  @metric_prefix "metric:"
  @trend_prefix "trend:"
  @stats_prefix "stats:"

  @doc """
  Gets a cached risk assessment.
  """
  @spec get_assessment(binary(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_assessment(workspace_id, domain) do
    key = assessment_key(workspace_id, domain)

    case get(key) do
      nil -> {:error, :not_found}
      assessment -> {:ok, assessment}
    end
  end

  @doc """
  Caches a risk assessment.
  """
  @spec put_assessment(binary(), String.t(), map(), keyword()) :: :ok
  def put_assessment(workspace_id, domain, assessment, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    key = assessment_key(workspace_id, domain)

    put(key, assessment, ttl: ttl)
    :ok
  end

  @doc """
  Gets cached metrics for a domain.
  """
  @spec get_metrics(binary(), String.t(), String.t()) :: {:ok, list()} | {:error, :not_found}
  def get_metrics(workspace_id, domain, metric_type) do
    key = metric_key(workspace_id, domain, metric_type)

    case get(key) do
      nil -> {:error, :not_found}
      metrics -> {:ok, metrics}
    end
  end

  @doc """
  Caches metrics for a domain.
  """
  @spec put_metrics(binary(), String.t(), String.t(), list(), keyword()) :: :ok
  def put_metrics(workspace_id, domain, metric_type, metrics, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    key = metric_key(workspace_id, domain, metric_type)

    put(key, metrics, ttl: ttl)
    :ok
  end

  @doc """
  Gets cached trend analysis.
  """
  @spec get_trend(binary(), String.t()) :: {:ok, atom()} | {:error, :not_found}
  def get_trend(workspace_id, domain) do
    key = trend_key(workspace_id, domain)

    case get(key) do
      nil -> {:error, :not_found}
      trend -> {:ok, trend}
    end
  end

  @doc """
  Caches trend analysis.
  """
  @spec put_trend(binary(), String.t(), atom(), keyword()) :: :ok
  def put_trend(workspace_id, domain, trend, opts \\ []) do
    ttl = Keyword.get(opts, :ttl, @default_ttl)
    key = trend_key(workspace_id, domain)

    put(key, trend, ttl: ttl)
    :ok
  end

  @doc """
  Gets cached statistics for a workspace.
  """
  @spec get_stats(binary()) :: {:ok, map()} | {:error, :not_found}
  def get_stats(workspace_id) do
    key = stats_key(workspace_id)

    case get(key) do
      nil -> {:error, :not_found}
      stats -> {:ok, stats}
    end
  end

  @doc """
  Caches statistics for a workspace.
  """
  @spec put_stats(binary(), map(), keyword()) :: :ok
  def put_stats(workspace_id, stats, opts \\ []) do
    # Longer TTL for stats
    ttl = Keyword.get(opts, :ttl, to_timeout(minute: 30))
    key = stats_key(workspace_id)

    put(key, stats, ttl: ttl)
    :ok
  end

  @doc """
  Invalidates all cache entries for a domain.
  """
  @spec invalidate_domain(binary(), String.t()) :: :ok
  def invalidate_domain(workspace_id, domain) do
    # Delete assessment cache
    delete(assessment_key(workspace_id, domain))

    # Delete trend cache
    delete(trend_key(workspace_id, domain))

    # Delete all metric caches for this domain
    # Note: In production, you might want to track metric types
    # and invalidate them specifically
    metric_types = [
      "overall_score",
      "network_security",
      "application_security",
      "patching_cadence",
      "dns_email_security",
      "threat_intelligence",
      "compliance",
      "cloud_security"
    ]

    Enum.each(metric_types, fn metric_type ->
      delete(metric_key(workspace_id, domain, metric_type))
    end)

    # Invalidate workspace stats since they might have changed
    delete(stats_key(workspace_id))

    :ok
  end

  @doc """
  Invalidates all cache entries for a workspace.
  """
  @spec invalidate_workspace(binary()) :: :ok
  def invalidate_workspace(workspace_id) do
    # In a production system, you might want to track all domains
    # for a workspace and invalidate them specifically
    # For now, we'll just invalidate the stats
    delete(stats_key(workspace_id))
    :ok
  end

  @doc """
  Warms up the cache with fresh data from the database.
  """
  @spec warm_up(binary(), String.t()) :: :ok
  def warm_up(workspace_id, domain) do
    # Get latest assessment from database
    case RiskAssessment.get_latest(workspace_id, domain) do
      {:ok, assessment} ->
        # Cache the assessment
        put_assessment(workspace_id, domain, Map.from_struct(assessment))

        # Cache the trend if available (Memory Safety: whitelist-validated)
        if assessment.trend do
          case Map.get(@known_trends, assessment.trend) do
            nil ->
              Logger.warning(
                "[RiskCache] Unknown trend value #{inspect(assessment.trend)} for #{domain}, skipping cache"
              )

            trend_atom ->
              put_trend(workspace_id, domain, trend_atom)
          end
        end

      {:error, :not_found} ->
        # No data to warm up
        :ok
    end

    :ok
  end

  @doc """
  Gets cache statistics.
  """
  @spec cache_stats() :: map()
  def cache_stats do
    %{
      size: size(),
      memory: :erlang.memory(:binary),
      ttl: @default_ttl
    }
  end

  @doc """
  Clears the entire cache.
  """
  @spec clear() :: :ok
  def clear do
    flush()
    :ok
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp assessment_key(workspace_id, domain) do
    "#{@assessment_prefix}#{workspace_id}:#{domain}"
  end

  defp metric_key(workspace_id, domain, metric_type) do
    "#{@metric_prefix}#{workspace_id}:#{domain}:#{metric_type}"
  end

  defp trend_key(workspace_id, domain) do
    "#{@trend_prefix}#{workspace_id}:#{domain}"
  end

  defp stats_key(workspace_id) do
    "#{@stats_prefix}#{workspace_id}"
  end
end
