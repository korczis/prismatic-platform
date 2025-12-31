defmodule Prismatic.TrinityBridge.ValidationCache do
  @moduledoc """
  Trinity Bridge Validation Cache - Persistent Entity Checksum Storage

  Manages a persistent cache of entity checksums and validation states to enable
  efficient delta validation. The cache tracks:

  - Entity file checksums (SHA-256)
  - Last validation timestamps
  - Validation status per entity
  - Statistics for delta vs full validations

  ## Cache File Structure

  The cache is stored as JSON at `.aiad/trinity-bridge-cache.json`:

  ```json
  {
    "version": "1.0.0",
    "last_full_validation": "2025-12-28T03:00:00Z",
    "last_delta_validation": "2025-12-28T04:00:00Z",
    "entities": {
      ".aiad/agents/foo.agent.md": {
        "checksum": "sha256:abc123...",
        "last_validated": "2025-12-28T03:00:00Z",
        "status": "valid"
      }
    },
    "statistics": {
      "total_entities": 627,
      "delta_validations": 45,
      "full_validations": 3,
      "average_delta_time_ms": 150,
      "average_full_time_ms": 12000
    }
  }
  ```

  ## Performance

  - Cache load: ~5-10ms (single JSON parse)
  - Checksum computation: ~0.1ms per file
  - Cache save: ~10-20ms (JSON encode + write)

  Version: 1.0.0
  Classification: COSMIC CLEARANCE - Trinity Bridge Delta Optimization
  Authority: ARCHER SUPREME
  """

  require Logger

  @cache_file ".aiad/trinity-bridge-cache.json"
  @cache_version "1.0.0"
  @max_cache_age_hours 24

  @type entity_cache :: %{
          checksum: String.t(),
          last_validated: String.t(),
          status: :valid | :invalid | :pending
        }

  @type statistics :: %{
          total_entities: non_neg_integer(),
          delta_validations: non_neg_integer(),
          full_validations: non_neg_integer(),
          average_delta_time_ms: float(),
          average_full_time_ms: float()
        }

  @type t :: %{
          version: String.t(),
          last_full_validation: String.t() | nil,
          last_delta_validation: String.t() | nil,
          entities: %{String.t() => entity_cache()},
          statistics: statistics()
        }

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Load the validation cache from disk.

  Returns a new empty cache if the file doesn't exist or is corrupted.

  ## Examples

      {:ok, cache} = ValidationCache.load()
  """
  @spec load() :: {:ok, t()} | {:error, term()}
  def load do
    case File.read(@cache_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            cache = normalize_cache(data)
            {:ok, cache}

          {:error, reason} ->
            Logger.warning(
              "[TrinityCache] Failed to parse cache: #{inspect(reason)}, creating new cache"
            )

            {:ok, new_cache()}
        end

      {:error, :enoent} ->
        Logger.debug("[TrinityCache] Cache file not found, creating new cache")
        {:ok, new_cache()}

      {:error, reason} ->
        Logger.warning("[TrinityCache] Failed to read cache: #{inspect(reason)}")
        {:error, {:cache_read_failed, reason}}
    end
  end

  @doc """
  Save the validation cache to disk.

  ## Examples

      :ok = ValidationCache.save(cache)
  """
  @spec save(t()) :: :ok | {:error, term()}
  def save(cache) do
    # Ensure directory exists
    cache_dir = Path.dirname(@cache_file)
    File.mkdir_p!(cache_dir)

    # Serialize and write
    json = Jason.encode!(cache, pretty: true)

    case File.write(@cache_file, json) do
      :ok ->
        Logger.debug("[TrinityCache] Cache saved: #{map_size(cache.entities)} entities")
        :ok

      {:error, reason} ->
        Logger.error("[TrinityCache] Failed to save cache: #{inspect(reason)}")
        {:error, {:cache_write_failed, reason}}
    end
  end

  @doc """
  Invalidate the entire cache, forcing a full revalidation.

  ## Examples

      :ok = ValidationCache.invalidate()
  """
  @spec invalidate() :: :ok
  def invalidate do
    case File.rm(@cache_file) do
      :ok ->
        Logger.info("[TrinityCache] Cache invalidated")
        :ok

      {:error, :enoent} ->
        Logger.debug("[TrinityCache] Cache already cleared")
        :ok

      {:error, reason} ->
        Logger.warning("[TrinityCache] Failed to invalidate cache: #{inspect(reason)}")
        :ok
    end
  end

  @doc """
  Compute SHA-256 checksum for an entity file.

  ## Examples

      {:ok, "sha256:abc123..."} = ValidationCache.entity_checksum(".aiad/agents/foo.agent.md")
  """
  @spec entity_checksum(String.t()) :: {:ok, String.t()} | {:error, term()}
  def entity_checksum(entity_path) do
    case File.read(entity_path) do
      {:ok, content} ->
        hash = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
        {:ok, "sha256:#{hash}"}

      {:error, reason} ->
        {:error, {:checksum_failed, entity_path, reason}}
    end
  end

  @doc """
  Check if the cache is stale (older than max age).

  ## Examples

      true = ValidationCache.is_stale?(cache)
      false = ValidationCache.is_stale?(cache, 48)
  """
  @spec is_stale?(t(), non_neg_integer()) :: boolean()
  def is_stale?(cache, max_age_hours \\ @max_cache_age_hours) do
    case cache.last_full_validation do
      nil ->
        true

      timestamp_str ->
        case DateTime.from_iso8601(timestamp_str) do
          {:ok, timestamp, _offset} ->
            age_hours = DateTime.diff(DateTime.utc_now(), timestamp, :hour)
            age_hours > max_age_hours

          {:error, _} ->
            true
        end
    end
  end

  @doc """
  Get cached entry for an entity.

  ## Examples

      {:ok, entry} = ValidationCache.get_entity(cache, ".aiad/agents/foo.agent.md")
      {:error, :not_found} = ValidationCache.get_entity(cache, "missing.md")
  """
  @spec get_entity(t(), String.t()) :: {:ok, entity_cache()} | {:error, :not_found}
  def get_entity(cache, entity_path) do
    case Map.get(cache.entities, entity_path) do
      nil -> {:error, :not_found}
      entry -> {:ok, entry}
    end
  end

  @doc """
  Update or add an entity in the cache.

  ## Examples

      updated_cache = ValidationCache.put_entity(cache, ".aiad/agents/foo.agent.md", %{
        checksum: "sha256:abc123...",
        last_validated: DateTime.utc_now() |> DateTime.to_iso8601(),
        status: :valid
      })
  """
  @spec put_entity(t(), String.t(), entity_cache()) :: t()
  def put_entity(cache, entity_path, entry) do
    %{cache | entities: Map.put(cache.entities, entity_path, entry)}
  end

  @doc """
  Remove an entity from the cache.

  ## Examples

      updated_cache = ValidationCache.remove_entity(cache, ".aiad/agents/deleted.agent.md")
  """
  @spec remove_entity(t(), String.t()) :: t()
  def remove_entity(cache, entity_path) do
    %{cache | entities: Map.delete(cache.entities, entity_path)}
  end

  @doc """
  Check if an entity has changed since last validation.

  Compares current file checksum against cached checksum.

  ## Examples

      {:changed, "sha256:new..."} = ValidationCache.entity_changed?(cache, ".aiad/agents/foo.agent.md")
      :unchanged = ValidationCache.entity_changed?(cache, ".aiad/agents/bar.agent.md")
      {:new, "sha256:abc..."} = ValidationCache.entity_changed?(cache, ".aiad/agents/new.agent.md")
  """
  @spec entity_changed?(t(), String.t()) ::
          :unchanged | {:changed, String.t()} | {:new, String.t()} | {:error, term()}
  def entity_changed?(cache, entity_path) do
    case entity_checksum(entity_path) do
      {:ok, current_checksum} ->
        case get_entity(cache, entity_path) do
          {:ok, cached_entry} ->
            if cached_entry.checksum == current_checksum do
              :unchanged
            else
              {:changed, current_checksum}
            end

          {:error, :not_found} ->
            {:new, current_checksum}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Update statistics after a validation run.

  ## Examples

      updated_cache = ValidationCache.update_statistics(cache, :delta, 150)
  """
  @spec update_statistics(t(), :delta | :full, non_neg_integer()) :: t()
  def update_statistics(cache, validation_type, duration_ms) do
    stats = cache.statistics

    new_stats =
      case validation_type do
        :delta ->
          count = stats.delta_validations + 1
          avg = (stats.average_delta_time_ms * stats.delta_validations + duration_ms) / count

          %{stats | delta_validations: count, average_delta_time_ms: Float.round(avg, 2)}

        :full ->
          count = stats.full_validations + 1
          avg = (stats.average_full_time_ms * stats.full_validations + duration_ms) / count

          %{stats | full_validations: count, average_full_time_ms: Float.round(avg, 2)}
      end

    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

    cache =
      case validation_type do
        :delta -> %{cache | last_delta_validation: timestamp}
        :full -> %{cache | last_full_validation: timestamp}
      end

    %{cache | statistics: new_stats}
  end

  @doc """
  Update total entity count in statistics.

  ## Examples

      updated_cache = ValidationCache.update_entity_count(cache, 627)
  """
  @spec update_entity_count(t(), non_neg_integer()) :: t()
  def update_entity_count(cache, count) do
    %{cache | statistics: %{cache.statistics | total_entities: count}}
  end

  @doc """
  Create a new empty cache.

  ## Examples

      cache = ValidationCache.new_cache()
  """
  @spec new_cache() :: t()
  def new_cache do
    %{
      version: @cache_version,
      last_full_validation: nil,
      last_delta_validation: nil,
      entities: %{},
      statistics: %{
        total_entities: 0,
        delta_validations: 0,
        full_validations: 0,
        average_delta_time_ms: 0.0,
        average_full_time_ms: 0.0
      }
    }
  end

  @doc """
  Get cache file path.
  """
  @spec cache_file() :: String.t()
  def cache_file, do: @cache_file

  @doc """
  Get cache status summary for display.

  ## Examples

      status = ValidationCache.status(cache)
      # => %{entities: 627, last_full: "2025-12-28T03:00:00Z", stale: false, ...}
  """
  @spec status(t()) :: map()
  def status(cache) do
    %{
      version: cache.version,
      entities: map_size(cache.entities),
      last_full_validation: cache.last_full_validation,
      last_delta_validation: cache.last_delta_validation,
      stale: is_stale?(cache),
      statistics: cache.statistics
    }
  end

  # ============================================================================
  # PRIVATE FUNCTIONS
  # ============================================================================

  # Normalize loaded cache data to expected structure
  defp normalize_cache(data) when is_map(data) do
    entities =
      (data["entities"] || %{})
      |> Enum.map(fn {path, entry} ->
        normalized_entry = %{
          checksum: entry["checksum"] || "",
          last_validated: entry["last_validated"] || "",
          status: normalize_status(entry["status"])
        }

        {path, normalized_entry}
      end)
      |> Map.new()

    stats = data["statistics"] || %{}

    %{
      version: data["version"] || @cache_version,
      last_full_validation: data["last_full_validation"],
      last_delta_validation: data["last_delta_validation"],
      entities: entities,
      statistics: %{
        total_entities: stats["total_entities"] || 0,
        delta_validations: stats["delta_validations"] || 0,
        full_validations: stats["full_validations"] || 0,
        average_delta_time_ms: stats["average_delta_time_ms"] || 0.0,
        average_full_time_ms: stats["average_full_time_ms"] || 0.0
      }
    }
  end

  defp normalize_status("valid"), do: :valid
  defp normalize_status("invalid"), do: :invalid
  defp normalize_status("pending"), do: :pending
  defp normalize_status(:valid), do: :valid
  defp normalize_status(:invalid), do: :invalid
  defp normalize_status(:pending), do: :pending
  defp normalize_status(_), do: :pending
end
