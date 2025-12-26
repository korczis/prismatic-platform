defmodule PrismaticVisitorIntelligence.Cache.SimpleAPI do
  @moduledoc """
  Simple API wrapper for Cache operations.

  Provides a simplified interface for the visitor intelligence API controller
  with automatic cache hit/miss tracking.
  """

  alias PrismaticVisitorIntelligence.Cache

  # Track cache statistics
  @stats_table :visitor_cache_stats

  @doc """
  Get a value from cache by key.

  ## Examples

      case SimpleAPI.get("user:123") do
        {:ok, value} -> value
        nil -> fetch_from_source()
      end
  """
  @spec get(term()) :: {:ok, term()} | nil
  def get(key) do
    case Cache.get(:visitor_enrichment_cache, key) do
      {:ok, value} ->
        increment_stat(:hits)
        {:ok, value}

      {:error, :not_found} ->
        increment_stat(:misses)
        nil
    end
  end

  @doc """
  Put a value in cache with optional TTL.

  ## Examples

      SimpleAPI.put("user:123", user_data, ttl: :timer.hours(1))
  """
  @spec put(term(), term(), keyword()) :: :ok
  def put(key, value, opts \\ []) do
    Cache.put(:visitor_enrichment_cache, key, value, opts)
  end

  @doc """
  Delete a value from cache.
  """
  @spec delete(term()) :: :ok
  def delete(key) do
    Cache.delete(:visitor_enrichment_cache, key)
  end

  @doc """
  Get cache hit rate as a percentage.

  Returns the ratio of cache hits to total requests.
  """
  @spec get_hit_rate() :: float()
  def get_hit_rate do
    ensure_stats_table()

    hits = get_stat(:hits)
    misses = get_stat(:misses)
    total = hits + misses

    if total == 0 do
      0.0
    else
      Float.round(hits / total * 100, 2)
    end
  end

  @doc """
  Reset cache statistics.
  """
  @spec reset_stats() :: :ok
  def reset_stats do
    ensure_stats_table()
    :ets.delete_all_objects(@stats_table)
    :ok
  end

  # Private functions

  defp ensure_stats_table do
    case :ets.whereis(@stats_table) do
      :undefined ->
        :ets.new(@stats_table, [:set, :public, :named_table])

      _ref ->
        :ok
    end
  end

  defp increment_stat(key) do
    ensure_stats_table()

    try do
      :ets.update_counter(@stats_table, key, {2, 1}, {key, 0})
    rescue
      ArgumentError -> :ok
    end
  end

  defp get_stat(key) do
    ensure_stats_table()

    case :ets.lookup(@stats_table, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end
end
