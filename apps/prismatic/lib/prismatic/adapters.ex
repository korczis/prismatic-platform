# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Adapters do
  @moduledoc """
  The Adapters context.

  Manages storage adapters in the Prismatic system, including creation, configuration,
  health monitoring, and performance metrics tracking.
  """

  import Ecto.Query, warn: false
  alias Prismatic.Adapters.Adapter
  alias Prismatic.Repo
  require Logger

  # Type definitions
  @type adapter_attrs :: map()
  @type changeset :: Ecto.Changeset.t()
  @type adapter_id :: term()
  @type adapter_name :: String.t()
  @type health_attrs :: map()
  @type status_attrs :: map()
  @type dashboard_stats :: %{
          total_adapters: non_neg_integer(),
          healthy_adapters: non_neg_integer(),
          total_operations: non_neg_integer(),
          current_ops_per_second: non_neg_integer(),
          average_latency: non_neg_integer(),
          top_performers: [Adapter.t()],
          error_count: non_neg_integer()
        }

  @doc """
  Returns the list of adapters.

  ## Examples

      iex> list_adapters()
      [%Adapter{}, ...]

  """
  @spec list_adapters() :: [Adapter.t()]
  def list_adapters do
    Repo.all(from(a in Adapter, limit: 1000))
  end

  @doc """
  Returns the list of adapters optimized for dashboard display.
  Uses caching for better performance.
  """
  @spec list_adapters_for_dashboard() :: [map()]
  def list_adapters_for_dashboard do
    case Process.whereis(Prismatic.Adapters.DashboardCache) do
      nil ->
        # Cache not available, fall back to transforming direct query
        Repo.all(from(a in Adapter, limit: 1000))
        |> Enum.map(fn adapter ->
          %{
            id: adapter.id,
            name: adapter.name,
            type: adapter.type,
            healthy: adapter.healthy,
            operations: adapter.operations_per_second,
            latency: adapter.average_latency_ms,
            status: adapter.status,
            description: adapter.description,
            total_operations: adapter.total_operations,
            error_count: adapter.error_count,
            last_health_check: adapter.last_health_check
          }
        end)
        |> Enum.sort_by(& &1.name)

      _pid ->
        # Use cached version with defensive fallback
        try do
          Prismatic.Adapters.DashboardCache.get_adapter_list()
        rescue
          # GenServer may be crashed/unresponsive - fallback to direct query
          error ->
            Logger.warning(
              "DashboardCache.get_adapter_list() failed, falling back to direct query",
              error: inspect(error)
            )

            Repo.all(from(a in Adapter, limit: 1000))
            |> Enum.map(fn adapter ->
              %{
                id: adapter.id,
                name: adapter.name,
                type: adapter.type,
                healthy: adapter.healthy,
                operations: adapter.operations_per_second,
                latency: adapter.average_latency_ms,
                status: adapter.status,
                description: adapter.description,
                total_operations: adapter.total_operations,
                error_count: adapter.error_count,
                last_health_check: adapter.last_health_check
              }
            end)
            |> Enum.sort_by(& &1.name)
        end
    end
  end

  @doc """
  Returns the list of active adapters.
  """
  @spec list_active_adapters() :: [Adapter.t()]
  def list_active_adapters do
    from(a in Adapter, where: a.status == "active", limit: 1000)
    |> Repo.all()
  end

  @doc """
  Returns the list of healthy adapters.
  """
  @spec list_healthy_adapters() :: [Adapter.t()]
  def list_healthy_adapters do
    from(a in Adapter, where: a.healthy == true, limit: 1000)
    |> Repo.all()
  end

  @doc """
  Gets a single adapter.

  Raises `Ecto.NoResultsError` if the Adapter does not exist.

  ## Examples

      iex> get_adapter!(123)
      %Adapter{}

      iex> get_adapter!(456)
      ** (Ecto.NoResultsError)

  """
  @spec get_adapter!(adapter_id()) :: Adapter.t()
  def get_adapter!(id), do: Repo.get!(Adapter, id)

  @doc """
  Gets a single adapter by name.

  ## Examples

      iex> get_adapter_by_name("cache")
      %Adapter{}

      iex> get_adapter_by_name("nonexistent")
      nil

  """
  @spec get_adapter_by_name(adapter_name()) :: Adapter.t() | nil
  def get_adapter_by_name(name) do
    Repo.get_by(Adapter, name: name)
  end

  @doc """
  Creates an adapter.

  ## Examples

      iex> create_adapter(%{name: "cache", type: "ets"})
      {:ok, %Adapter{}}

      iex> create_adapter(%{name: ""})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_adapter(adapter_attrs()) :: {:ok, Adapter.t()} | {:error, changeset()}
  def create_adapter(attrs \\ %{}) do
    result =
      %Adapter{}
      |> Adapter.changeset(attrs)
      |> Repo.insert()

    # Invalidate dashboard cache on successful create
    case result do
      {:ok, _adapter} -> invalidate_dashboard_cache()
      {:error, _} -> :ok
    end

    result
  end

  @doc """
  Updates an adapter.

  ## Examples

      iex> update_adapter(adapter, %{name: "new name"})
      {:ok, %Adapter{}}

      iex> update_adapter(adapter, %{name: ""})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_adapter(Adapter.t(), adapter_attrs()) :: {:ok, Adapter.t()} | {:error, changeset()}
  def update_adapter(%Adapter{} = adapter, attrs) do
    result =
      adapter
      |> Adapter.changeset(attrs)
      |> Repo.update()

    # Invalidate dashboard cache on successful update
    case result do
      {:ok, _adapter} -> invalidate_dashboard_cache()
      {:error, _} -> :ok
    end

    result
  end

  @doc """
  Updates adapter health metrics.

  ## Examples

      iex> update_adapter_health(adapter, %{healthy: true, operations_per_second: 100})
      {:ok, %Adapter{}}

  """
  @spec update_adapter_health(Adapter.t(), health_attrs()) ::
          {:ok, Adapter.t()} | {:error, changeset()}
  @spec update_adapter_health(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_adapter_health(%Adapter{} = adapter, attrs) do
    result =
      adapter
      |> Adapter.health_changeset(attrs)
      |> Repo.update()

    # Invalidate dashboard cache on successful health update
    case result do
      {:ok, _adapter} -> invalidate_dashboard_cache()
      {:error, _} -> :ok
    end

    result
  end

  @doc """
  Updates adapter status.

  ## Examples

      iex> update_adapter_status(adapter, %{status: "active"})
      {:ok, %Adapter{}}

  """
  @spec update_adapter_status(Adapter.t(), status_attrs()) ::
          {:ok, Adapter.t()} | {:error, changeset()}
  @spec update_adapter_status(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_adapter_status(%Adapter{} = adapter, attrs) do
    adapter
    |> Adapter.status_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes an adapter.

  ## Examples

      iex> delete_adapter(adapter)
      {:ok, %Adapter{}}

      iex> delete_adapter(adapter)
      {:error, %Ecto.Changeset{}}

  """
  @spec delete_adapter(Adapter.t()) :: {:ok, Adapter.t()} | {:error, changeset()}
  def delete_adapter(%Adapter{} = adapter) do
    result = Repo.delete(adapter)

    # Invalidate dashboard cache on successful delete
    case result do
      {:ok, _adapter} -> invalidate_dashboard_cache()
      {:error, _} -> :ok
    end

    result
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking adapter changes.

  ## Examples

      iex> change_adapter(adapter)
      %Ecto.Changeset{data: %Adapter{}}

  """
  @spec change_adapter(Adapter.t(), adapter_attrs()) :: changeset()
  def change_adapter(%Adapter{} = adapter, attrs \\ %{}) do
    Adapter.changeset(adapter, attrs)
  end

  @doc """
  Returns the total number of operations across all adapters.
  """
  @spec total_operations() :: non_neg_integer()
  def total_operations do
    from(a in Adapter, select: sum(a.total_operations))
    |> Repo.one()
    |> case do
      nil ->
        0

      %Decimal{} = total ->
        total
        |> Decimal.round(0)
        |> Decimal.to_integer()

      total when is_number(total) ->
        total

      _ ->
        0
    end
  end

  @doc """
  Returns the current operations per second across all adapters.
  """
  @spec current_operations_per_second() :: non_neg_integer()
  def current_operations_per_second do
    from(a in Adapter, select: sum(a.operations_per_second))
    |> Repo.one()
    |> case do
      nil ->
        0

      %Decimal{} = total ->
        total
        |> Decimal.round(0)
        |> Decimal.to_integer()

      total when is_number(total) ->
        total

      _ ->
        0
    end
  end

  @doc """
  Returns the average latency across all adapters.
  """
  @spec average_latency() :: non_neg_integer()
  def average_latency do
    from(a in Adapter,
      where: a.healthy == true,
      select: avg(a.average_latency_ms)
    )
    |> Repo.one()
    |> case do
      nil ->
        0

      %Decimal{} = average ->
        average
        |> Decimal.round(0)
        |> Decimal.to_integer()

      average when is_number(average) ->
        round(average)

      _ ->
        0
    end
  end

  @doc """
  Returns the top performing adapters by operations per second.
  """
  @spec top_performers(non_neg_integer()) :: [Adapter.t()]
  def top_performers(limit \\ 4) do
    from(a in Adapter,
      where: a.healthy == true,
      order_by: [desc: a.operations_per_second],
      limit: ^limit
    )
    |> Repo.all()
  end

  @doc """
  Returns adapter statistics for dashboard display.
  OPTIMIZED: Single query with aggregations instead of 6 separate queries.
  Uses caching layer for sub-second response times.
  """
  @spec get_dashboard_stats() :: dashboard_stats()
  def get_dashboard_stats do
    case Process.whereis(Prismatic.Adapters.DashboardCache) do
      nil ->
        # Cache not available, fall back to direct query
        get_dashboard_stats_uncached()

      _pid ->
        # Use cached version with defensive fallback
        try do
          Prismatic.Adapters.DashboardCache.get_dashboard_stats()
        rescue
          # GenServer may be crashed/unresponsive - fallback to uncached
          error ->
            Logger.warning("DashboardCache call failed, falling back to uncached query",
              error: inspect(error)
            )

            get_dashboard_stats_uncached()
        end
    end
  end

  @doc """
  Returns adapter statistics WITHOUT caching.
  Used internally by the caching layer.
  """
  @spec get_dashboard_stats_uncached() :: dashboard_stats()
  def get_dashboard_stats_uncached do
    # Single query to get all aggregated statistics
    stats_query =
      from(a in Adapter,
        select: %{
          total_adapters: count(a.id),
          healthy_adapters: filter(count(a.id), a.healthy == true),
          total_operations: sum(a.total_operations),
          current_ops_per_second: sum(a.operations_per_second),
          avg_latency: filter(avg(a.average_latency_ms), a.healthy == true),
          total_error_count: sum(a.error_count)
        }
      )

    aggregated_stats = Repo.one(stats_query)

    # Separate query for top performers (limited records, highly optimized by index)
    top_performers_list =
      from(a in Adapter,
        where: a.healthy == true,
        order_by: [desc: a.operations_per_second],
        limit: 4,
        select: a
      )
      |> Repo.all()

    %{
      total_adapters: aggregated_stats.total_adapters || 0,
      healthy_adapters: aggregated_stats.healthy_adapters || 0,
      total_operations:
        case aggregated_stats.total_operations do
          %Decimal{} = total -> total |> Decimal.round(0) |> Decimal.to_integer()
          nil -> 0
          total when is_integer(total) -> total
        end,
      current_ops_per_second:
        case aggregated_stats.current_ops_per_second do
          %Decimal{} = total -> total |> Decimal.round(0) |> Decimal.to_integer()
          nil -> 0
          total when is_integer(total) -> total
        end,
      average_latency:
        case aggregated_stats.avg_latency do
          %Decimal{} = avg -> avg |> Decimal.round(2) |> Decimal.to_float() |> round()
          nil -> 0
          avg when is_float(avg) -> round(avg)
          avg when is_integer(avg) -> avg
        end,
      top_performers: top_performers_list,
      error_count: aggregated_stats.total_error_count || 0
    }
  end

  @doc """
  Performs a health check on all adapters and updates their status.
  """
  @spec health_check_all() :: :ok
  def health_check_all do
    adapters = list_adapters()

    Enum.each(adapters, fn adapter ->
      # Simulate health check - in real implementation, this would
      # actually test the adapter connection
      healthy = simulate_health_check(adapter)

      update_adapter_health(adapter, %{
        healthy: healthy,
        last_health_check: DateTime.utc_now() |> DateTime.truncate(:second),
        operations_per_second: if(healthy, do: :rand.uniform(1000) + 100, else: 0),
        average_latency_ms: if(healthy, do: :rand.uniform(50) + 10, else: 0)
      })
    end)
  end

  @doc """
  Simulates creating sample adapters for development/testing.
  """
  @spec create_sample_adapters() :: :ok
  def create_sample_adapters do
    sample_adapters = [
      # Core adapters for system functionality
      %{
        name: "cache",
        type: "ets",
        description: "High-performance in-memory cache",
        configuration: %{"max_size" => 1_000_000, "ttl" => 3600},
        status: "active"
      },
      %{
        name: "database",
        type: "ecto",
        description: "Primary PostgreSQL database",
        configuration: %{
          "database" => "prismatic_dev",
          "username" => "postgres",
          "hostname" => "localhost",
          "port" => 5432
        },
        status: "active"
      },
      %{
        name: "search",
        type: "meilisearch",
        description: "Full-text search engine",
        configuration: %{
          "host" => "localhost:7700",
          "index" => "main"
        },
        status: "inactive"
      },

      # Meta-adapters: "Eat your own dog food" - adapters that store adapter configuration
      %{
        name: "adapter_registry",
        type: "ets",
        description: "Meta-adapter: Stores adapter registry and configuration cache",
        configuration: %{
          "max_size" => 10_000,
          "table_name" => "adapter_registry",
          "purpose" => "meta_storage"
        },
        status: "active"
      },
      %{
        name: "adapter_metrics",
        type: "ecto",
        description: "Meta-adapter: Stores adapter performance metrics and health data",
        configuration: %{
          "database" => "prismatic_dev",
          "username" => "postgres",
          "hostname" => "localhost",
          "port" => 5432,
          "table" => "adapter_metrics",
          "purpose" => "meta_storage"
        },
        status: "active"
      },
      %{
        name: "adapter_search",
        type: "meilisearch",
        description: "Meta-adapter: Searchable index of adapter configurations and documentation",
        configuration: %{
          "host" => "localhost:7700",
          "index" => "adapters",
          "purpose" => "meta_storage"
        },
        status: "active"
      }
    ]

    Enum.each(sample_adapters, fn attrs ->
      case get_adapter_by_name(attrs.name) do
        nil -> create_adapter(attrs)
        _existing -> :ok
      end
    end)
  end

  # Private helper to simulate health checks
  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_health_check(adapter) do
    # Simulate different health states based on adapter type
    case adapter.type do
      # ETS is usually always healthy
      "ets" -> true
      # 90% healthy
      "ecto" -> :rand.uniform() > 0.1
      # 80% healthy
      "meilisearch" -> :rand.uniform() > 0.2
      # 85% healthy
      "kuzudb" -> :rand.uniform() > 0.15
      # 70% healthy
      _ -> :rand.uniform() > 0.3
    end
  end

  # Private helper to invalidate dashboard cache
  defp invalidate_dashboard_cache do
    case Process.whereis(Prismatic.Adapters.DashboardCache) do
      nil ->
        # Cache not running, skip invalidation
        :ok

      _pid ->
        Prismatic.Adapters.DashboardCache.invalidate_adapter_cache()
    end
  end
end
