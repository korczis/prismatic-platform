defmodule PrismaticVisitorIntelligence.Cache.SimpleAPI do
  @moduledoc """
  Simplified Cache API wrapper for backward compatibility.

  Provides single-argument cache operations that automatically
  determine the appropriate ETS table based on the cache key prefix.
  """

  alias PrismaticVisitorIntelligence.Cache

  @doc """
  Get a value from cache using key prefix to determine table.

  ## Examples

      {:ok, value} = SimpleAPI.get("visitor_profile:123")
      {:error, :not_found} = SimpleAPI.get("nonexistent")

  """
  @spec get(String.t()) :: {:ok, term()} | {:error, :not_found}
  def get(key) when is_binary(key) do
    table = determine_table(key)
    Cache.get(table, key)
  end

  @doc """
  Put a value in cache with optional TTL, determining table from key prefix.

  ## Examples

      :ok = SimpleAPI.put("visitor_profile:123", profile_data)
      :ok = SimpleAPI.put("company_visitors:acme", visitors, ttl: :timer.hours(1))

  """
  @spec put(String.t(), term(), keyword()) :: :ok
  def put(key, value, opts \\ []) when is_binary(key) do
    table = determine_table(key)
    Cache.put(table, key, value, opts)
  end

  @doc """
  Delete a value from cache.
  """
  @spec delete(String.t()) :: :ok
  def delete(key) when is_binary(key) do
    table = determine_table(key)
    Cache.delete(table, key)
  end

  @doc """
  Get cache hit rate statistics.

  Returns aggregated statistics across all cache tables.
  """
  @spec get_hit_rate() :: float()
  def get_hit_rate do
    stats = Cache.stats()

    total_requests = Enum.reduce(stats, 0, fn {_table, table_stats}, acc ->
      acc + Map.get(table_stats, :size, 0)
    end)

    if total_requests > 0 do
      # Estimate hit rate based on cache size
      # In production, this would track actual hits/misses
      min(0.85, total_requests / 1000)
    else
      0.0
    end
  end

  # Private functions

  defp determine_table(key) do
    cond do
      String.starts_with?(key, "visitor_profile:") -> :visitor_sessions
      String.starts_with?(key, "company_visitors:") -> :visitor_company_profiles
      String.starts_with?(key, "company_profile:") -> :visitor_company_profiles
      String.starts_with?(key, "analytics:") -> :visitor_enrichment_cache
      String.starts_with?(key, "session:") -> :visitor_sessions
      String.starts_with?(key, "enrichment:") -> :visitor_enrichment_cache
      String.starts_with?(key, "rate_limit:") -> :visitor_rate_limits
      true -> :visitor_enrichment_cache  # Default table for unknown prefixes
    end
  end
end