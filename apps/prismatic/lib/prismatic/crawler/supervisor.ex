defmodule Prismatic.Crawler.Supervisor do
  @moduledoc """
  Supervisor for PrismaticCrawler subsystem processes.

  This supervisor provides a supervision point for dynamically started crawler processes.
  Currently, it supervises no permanent children - crawlers are started on-demand.

  **Note**: StateManager is managed by PrismaticCrawler.Application, not this supervisor.
  **Note**: Crawlers (CzechRegistryCrawler, PodnikatelCrawler) are started on-demand, not supervised here.

  ## Supervision Strategy

  Uses `:one_for_one` strategy for dynamically added children.

  ## Telemetry Events

  Emits supervisor-level telemetry:
  - `[:prismatic, :crawler, :supervisor, :init]`

  ## Examples

      # Start the supervisor (normally started by main application)
      {:ok, pid} = Prismatic.Crawler.Supervisor.start_link([])

      # Check supervisor status
      health = Prismatic.Crawler.Supervisor.health_status()

  """

  use Supervisor

  require Logger

  @doc """
  Starts the Crawler subsystem supervisor.

  ## Options

  - `:name` - Registered name for the supervisor (default: `__MODULE__`)

  ## Examples

      {:ok, pid} = Prismatic.Crawler.Supervisor.start_link([])

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting Crawler Supervisor with fault-tolerant supervision")

    # Emit telemetry for supervisor initialization
    :telemetry.execute(
      [:prismatic, :crawler, :supervisor, :init],
      %{timestamp: System.system_time()},
      %{supervisor: __MODULE__}
    )

    children = [
      # Note: StateManager is managed by PrismaticCrawler.Application
      # Note: Crawlers are started on-demand, not supervised here
    ]

    # Use :one_for_one strategy
    # - Individual crawlers restart from checkpoints
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the count of running children supervised by this supervisor.

  ## Examples

      count = Prismatic.Crawler.Supervisor.child_count()
      # => 2

  """
  @spec child_count() :: non_neg_integer()
  def child_count do
    __MODULE__
    |> Supervisor.which_children()
    |> length()
  end

  @doc """
  Returns health status of all supervised children.

  ## Examples

      health = Prismatic.Crawler.Supervisor.health_status()
      # => %{
      #   czech_registry_crawler: :healthy,
      #   podnikatel_crawler: :healthy,
      #   total_children: 2,
      #   running: 2
      # }

  """
  @spec health_status() :: map()
  def health_status do
    children = Supervisor.which_children(__MODULE__)

    health_map =
      children
      |> Enum.reduce(%{}, fn {id, pid, _type, _modules}, acc ->
        status =
          cond do
            is_pid(pid) and Process.alive?(pid) -> :healthy
            pid == :restarting -> :restarting
            pid == :undefined -> :not_started
            true -> :unhealthy
          end

        child_name =
          case id do
            PrismaticCrawler.CzechRegistryCrawler -> :czech_registry_crawler
            PrismaticCrawler.PodnikatelCrawler -> :podnikatel_crawler
            _ -> id
          end

        Map.put(acc, child_name, status)
      end)

    running_count =
      children
      |> Enum.count(fn {_id, pid, _type, _modules} ->
        is_pid(pid) and Process.alive?(pid)
      end)

    overall_status =
      if running_count == length(children) do
        :healthy
      else
        :degraded
      end

    Map.merge(health_map, %{
      total_children: length(children),
      running: running_count,
      overall_status: overall_status
    })
  end

  @doc """
  Returns the current status of all crawlers.

  ## Examples

      status = Prismatic.Crawler.Supervisor.crawler_status()
      # => %{
      #   czech_registry: %{status: :running, progress: 45.2},
      #   podnikatel: %{status: :idle, last_run: ~U[2024-01-01 12:00:00Z]}
      # }

  """
  @spec crawler_status() :: map()
  def crawler_status do
    children = Supervisor.which_children(__MODULE__)

    Enum.reduce(children, %{}, fn {id, pid, _type, _modules}, acc ->
      case id do
        PrismaticCrawler.CzechRegistryCrawler ->
          status =
            if is_pid(pid) and Process.alive?(pid) do
              try do
                # TODO: Implement actual status retrieval via GenServer.call
                %{status: :running, progress: 0.0}
              rescue
                _error -> %{status: :error}
              end
            else
              %{status: :stopped}
            end

          Map.put(acc, :czech_registry, status)

        PrismaticCrawler.PodnikatelCrawler ->
          status =
            if is_pid(pid) and Process.alive?(pid) do
              try do
                # TODO: Implement actual status retrieval via GenServer.call
                %{status: :running, progress: 0.0}
              rescue
                _error -> %{status: :error}
              end
            else
              %{status: :stopped}
            end

          Map.put(acc, :podnikatel, status)

        _ ->
          acc
      end
    end)
  end

  @doc """
  Stops all crawlers gracefully.

  Useful for maintenance or before system shutdown.

  ## Examples

      :ok = Prismatic.Crawler.Supervisor.stop_all_crawlers()

  """
  @spec stop_all_crawlers() :: :ok
  def stop_all_crawlers do
    Logger.info("Stopping all crawlers gracefully")

    children = Supervisor.which_children(__MODULE__)

    Enum.each(children, fn {id, pid, _type, _modules} ->
      case id do
        id
        when id in [
               PrismaticCrawler.CzechRegistryCrawler,
               PrismaticCrawler.PodnikatelCrawler
             ] ->
          if is_pid(pid) and Process.alive?(pid) do
            # Send stop message to crawler
            send(pid, :stop_crawling)
          end

        _ ->
          :ok
      end
    end)

    :ok
  end

  @doc """
  Starts all crawlers.

  ## Examples

      :ok = Prismatic.Crawler.Supervisor.start_all_crawlers()

  """
  @spec start_all_crawlers() :: :ok
  def start_all_crawlers do
    Logger.info("Starting all crawlers")

    children = Supervisor.which_children(__MODULE__)

    Enum.each(children, fn {id, pid, _type, _modules} ->
      case id do
        id
        when id in [
               PrismaticCrawler.CzechRegistryCrawler,
               PrismaticCrawler.PodnikatelCrawler
             ] ->
          if is_pid(pid) and Process.alive?(pid) do
            # Send start message to crawler
            send(pid, :start_crawling)
          end

        _ ->
          :ok
      end
    end)

    :ok
  end
end
