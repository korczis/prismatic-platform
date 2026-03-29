defmodule PrismaticWeb.Apps do
  @moduledoc """
  The Apps context - provides business logic and CRUD operations for the Apps Registry.

  This context manages application registration, discovery, health monitoring, and metrics
  collection within the comprehensive apps ecosystem supporting various capabilities
  (ops, osint, lean, smalltalk, analytics, monitoring, coordination, intelligence).

  ## Features

  - **Application Registration** - Register, update, and manage mini-applications
  - **Discovery and Search** - Find applications by capabilities, tags, and classification
  - **Health Monitoring** - Track application health and deployment status
  - **Metrics Collection** - Usage analytics, performance monitoring, and user ratings
  - **Classification-based Security** - RBAC integration with security clearance levels
  - **Telemetry Integration** - Real-time event emission for monitoring
  - **ETS Caching** - High-performance caching for frequently accessed apps
  - **PubSub Events** - Real-time updates for registry changes

  ## Security

  All operations respect classification levels and user permissions:
  - Public: Available to all users
  - Internal: Available to authenticated users
  - Confidential: Requires confidential clearance
  - Secret: Requires secret clearance
  - Top Secret: Requires top secret clearance

  ## Telemetry Events

  The context emits telemetry events for monitoring:
  - `[:apps, :registry, :app_registered]`
  - `[:apps, :registry, :app_updated]`
  - `[:apps, :registry, :app_deleted]`
  - `[:apps, :registry, :health_check_performed]`
  - `[:apps, :registry, :metrics_updated]`
  - `[:apps, :registry, :usage_recorded]`
  """

  import Ecto.Query, warn: false

  alias PrismaticWeb.Accounts.Permissions
  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Apps.PubSub
  alias PrismaticWeb.Apps.Registry
  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.AppRegistry

  require Logger

  # Application Management

  @doc """
  Returns the list of applications filtered by user permissions and optional filters.

  ## Examples

      iex> list_apps(user)
      [%AppRegistry{}, ...]

      iex> list_apps(user, %{capabilities: ["ops"], status: "active"})
      [%AppRegistry{}, ...]

  """
  @spec list_apps(User.t(), map()) :: [AppRegistry.t()]
  def list_apps(%User{} = user, filters \\ %{}, opts \\ []) do
    cache_key = generate_cache_key({:list_apps, user.id, filters, opts})

    case get_cached_apps(cache_key) do
      nil ->
        apps = fetch_apps_from_db(user, filters, opts)
        cache_apps(cache_key, apps)
        emit_telemetry(:apps_listed, %{count: length(apps), filters: filters, cache_hit: false})
        apps

      cached_apps ->
        emit_telemetry(:apps_listed, %{count: length(cached_apps), filters: filters, cache_hit: true})
        cached_apps
    end
  end

  @doc """
  Gets a single application by ID, respecting user permissions.

  ## Examples

      iex> get_app(user, "123")
      {:ok, %AppRegistry{}}

      iex> get_app(user, "invalid")
      {:error, :not_found}

  """
  @spec get_app(User.t(), String.t()) :: {:ok, AppRegistry.t()} | {:error, :not_found | :unauthorized}
  def get_app(%User{} = user, id) do
    case Repo.get(AppRegistry, id) do
      nil ->
        {:error, :not_found}

      app ->
        if can_access_classification?(user, app.classification_level) do
          {:ok, app}
        else
          {:error, :unauthorized}
        end
    end
  end

  @doc """
  Gets a single application by slug, respecting user permissions.

  ## Examples

      iex> get_app_by_slug(user, "ops-runner")
      {:ok, %AppRegistry{}}

      iex> get_app_by_slug(user, "invalid")
      {:error, :not_found}

  """
  @spec get_app_by_slug(User.t(), String.t()) :: {:ok, AppRegistry.t()} | {:error, :not_found | :unauthorized}
  def get_app_by_slug(%User{} = user, slug) do
    case Repo.get_by(AppRegistry, slug: slug) do
      nil ->
        {:error, :not_found}

      app ->
        if can_access_classification?(user, app.classification_level) do
          {:ok, app}
        else
          {:error, :unauthorized}
        end
    end
  end

  @doc """
  Registers a new application.

  ## Examples

      iex> register_app(user, %{slug: "test-app", name: "Test App", route: "/test"})
      {:ok, %AppRegistry{}}

      iex> register_app(user, %{invalid: "data"})
      {:error, %Ecto.Changeset{}}

  """
  @spec register_app(User.t(), map()) :: {:ok, AppRegistry.t()} | {:error, Ecto.Changeset.t()}
  def register_app(%User{} = user, attrs) do
    attrs_with_creator = Map.put(attrs, :created_by, user.id)

    %AppRegistry{}
    |> AppRegistry.create_changeset(attrs_with_creator)
    |> Repo.insert()
    |> case do
      {:ok, app} ->
        Registry.cache_app(app)

        emit_telemetry(:app_registered, %{
          app_id: app.id,
          slug: app.slug,
          capabilities: app.capabilities,
          classification: app.classification_level,
          user_id: user.id
        })

        PubSub.broadcast_app_registered(app)
        {:ok, app}

      error ->
        error
    end
  end

  @doc """
  Updates an application.

  ## Examples

      iex> update_app(user, app, %{name: "Updated Name"})
      {:ok, %AppRegistry{}}

      iex> update_app(user, app, %{invalid: "data"})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_app(User.t(), AppRegistry.t(), map()) ::
          {:ok, AppRegistry.t()} | {:error, Ecto.Changeset.t() | :unauthorized}
  @spec update_app(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_app(%User{} = user, %AppRegistry{} = app, attrs) do
    if can_modify_app?(user, app) do
      app
      |> AppRegistry.update_changeset(attrs)
      |> Repo.update()
      |> case do
        {:ok, updated_app} ->
          Registry.cache_app(updated_app)

          emit_telemetry(:app_updated, %{
            app_id: app.id,
            changes: Map.keys(attrs),
            user_id: user.id
          })

          PubSub.broadcast_app_updated(updated_app)
          {:ok, updated_app}

        error ->
          error
      end
    else
      {:error, :unauthorized}
    end
  end

  @doc """
  Updates application health status.

  ## Examples

      iex> update_app_health(user, app, "healthy")
      {:ok, %AppRegistry{}}

  """
  @spec update_app_health(User.t(), AppRegistry.t(), String.t()) ::
          {:ok, AppRegistry.t()} | {:error, Ecto.Changeset.t() | :unauthorized}
  @spec update_app_health(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_app_health(%User{} = user, %AppRegistry{} = app, health_status) do
    if can_modify_app?(user, app) do
      app
      |> AppRegistry.health_changeset(%{
        health_status: health_status,
        last_health_check_at: DateTime.truncate(DateTime.utc_now(), :second)
      })
      |> Repo.update()
      |> case do
        {:ok, updated_app} ->
          Registry.cache_app(updated_app)

          emit_telemetry(:health_check_performed, %{
            app_id: app.id,
            old_status: app.health_status,
            new_status: health_status,
            user_id: user.id
          })

          {:ok, updated_app}

        error ->
          error
      end
    else
      {:error, :unauthorized}
    end
  end

  @doc """
  Updates application metrics.

  ## Examples

      iex> update_app_metrics(user, app, %{usage_count: 100, avg_response_time_ms: 250.5})
      {:ok, %AppRegistry{}}

  """
  @spec update_app_metrics(User.t(), AppRegistry.t(), map()) ::
          {:ok, AppRegistry.t()} | {:error, Ecto.Changeset.t() | :unauthorized}
  @spec update_app_metrics(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def update_app_metrics(%User{} = user, %AppRegistry{} = app, metrics) do
    if can_modify_app?(user, app) do
      app
      |> AppRegistry.metrics_changeset(metrics)
      |> Repo.update()
      |> case do
        {:ok, updated_app} ->
          Registry.cache_app(updated_app)

          emit_telemetry(:metrics_updated, %{
            app_id: app.id,
            metrics: Map.keys(metrics),
            user_id: user.id
          })

          {:ok, updated_app}

        error ->
          error
      end
    else
      {:error, :unauthorized}
    end
  end

  @doc """
  Records application usage.

  ## Examples

      iex> record_app_usage(user, app)
      {:ok, %AppRegistry{}}

  """
  @spec record_app_usage(User.t(), AppRegistry.t()) :: {:ok, AppRegistry.t()} | {:error, Ecto.Changeset.t()}
  def record_app_usage(%User{} = user, %AppRegistry{} = app) do
    app
    |> AppRegistry.metrics_changeset(%{usage_count: app.usage_count + 1})
    |> Repo.update()
    |> case do
      {:ok, updated_app} ->
        Registry.cache_app(updated_app)

        emit_telemetry(:usage_recorded, %{
          app_id: app.id,
          slug: app.slug,
          user_id: user.id
        })

        {:ok, updated_app}

      error ->
        error
    end
  end

  @doc """
  Deletes an application.

  ## Examples

      iex> delete_app(user, app)
      {:ok, %AppRegistry{}}

      iex> delete_app(user, app)
      {:error, :unauthorized}

  """
  @spec delete_app(User.t(), AppRegistry.t()) :: {:ok, AppRegistry.t()} | {:error, Ecto.Changeset.t() | :unauthorized}
  def delete_app(%User{} = user, %AppRegistry{} = app) do
    if can_delete_app?(user, app) do
      app
      |> Repo.delete()
      |> case do
        {:ok, deleted_app} ->
          Registry.evict_app(app.id)

          emit_telemetry(:app_deleted, %{
            app_id: app.id,
            slug: app.slug,
            user_id: user.id
          })

          PubSub.broadcast_app_deleted(app.id)
          {:ok, deleted_app}

        error ->
          error
      end
    else
      {:error, :unauthorized}
    end
  end

  # Discovery and Search

  @doc """
  Gets featured applications.
  """
  @spec get_featured_apps(User.t()) :: [AppRegistry.t()]
  def get_featured_apps(%User{} = user) do
    cache_key = generate_cache_key({:featured_apps, user.id})

    case get_cached_apps(cache_key) do
      nil ->
        apps =
          AppRegistry.featured()
          |> apply_classification_filter(user)
          |> limit(6)
          |> Repo.all()

        cache_apps(cache_key, apps)
        apps

      cached_apps ->
        cached_apps
    end
  end

  @doc """
  Gets applications by capability.
  """
  @spec get_apps_by_capability(User.t(), String.t()) :: [AppRegistry.t()]
  def get_apps_by_capability(%User{} = user, capability) do
    capability
    |> AppRegistry.by_capability()
    |> apply_classification_filter(user)
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Searches applications by term.
  """
  @spec search_apps(User.t(), String.t()) :: [AppRegistry.t()]
  def search_apps(%User{} = user, term) do
    term
    |> AppRegistry.search()
    |> apply_classification_filter(user)
    |> limit(20)
    |> Repo.all()
  end

  @doc """
  Gets top-rated applications.
  """
  @spec get_top_rated_apps(User.t(), integer()) :: [AppRegistry.t()]
  def get_top_rated_apps(%User{} = user, limit \\ 10) do
    limit
    |> AppRegistry.top_rated()
    |> apply_classification_filter(user)
    |> Repo.all()
  end

  @doc """
  Gets most used applications.
  """
  @spec get_most_used_apps(User.t(), integer()) :: [AppRegistry.t()]
  def get_most_used_apps(%User{} = user, limit \\ 10) do
    limit
    |> AppRegistry.most_used()
    |> apply_classification_filter(user)
    |> Repo.all()
  end

  # Private helper functions

  defp apply_app_filters(query, filters) do
    Enum.reduce(filters, query, fn
      {:capabilities, capabilities}, query when is_list(capabilities) ->
        where(query, [a], fragment("? && ?", a.capabilities, ^capabilities))

      {:capability, capability}, query ->
        where(query, [a], ^capability in a.capabilities)

      {:classification_level, level}, query ->
        where(query, [a], a.classification_level == ^level)

      {:status, status}, query ->
        where(query, [a], a.status == ^status)

      {:health_status, health_status}, query ->
        where(query, [a], a.health_status == ^health_status)

      {:is_featured, featured}, query ->
        where(query, [a], a.is_featured == ^featured)

      {:is_beta, beta}, query ->
        where(query, [a], a.is_beta == ^beta)

      {:requires_auth, auth}, query ->
        where(query, [a], a.requires_auth == ^auth)

      {:tags, tags}, query when is_list(tags) ->
        where(query, [a], fragment("? && ?", a.tags, ^tags))

      {:created_by, user_id}, query ->
        where(query, [a], a.created_by == ^user_id)

      {:maintained_by, user_id}, query ->
        where(query, [a], a.maintained_by == ^user_id)

      _, query ->
        query
    end)
  end

  defp apply_classification_filter(query, %User{} = user) do
    accessible_levels = get_accessible_classification_levels(user)
    where(query, [a], a.classification_level in ^accessible_levels)
  end

  defp get_accessible_classification_levels(%User{} = user) do
    cond do
      has_clearance?(user, :top_secret) -> ["public", "internal", "confidential", "secret", "top_secret"]
      has_clearance?(user, :secret) -> ["public", "internal", "confidential", "secret"]
      has_clearance?(user, :confidential) -> ["public", "internal", "confidential"]
      has_clearance?(user, :internal) -> ["public", "internal"]
      true -> ["public"]
    end
  end

  defp can_access_classification?(%User{} = user, classification_level) do
    classification_level in get_accessible_classification_levels(user)
  end

  defp can_modify_app?(%User{} = user, %AppRegistry{} = app) do
    can_access_classification?(user, app.classification_level) &&
      (app.created_by == user.id || app.maintained_by == user.id || has_admin_role?(user))
  end

  defp can_delete_app?(%User{} = user, %AppRegistry{} = app) do
    can_access_classification?(user, app.classification_level) &&
      (app.created_by == user.id || has_admin_role?(user))
  end

  defp has_clearance?(%User{} = user, level) do
    # This would integrate with the actual RBAC system
    # For now, we'll use a simple role-based check
    case level do
      :top_secret -> has_role?(user, :admin)
      :secret -> has_role?(user, :admin) || has_role?(user, :analyst)
      :confidential -> has_role?(user, :admin) || has_role?(user, :analyst) || has_role?(user, :agent)
      :internal -> true
      :public -> true
    end
  end

  defp has_admin_role?(%User{} = user) do
    has_role?(user, :admin)
  end

  defp has_role?(%User{} = _user, role) do
    # This integrates with PrismaticWeb.Accounts.Permissions
    # For now, we'll check if user has the role capability
    # In a full implementation, this would check user's actual role bindings
    Permissions.has_capability?(role, :manage_apps)
  end

  # Cache TTL - 5 minutes
  @cache_ttl to_timeout(minute: 5)

  defp fetch_apps_from_db(%User{} = user, filters, opts) do
    base_query()
    |> apply_app_filters(filters)
    |> apply_classification_filter(user)
    |> apply_pagination(opts)
    |> select([a], %{
      id: a.id,
      slug: a.slug,
      name: a.name,
      summary: a.summary,
      status: a.status,
      tags: a.tags,
      capabilities: a.capabilities,
      classification_level: a.classification_level,
      is_featured: a.is_featured,
      usage_count: a.usage_count,
      success_rate: a.success_rate,
      health_status: a.health_status,
      avg_response_time_ms: a.avg_response_time_ms,
      last_health_check_at: a.last_health_check_at
    })
    |> Repo.all()
  end

  defp base_query do
    from(a in AppRegistry,
      where: a.status == "active",
      order_by: [desc: a.is_featured, desc: a.usage_count, asc: a.name]
    )
  end

  defp apply_pagination(query, opts) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    query
    |> limit(^limit)
    |> offset(^offset)
  end

  defp generate_cache_key(data) do
    :md5
    |> :crypto.hash(:erlang.term_to_binary(data))
    |> Base.encode16(case: :lower)
  end

  defp get_cached_apps(cache_key) do
    case :ets.lookup(:apps_cache, cache_key) do
      [{^cache_key, apps, timestamp}] ->
        if System.system_time(:millisecond) - timestamp < @cache_ttl do
          # Track cache hit
          track_cache_hit(true)
          apps
        else
          :ets.delete(:apps_cache, cache_key)
          track_cache_hit(false)
          nil
        end

      [] ->
        track_cache_hit(false)
        nil
    end
  end

  defp cache_apps(cache_key, apps) do
    timestamp = System.system_time(:millisecond)
    :ets.insert(:apps_cache, {cache_key, apps, timestamp})
    apps
  end

  defp track_cache_hit(hit) do
    timestamp = System.system_time(:second)
    key = {:cache_stats, :apps}

    case :ets.lookup(:system_health, key) do
      [] ->
        stats = %{
          cache_hits: if(hit, do: 1, else: 0),
          cache_misses: if(hit, do: 0, else: 1),
          last_updated: timestamp
        }

        :ets.insert(:system_health, {key, stats})

      [{^key, current_stats}] ->
        updated_stats = %{
          cache_hits: current_stats.cache_hits + if(hit, do: 1, else: 0),
          cache_misses: current_stats.cache_misses + if(hit, do: 0, else: 1),
          last_updated: timestamp
        }

        :ets.insert(:system_health, {key, updated_stats})
    end
  end

  defp emit_telemetry(event_name, metadata) do
    :telemetry.execute([:apps, :registry, event_name], %{timestamp: System.monotonic_time()}, metadata)
  end
end
