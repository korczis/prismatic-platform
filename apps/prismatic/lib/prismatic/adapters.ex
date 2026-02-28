defmodule Prismatic.Adapters do
  @moduledoc """
  The Adapters context.

  Manages storage adapters in the Prismatic system, including creation, configuration,
  health monitoring, and performance metrics tracking.
  """

  import Ecto.Query, warn: false
  alias Prismatic.Repo
  alias Prismatic.Adapters.Adapter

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
    Repo.all(Adapter)
  end

  @doc """
  Returns the list of active adapters.
  """
  @spec list_active_adapters() :: [Adapter.t()]
  def list_active_adapters do
    from(a in Adapter, where: a.status == "active")
    |> Repo.all()
  end

  @doc """
  Returns the list of healthy adapters.
  """
  @spec list_healthy_adapters() :: [Adapter.t()]
  def list_healthy_adapters do
    from(a in Adapter, where: a.healthy == true)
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
    %Adapter{}
    |> Adapter.changeset(attrs)
    |> Repo.insert()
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
    adapter
    |> Adapter.changeset(attrs)
    |> Repo.update()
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
    adapter
    |> Adapter.health_changeset(attrs)
    |> Repo.update()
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
    Repo.delete(adapter)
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
  """
  @spec get_dashboard_stats() :: dashboard_stats()
  def get_dashboard_stats do
    adapters = list_adapters()
    healthy_adapters = Enum.filter(adapters, & &1.healthy)

    %{
      total_adapters: length(adapters),
      healthy_adapters: length(healthy_adapters),
      total_operations: total_operations(),
      current_ops_per_second: current_operations_per_second(),
      average_latency: average_latency(),
      top_performers: top_performers(),
      error_count: Enum.sum(Enum.map(adapters, & &1.error_count))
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
end
