defmodule PrismaticWeb.Cache.CacheService do
  @moduledoc """
  High-level cache service with automatic database fallback.

  Provides transparent caching layer for critical read paths:
  - Automatic Redis → Database fallback
  - Write-through cache invalidation
  - Hit/miss metrics tracking
  - Batch operations for efficiency

  ## Architecture

  ```
  Application
       ↓
  CacheService.fetch_user(user_id)
       ↓
  Check Redis (via RedisClient)
       ↓
  ┌─────────────────┬─────────────────┐
  │    Cache Hit    │   Cache Miss    │
  └─────────────────┴─────────────────┘
       ↓                    ↓
  Return cached data   Fetch from DB
       ↓                    ↓
  Metrics: hit       Cache result (async)
                           ↓
                     Return DB data
                           ↓
                     Metrics: miss
  ```

  ## Usage Pattern

  ```elixir
  # Fetch with automatic fallback
  case CacheService.fetch_user(user_id) do
    {:ok, user} -> render_user(user)
    {:error, reason} -> handle_error(reason)
  end

  # Update with automatic invalidation
  CacheService.update_user(user_id, changes)
  ```

  ## Metrics

  Hit rate calculation:
  ```
  hit_rate = cache_hits / (cache_hits + cache_misses) * 100
  ```

  Target: > 80% cache hit rate for hot paths

  ## Performance

  - Cache hit: ~5ms
  - Cache miss: ~50ms (database query + cache write)
  - Invalidation: ~5ms (async)

  ## Critical Read Paths

  Optimized for:
  1. User profile lookups (authentication, authorization)
  2. Investigation report retrieval (dashboard, detail view)
  3. OSINT source metadata (enrichment pipelines)
  4. Session validation (every request)
  """

  alias PrismaticWeb.Cache.KeyDesign
  alias PrismaticWeb.Cache.RedisClient

  require Logger

  ## User Operations

  @doc """
  Fetches user profile with automatic cache/database fallback.

  ## Caching Strategy

  - Cache key: `user:profile:{user_id}`
  - TTL: 30 minutes
  - Invalidation: On profile update

  ## Performance

  - Cache hit: ~3ms
  - Cache miss: ~45ms (DB query + cache write)

  ## Examples

      {:ok, user} = CacheService.fetch_user("user_123")
      {:error, :not_found} = CacheService.fetch_user("nonexistent")
  """
  @spec fetch_user(term()) :: {:ok, term()} | {:error, term()}
  def fetch_user(user_id) when is_binary(user_id) do
    key = KeyDesign.user_profile_key(user_id)
    ttl = KeyDesign.user_profile_ttl()

    fetch_with_fallback(
      key: key,
      ttl: ttl,
      fallback: fn -> fetch_user_from_database(user_id) end,
      metric_tags: %{entity: :user, operation: :fetch}
    )
  end

  @doc """
  Updates user profile and invalidates cache.

  ## Write-Through Strategy

  1. Update database
  2. Invalidate cache key
  3. Return updated record

  Next read will fetch from DB and re-populate cache.

  ## Examples

      {:ok, user} = CacheService.update_user("user_123", %{name: "New Name"})
  """
  @spec update_user(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_user(user_id, changes) when is_binary(user_id) and is_map(changes) do
    # Update database first
    case update_user_in_database(user_id, changes) do
      {:ok, user} ->
        # Invalidate cache
        key = KeyDesign.user_profile_key(user_id)
        KeyDesign.invalidate_key(key)

        Logger.debug("[CacheService] User cache invalidated after update", user_id: user_id)

        :telemetry.execute(
          [:prismatic_web, :cache, :invalidation, :user_update],
          %{},
          %{user_id: user_id}
        )

        {:ok, user}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Investigation Operations

  @doc """
  Fetches investigation report with automatic fallback.

  ## Caching Strategy

  - Cache key: `investigation:report:{investigation_id}`
  - TTL: 2 hours
  - Invalidation: On report update

  ## Performance

  - Cache hit: ~5ms
  - Cache miss: ~100ms (complex DB query + cache write)
  """
  @spec fetch_investigation(term()) :: {:ok, term()} | {:error, term()}
  def fetch_investigation(investigation_id) when is_binary(investigation_id) do
    key = KeyDesign.investigation_report_key(investigation_id)
    ttl = KeyDesign.investigation_report_ttl()

    fetch_with_fallback(
      key: key,
      ttl: ttl,
      fallback: fn -> fetch_investigation_from_database(investigation_id) end,
      metric_tags: %{entity: :investigation, operation: :fetch}
    )
  end

  @doc """
  Fetches paginated investigation list for user.

  ## Caching Strategy

  - Cache key: `investigation:list:{user_id}:page:{page}`
  - TTL: 5 minutes (frequently changing)
  - Invalidation: On new investigation created

  ## Examples

      {:ok, investigations} = CacheService.fetch_investigation_list(
        user_id: "user_123",
        page: 1
      )
  """
  @spec fetch_investigation_list(keyword()) :: {:ok, term()} | {:error, term()}
  def fetch_investigation_list(user_id: user_id, page: page) do
    key = KeyDesign.investigation_list_key(user_id: user_id, page: page)
    ttl = KeyDesign.investigation_list_ttl()

    fetch_with_fallback(
      key: key,
      ttl: ttl,
      fallback: fn -> fetch_investigation_list_from_database(user_id, page) end,
      metric_tags: %{entity: :investigation_list, operation: :fetch}
    )
  end

  @doc """
  Invalidates all investigation caches for a user.

  Called when user creates new investigation or updates existing one.

  ## Examples

      CacheService.invalidate_investigation_list("user_123")
  """
  @spec invalidate_investigation_list(term()) :: term()
  def invalidate_investigation_list(user_id) when is_binary(user_id) do
    pattern = "investigation:list:#{user_id}"
    KeyDesign.invalidate_namespace(pattern)

    :telemetry.execute(
      [:prismatic_web, :cache, :invalidation, :investigation_list],
      %{},
      %{user_id: user_id}
    )

    :ok
  end

  ## Session Operations

  @doc """
  Fetches active session with automatic fallback.

  ## Caching Strategy

  - Cache key: `session:active:{session_id}`
  - TTL: 5 minutes (hot data)
  - Invalidation: On logout

  ## Performance

  Critical for every authenticated request.

  - Cache hit: ~2ms
  - Cache miss: ~30ms
  """
  @spec fetch_session(term()) :: {:ok, term()} | {:error, term()}
  def fetch_session(session_id) when is_binary(session_id) do
    key = KeyDesign.user_session_key(session_id)
    ttl = KeyDesign.user_session_ttl()

    fetch_with_fallback(
      key: key,
      ttl: ttl,
      fallback: fn -> fetch_session_from_database(session_id) end,
      metric_tags: %{entity: :session, operation: :fetch}
    )
  end

  @doc """
  Invalidates session on logout.
  """
  @spec invalidate_session(term()) :: term()
  def invalidate_session(session_id) when is_binary(session_id) do
    key = KeyDesign.user_session_key(session_id)
    KeyDesign.invalidate_key(key)

    # Also delete from database
    delete_session_from_database(session_id)

    :ok
  end

  ## Generic Fetch-with-Fallback Pattern

  defp fetch_with_fallback(opts) do
    key = Keyword.fetch!(opts, :key)
    ttl = Keyword.fetch!(opts, :ttl)
    fallback_fn = Keyword.fetch!(opts, :fallback)
    metric_tags = Keyword.get(opts, :metric_tags, %{})

    telemetry_start = System.monotonic_time()

    case RedisClient.get(key) do
      {:ok, cached_json} ->
        # Cache hit - deserialize and return
        case Jason.decode(cached_json) do
          {:ok, data} ->
            emit_hit_metric(telemetry_start, metric_tags)
            {:ok, data}

          {:error, _reason} ->
            # Cache corruption - fetch from database
            Logger.warning("[CacheService] Cache deserialization failed, fetching from DB",
              key: key
            )

            fetch_and_cache(key, ttl, fallback_fn, metric_tags, telemetry_start)
        end

      {:error, :not_found} ->
        # Cache miss - fetch from database
        fetch_and_cache(key, ttl, fallback_fn, metric_tags, telemetry_start)

      {:error, :circuit_open} ->
        # Circuit breaker open - direct database fallback
        Logger.info("[CacheService] Circuit breaker open, fetching from database", key: key)

        emit_circuit_open_metric(telemetry_start, metric_tags)

        case fallback_fn.() do
          {:ok, data} -> {:ok, data}
          {:error, _reason} = error -> error
        end

      {:error, reason} ->
        # Redis error - fallback to database
        Logger.warning("[CacheService] Redis error, fetching from database",
          key: key,
          error: reason
        )

        emit_error_metric(telemetry_start, metric_tags, reason)

        case fallback_fn.() do
          {:ok, data} -> {:ok, data}
          {:error, _reason} = error -> error
        end
    end
  end

  defp fetch_and_cache(key, ttl, fallback_fn, metric_tags, telemetry_start) do
    case fallback_fn.() do
      {:ok, data} ->
        # Cache the result asynchronously (don't block response)
        Task.start(fn ->
          case Jason.encode(data) do
            {:ok, json} ->
              RedisClient.set(key, json, ttl: ttl)

            {:error, reason} ->
              Logger.error("[CacheService] Failed to cache data",
                key: key,
                error: reason
              )
          end
        end)

        emit_miss_metric(telemetry_start, metric_tags)
        {:ok, data}

      {:error, :not_found} = error ->
        emit_miss_metric(telemetry_start, metric_tags)
        error

      {:error, _reason} = error ->
        emit_error_metric(telemetry_start, metric_tags, error)
        error
    end
  end

  ## Telemetry Helpers

  defp emit_hit_metric(telemetry_start, tags) do
    :telemetry.execute(
      [:prismatic_web, :cache, :service, :hit],
      %{duration: System.monotonic_time() - telemetry_start},
      tags
    )
  end

  defp emit_miss_metric(telemetry_start, tags) do
    :telemetry.execute(
      [:prismatic_web, :cache, :service, :miss],
      %{duration: System.monotonic_time() - telemetry_start},
      tags
    )
  end

  defp emit_circuit_open_metric(telemetry_start, tags) do
    :telemetry.execute(
      [:prismatic_web, :cache, :service, :circuit_open],
      %{duration: System.monotonic_time() - telemetry_start},
      tags
    )
  end

  defp emit_error_metric(telemetry_start, tags, reason) do
    :telemetry.execute(
      [:prismatic_web, :cache, :service, :error],
      %{duration: System.monotonic_time() - telemetry_start},
      Map.put(tags, :error, reason)
    )
  end

  ## Database Fallback Stubs

  defp fetch_user_from_database(user_id) do
    alias PrismaticWeb.Accounts.User
    alias PrismaticWeb.Repo

    Logger.debug("[CacheService] Fetching user from database", user_id: user_id)

    case Repo.get(User, user_id) do
      nil ->
        {:error, :not_found}

      user ->
        # Convert Ecto schema to map for caching
        user_data = %{
          id: user.id,
          email: user.email,
          confirmed_at: user.confirmed_at,
          mfa_enabled: user.mfa_enabled,
          locked_at: user.locked_at,
          inserted_at: user.inserted_at,
          updated_at: user.updated_at
        }

        {:ok, user_data}
    end
  rescue
    error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, RuntimeError, ArgumentError] ->
      Logger.error("[CacheService] Database query failed for user",
        user_id: user_id,
        error: inspect(error)
      )

      {:error, :database_error}
  end

  defp update_user_in_database(user_id, changes) do
    import Ecto.Query

    alias PrismaticWeb.Accounts.User
    alias PrismaticWeb.Repo

    Logger.debug("[CacheService] Updating user in database",
      user_id: user_id,
      changes: Map.keys(changes)
    )

    case Repo.get(User, user_id) do
      nil ->
        {:error, :not_found}

      user ->
        # Update user with changes
        changeset = Ecto.Changeset.change(user, changes)

        case Repo.update(changeset) do
          {:ok, updated_user} ->
            # Convert to map for caching
            user_data = %{
              id: updated_user.id,
              email: updated_user.email,
              confirmed_at: updated_user.confirmed_at,
              mfa_enabled: updated_user.mfa_enabled,
              locked_at: updated_user.locked_at,
              inserted_at: updated_user.inserted_at,
              updated_at: updated_user.updated_at
            }

            {:ok, user_data}

          {:error, changeset} ->
            Logger.error("[CacheService] User update failed",
              user_id: user_id,
              errors: inspect(changeset.errors)
            )

            {:error, :update_failed}
        end
    end
  rescue
    error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, RuntimeError, ArgumentError] ->
      Logger.error("[CacheService] Database update failed for user",
        user_id: user_id,
        error: inspect(error)
      )

      {:error, :database_error}
  end

  defp fetch_investigation_from_database(investigation_id) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.Investigation

    Logger.debug("[CacheService] Fetching investigation from database",
      investigation_id: investigation_id
    )

    query =
      from(i in Investigation,
        where: i.investigation_id == ^investigation_id or i.id == ^investigation_id,
        limit: 1
      )

    case Repo.one(query) do
      nil ->
        {:error, :not_found}

      investigation ->
        # Convert to cacheable map with essential fields
        investigation_data = %{
          id: investigation.id,
          investigation_id: investigation.investigation_id,
          target: investigation.target,
          type: investigation.type,
          status: investigation.status,
          verification_status: investigation.verification_status,
          progress: investigation.progress,
          priority: investigation.priority,
          findings: investigation.findings,
          summary: investigation.summary,
          inserted_at: investigation.inserted_at,
          updated_at: investigation.updated_at,
          completed_at: investigation.completed_at
        }

        {:ok, investigation_data}
    end
  rescue
    error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, RuntimeError, ArgumentError] ->
      Logger.error("[CacheService] Database query failed for investigation",
        investigation_id: investigation_id,
        error: inspect(error)
      )

      {:error, :database_error}
  end

  defp fetch_investigation_list_from_database(user_id, page) do
    import Ecto.Query

    alias PrismaticWeb.Repo
    alias PrismaticWeb.Schemas.Investigation

    Logger.debug("[CacheService] Fetching investigation list from database",
      user_id: user_id,
      page: page
    )

    per_page = 20
    offset = (page - 1) * per_page

    # Query for user's investigations with pagination
    base_query =
      from(i in Investigation,
        where: i.created_by == ^user_id,
        order_by: [desc: i.inserted_at]
      )

    # Get total count for pagination metadata
    total_count = Repo.aggregate(base_query, :count)

    # Get paginated results
    investigations =
      base_query
      |> limit(^per_page)
      |> offset(^offset)
      |> Repo.all()
      |> Enum.map(fn inv ->
        %{
          id: inv.id,
          investigation_id: inv.investigation_id,
          target: inv.target,
          type: inv.type,
          status: inv.status,
          progress: inv.progress,
          priority: inv.priority,
          inserted_at: inv.inserted_at
        }
      end)

    {:ok,
     %{
       investigations: investigations,
       total_count: total_count,
       page: page,
       per_page: per_page,
       total_pages: ceil(total_count / per_page)
     }}
  rescue
    error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, RuntimeError, ArgumentError] ->
      Logger.error("[CacheService] Database query failed for investigation list",
        user_id: user_id,
        page: page,
        error: inspect(error)
      )

      {:error, :database_error}
  end

  defp fetch_session_from_database(session_id) do
    import Ecto.Query

    alias PrismaticWeb.Accounts.Session
    alias PrismaticWeb.Repo

    Logger.debug("[CacheService] Fetching session from database", session_id: session_id)

    query =
      from(s in Session,
        where: s.id == ^session_id or s.token == ^session_id,
        preload: [:user],
        limit: 1
      )

    case Repo.one(query) do
      nil ->
        {:error, :not_found}

      session ->
        # Check if session is expired
        if session.expires_at &&
             NaiveDateTime.before?(session.expires_at, DateTime.truncate(NaiveDateTime.utc_now(), :second)) do
          Logger.debug("[CacheService] Session expired", session_id: session_id)
          {:error, :expired}
        else
          session_data = %{
            id: session.id,
            token: session.token,
            user_id: session.user_id,
            data: session.data,
            expires_at: session.expires_at,
            inserted_at: session.inserted_at
          }

          {:ok, session_data}
        end
    end
  rescue
    error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, RuntimeError, ArgumentError] ->
      Logger.error("[CacheService] Database query failed for session",
        session_id: session_id,
        error: inspect(error)
      )

      {:error, :database_error}
  end

  defp delete_session_from_database(session_id) do
    import Ecto.Query

    alias PrismaticWeb.Accounts.Session
    alias PrismaticWeb.Repo

    Logger.debug("[CacheService] Deleting session from database", session_id: session_id)

    # Delete by ID or token
    query =
      from(s in Session,
        where: s.id == ^session_id or s.token == ^session_id
      )

    case Repo.delete_all(query) do
      {count, _} when count > 0 ->
        Logger.debug("[CacheService] Session deleted",
          session_id: session_id,
          count: count
        )

        :ok

      {0, _} ->
        # Session not found - not an error for deletion
        Logger.debug("[CacheService] Session not found for deletion", session_id: session_id)
        :ok
    end
  rescue
    error in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, RuntimeError, ArgumentError] ->
      Logger.error("[CacheService] Database deletion failed for session",
        session_id: session_id,
        error: inspect(error)
      )

      {:error, :database_error}
  end
end
