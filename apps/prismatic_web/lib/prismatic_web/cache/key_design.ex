defmodule PrismaticWeb.Cache.KeyDesign do
  @moduledoc """
  Centralized cache key design with TTL strategy and namespace management.

  Provides consistent, hierarchical key naming across the application:
  - Prevents key collisions between different data types
  - Enables bulk invalidation via namespaces
  - Configurable TTL per data type
  - Support for composite keys with multiple identifiers

  ## Key Hierarchy

  ```
  {namespace}:{entity}:{id}[:{suffix}]

  Examples:
  - user:profile:123
  - user:profile:123:avatar
  - investigation:report:456
  - osint:source:789:metadata
  - session:active:abc123
  ```

  ## Namespace Strategy

  **Primary Namespaces:**
  - `user` - User data (profiles, settings, preferences)
  - `investigation` - Investigation reports and results
  - `osint` - OSINT source data and metadata
  - `session` - User session data
  - `billing` - Billing and subscription data
  - `cache` - Generic application cache

  ## TTL Strategy

  **Hot Data** (1-5 minutes):
  - Session data
  - Real-time metrics
  - Active user presence

  **Warm Data** (15-60 minutes):
  - User profiles
  - Investigation summaries
  - OSINT source metadata

  **Cold Data** (2-24 hours):
  - Historical reports
  - Aggregated statistics
  - Reference data

  ## Configuration

  ```elixir
  # config/runtime.exs
  config :prismatic_web, PrismaticWeb.Cache.KeyDesign,
    ttl_strategy: [
      user_profile: :timer.minutes(30),
      investigation_report: :timer.hours(2),
      osint_source: :timer.hours(24),
      session: :timer.minutes(5)
    ]
  ```

  ## Usage

  ```elixir
  # Generate key with automatic TTL
  key = KeyDesign.user_profile_key(user_id)
  ttl = KeyDesign.user_profile_ttl()

  RedisClient.set(key, user_data, ttl: ttl)

  # Bulk invalidation
  KeyDesign.invalidate_namespace("user")
  ```
  """

  require Logger

  ## TTL Constants (milliseconds)

  @ttl_hot to_timeout(minute: 5)
  @ttl_warm to_timeout(minute: 30)
  @ttl_cold to_timeout(hour: 2)
  @ttl_frozen to_timeout(day: 1)

  ## User Keys

  @doc """
  Generates cache key for user profile data.

  TTL: 30 minutes (warm data - frequently accessed, changes occasionally)

  ## Examples

      KeyDesign.user_profile_key("user_123")
      # => "user:profile:user_123"
  """
  @spec user_profile_key(term()) :: term()
  def user_profile_key(user_id) when is_binary(user_id) do
    "user:profile:#{user_id}"
  end

  def user_profile_ttl, do: @ttl_warm

  @doc """
  Generates cache key for user settings.

  TTL: 30 minutes (warm data)
  """
  @spec user_settings_key(term()) :: term()
  def user_settings_key(user_id) when is_binary(user_id) do
    "user:settings:#{user_id}"
  end

  def user_settings_ttl, do: @ttl_warm

  @doc """
  Generates cache key for user session data.

  TTL: 5 minutes (hot data - real-time presence)
  """
  @spec user_session_key(term()) :: term()
  def user_session_key(session_id) when is_binary(session_id) do
    "session:active:#{session_id}"
  end

  def user_session_ttl, do: @ttl_hot

  ## Investigation Keys

  @doc """
  Generates cache key for investigation report.

  TTL: 2 hours (cold data - infrequently changing)

  ## Examples

      KeyDesign.investigation_report_key("inv_456")
      # => "investigation:report:inv_456"
  """
  @spec investigation_report_key(term()) :: term()
  def investigation_report_key(investigation_id) when is_binary(investigation_id) do
    "investigation:report:#{investigation_id}"
  end

  def investigation_report_ttl, do: @ttl_cold

  @doc """
  Generates cache key for investigation summary (list view).

  TTL: 30 minutes (warm data - dashboard displays)
  """
  @spec investigation_summary_key(term()) :: term()
  def investigation_summary_key(investigation_id) when is_binary(investigation_id) do
    "investigation:summary:#{investigation_id}"
  end

  def investigation_summary_ttl, do: @ttl_warm

  @doc """
  Generates cache key for investigation list (paginated).

  TTL: 5 minutes (hot data - frequently accessed dashboard)

  ## Examples

      KeyDesign.investigation_list_key(user_id: "user_123", page: 1)
      # => "investigation:list:user_123:page:1"
  """
  @spec investigation_list_key(term(), term()) :: term()
  def investigation_list_key(user_id: user_id, page: page) do
    "investigation:list:#{user_id}:page:#{page}"
  end

  def investigation_list_ttl, do: @ttl_hot

  ## OSINT Keys

  @doc """
  Generates cache key for OSINT source metadata.

  TTL: 24 hours (frozen data - rarely changes)
  """
  @spec osint_source_key(term()) :: term()
  def osint_source_key(source_id) when is_binary(source_id) do
    "osint:source:#{source_id}:metadata"
  end

  def osint_source_ttl, do: @ttl_frozen

  @doc """
  Generates cache key for OSINT search results.

  TTL: 30 minutes (warm data)
  """
  @spec osint_search_key(term()) :: term()
  def osint_search_key(query_hash) when is_binary(query_hash) do
    "osint:search:#{query_hash}"
  end

  def osint_search_ttl, do: @ttl_warm

  ## Billing Keys

  @doc """
  Generates cache key for billing subscription data.

  TTL: 2 hours (cold data)
  """
  @spec billing_subscription_key(term()) :: term()
  def billing_subscription_key(user_id) when is_binary(user_id) do
    "billing:subscription:#{user_id}"
  end

  def billing_subscription_ttl, do: @ttl_cold

  ## Generic Cache Keys

  @doc """
  Generates generic cache key with custom namespace.

  ## Examples

      KeyDesign.generic_key("api_response", "github:123")
      # => "cache:api_response:github:123"
  """
  @spec generic_key(term(), term()) :: term()
  def generic_key(namespace, identifier) when is_binary(namespace) and is_binary(identifier) do
    "cache:#{namespace}:#{identifier}"
  end

  def generic_ttl, do: @ttl_warm

  ## Invalidation Patterns

  @doc """
  Invalidates all keys in a namespace.

  Uses Redis KEYS pattern matching (use carefully in production).

  ## Examples

      # Invalidate all user cache
      KeyDesign.invalidate_namespace("user")

      # Invalidate all investigations for a user
      KeyDesign.invalidate_namespace("investigation:list:user_123")
  """
  @spec invalidate_namespace(term()) :: term()
  def invalidate_namespace(namespace_pattern) when is_binary(namespace_pattern) do
    pattern = "#{namespace_pattern}:*"

    Logger.info("[KeyDesign] Invalidating namespace", pattern: pattern)

    # Find all keys matching the pattern
    case PrismaticWeb.Redis.command(["KEYS", pattern]) do
      {:ok, keys} when is_list(keys) and length(keys) > 0 ->
        # Delete all matching keys in a single pipeline for efficiency
        delete_commands = Enum.map(keys, fn key -> ["DEL", key] end)

        case PrismaticWeb.Redis.pipeline(delete_commands) do
          {:ok, _results} ->
            :telemetry.execute(
              [:prismatic_web, :cache, :invalidation, :namespace],
              %{keys_deleted: length(keys)},
              %{pattern: pattern}
            )

            Logger.info("[KeyDesign] Namespace invalidated",
              pattern: pattern,
              keys_deleted: length(keys)
            )

            {:ok, length(keys)}

          {:error, reason} ->
            Logger.error("[KeyDesign] Failed to delete keys in namespace",
              pattern: pattern,
              error: reason
            )

            {:error, reason}
        end

      {:ok, []} ->
        # No keys found - not an error
        Logger.debug("[KeyDesign] No keys found for namespace", pattern: pattern)
        {:ok, 0}

      {:error, reason} ->
        Logger.error("[KeyDesign] Failed to find keys in namespace",
          pattern: pattern,
          error: reason
        )

        {:error, reason}
    end
  end

  @doc """
  Invalidates specific key.

  ## Examples

      KeyDesign.invalidate_key("user:profile:123")
  """
  @spec invalidate_key(term()) :: term()
  def invalidate_key(key) when is_binary(key) do
    Logger.debug("[KeyDesign] Invalidating key", key: key)

    # Use RedisClient for consistent error handling and telemetry
    case PrismaticWeb.Cache.RedisClient.delete(key) do
      :ok ->
        :telemetry.execute(
          [:prismatic_web, :cache, :invalidation, :key],
          %{},
          %{key: key}
        )

        :ok

      {:error, :circuit_open} ->
        # Circuit breaker open - Redis unavailable
        Logger.warning("[KeyDesign] Cannot invalidate key - circuit breaker open", key: key)
        {:error, :circuit_open}

      {:error, reason} ->
        Logger.warning("[KeyDesign] Failed to invalidate key", key: key, error: reason)
        {:error, reason}
    end
  end

  @doc """
  Invalidates multiple keys at once.

  More efficient than individual deletes using Redis pipeline.

  ## Examples

      KeyDesign.invalidate_keys([
        "user:profile:123",
        "user:settings:123",
        "user:session:abc"
      ])
  """
  @spec invalidate_keys(term()) :: term()
  def invalidate_keys(keys) when is_list(keys) and keys != [] do
    Logger.info("[KeyDesign] Invalidating multiple keys", count: length(keys))

    # Use Redis pipeline for efficient batch deletion
    delete_commands = Enum.map(keys, fn key -> ["DEL", key] end)

    case PrismaticWeb.Redis.pipeline(delete_commands) do
      {:ok, results} ->
        # Count successful deletions (Redis returns 1 for deleted, 0 for not found)
        deleted_count = Enum.count(results, fn result -> result == 1 end)

        :telemetry.execute(
          [:prismatic_web, :cache, :invalidation, :batch],
          %{count: length(keys), deleted: deleted_count},
          %{}
        )

        Logger.info("[KeyDesign] Batch invalidation complete",
          total: length(keys),
          deleted: deleted_count
        )

        {:ok, deleted_count}

      {:error, reason} ->
        Logger.error("[KeyDesign] Batch invalidation failed",
          count: length(keys),
          error: reason
        )

        {:error, reason}
    end
  end

  @spec invalidate_keys(term()) :: term()
  def invalidate_keys([]) do
    Logger.debug("[KeyDesign] Empty key list - nothing to invalidate")
    {:ok, 0}
  end

  @doc """
  Generates composite cache key from multiple identifiers.

  ## Examples

      KeyDesign.composite_key(["investigation", "user:123", "status:active"])
      # => "investigation:user:123:status:active"
  """
  @spec composite_key(term()) :: term()
  def composite_key(parts) when is_list(parts) do
    Enum.join(parts, ":")
  end

  @doc """
  Extracts namespace from cache key.

  ## Examples

      KeyDesign.extract_namespace("user:profile:123")
      # => "user"

      KeyDesign.extract_namespace("investigation:report:456")
      # => "investigation"
  """
  @spec extract_namespace(term()) :: term()
  def extract_namespace(key) when is_binary(key) do
    key
    |> String.split(":", parts: 2)
    |> List.first()
  end

  @doc """
  Validates cache key format.

  ## Examples

      KeyDesign.valid_key?("user:profile:123")
      # => true

      KeyDesign.valid_key?("invalid")
      # => false
  """
  def valid_key?(key) when is_binary(key) do
    # Key must have at least namespace:entity:id format
    parts = String.split(key, ":")
    length(parts) >= 3
  end

  @doc """
  Generates cache key with version for schema migrations.

  Allows gradual rollout of cache schema changes.

  ## Examples

      KeyDesign.versioned_key("user:profile:123", version: 2)
      # => "v2:user:profile:123"
  """
  @spec versioned_key(term(), term()) :: term()
  def versioned_key(key, version: version) when is_binary(key) and is_integer(version) do
    "v#{version}:#{key}"
  end
end
