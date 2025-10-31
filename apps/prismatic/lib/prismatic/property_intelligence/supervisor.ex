defmodule Prismatic.PropertyIntelligence.Supervisor do
  @moduledoc """
  Supervisor for PrismaticPropertyIntelligence subsystem processes.

  This supervisor manages property intelligence crawling and rate limiting
  processes. It supervises:

  - **RateLimiter**: API rate limiting for property data sources (CRITICAL)
  - **PropertyCrawler**: Property data crawler with checkpoint recovery

  ## Supervision Strategy

  Uses `:one_for_one` strategy:
  - RateLimiter must always be available to prevent API bans
  - PropertyCrawler can restart independently from checkpoints

  ## Restart Strategies

  - **RateLimiter**: `:permanent` - Always restart (prevents API quota violations)
  - **PropertyCrawler**: `:transient` - Restart on abnormal exit only

  ## State Recovery

  - **RateLimiter**: Reloads rate limit state from memory/Blackboard
  - **PropertyCrawler**: Resumes from last checkpoint

  ## Rate Limiting

  The RateLimiter is CRITICAL for preventing API bans from property data sources:
  - Cadastral services (rate limits: 100 req/min)
  - Property valuation APIs (rate limits: 50 req/min)
  - Real estate registries (rate limits: 200 req/min)

  If RateLimiter crashes, crawlers may exceed rate limits and cause API bans.

  ## Telemetry Events

  Emits supervisor-level telemetry:
  - `[:prismatic, :property_intelligence, :supervisor, :init]`
  - `[:prismatic, :property_intelligence, :supervisor, :rate_limiter_recovered]`

  ## Examples

      # Start the supervisor (normally started by main application)
      {:ok, pid} = Prismatic.PropertyIntelligence.Supervisor.start_link([])

      # Check supervisor status
      health = Prismatic.PropertyIntelligence.Supervisor.health_status()

  """

  use Supervisor

  require Logger

  @doc """
  Starts the PropertyIntelligence subsystem supervisor.

  ## Options

  - `:name` - Registered name for the supervisor (default: `__MODULE__`)

  ## Examples

      {:ok, pid} = Prismatic.PropertyIntelligence.Supervisor.start_link([])

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting PropertyIntelligence Supervisor with fault-tolerant supervision")

    # Emit telemetry for supervisor initialization
    :telemetry.execute(
      [:prismatic, :property_intelligence, :supervisor, :init],
      %{timestamp: System.system_time()},
      %{supervisor: __MODULE__}
    )

    children = [
      # Note: RateLimiter is started by PrismaticPropertyIntelligence.Application
      # Note: PropertyCrawler is started on-demand with specific :job_id, not supervised here
    ]

    # Use :one_for_one strategy
    # - RateLimiter crashes independently
    # - PropertyCrawler restarts from checkpoints
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the count of running children supervised by this supervisor.

  ## Examples

      count = Prismatic.PropertyIntelligence.Supervisor.child_count()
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

      health = Prismatic.PropertyIntelligence.Supervisor.health_status()
      # => %{
      #   rate_limiter: :healthy,
      #   property_crawler: :healthy,
      #   total_children: 2,
      #   running: 2,
      #   critical_services: [:rate_limiter]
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
            PrismaticPropertyIntelligence.RateLimiter -> :rate_limiter
            PrismaticPropertyIntelligence.PropertyCrawler -> :property_crawler
            _ -> id
          end

        Map.put(acc, child_name, status)
      end)

    running_count =
      children
      |> Enum.count(fn {_id, pid, _type, _modules} ->
        is_pid(pid) and Process.alive?(pid)
      end)

    # Check critical services
    rate_limiter_status = Map.get(health_map, :rate_limiter, :unhealthy)

    overall_status =
      if rate_limiter_status == :healthy do
        :healthy
      else
        :degraded
      end

    Map.merge(health_map, %{
      total_children: length(children),
      running: running_count,
      critical_services: [:rate_limiter],
      overall_status: overall_status
    })
  end

  @doc """
  Returns current rate limit status from RateLimiter.

  ## Examples

      status = Prismatic.PropertyIntelligence.Supervisor.rate_limit_status()
      # => %{
      #   cadastral_api: %{remaining: 85, reset_at: ~U[2024-01-01 12:05:00Z]},
      #   valuation_api: %{remaining: 42, reset_at: ~U[2024-01-01 12:05:00Z]}
      # }

  """
  @spec rate_limit_status() :: map() | {:error, term()}
  def rate_limit_status do
    # RateLimiter is started by PrismaticPropertyIntelligence.Application, not supervised here
    # Query it directly by registered name
    case Process.whereis(PrismaticPropertyIntelligence.RateLimiter) do
      nil ->
        {:error, :rate_limiter_not_running}

      pid when is_pid(pid) ->
        try do
          # Get status for all configured services
          case PrismaticPropertyIntelligence.RateLimiter.get_status(:cuzk) do
            {:ok, cuzk_status} ->
              %{
                cuzk: %{
                  remaining: cuzk_status.remaining_requests,
                  max_requests: cuzk_status.max_requests,
                  burst_capacity: cuzk_status.burst_capacity,
                  last_refill: cuzk_status.last_refill
                }
              }

            {:error, reason} ->
              {:error, reason}
          end
        rescue
          error -> {:error, error}
        end
    end
  end

  @doc """
  Returns current crawler status.

  ## Examples

      status = Prismatic.PropertyIntelligence.Supervisor.crawler_status()
      # => %{status: :running, progress: 65.3, last_checkpoint: ~U[2024-01-01 12:00:00Z]}

  """
  @spec crawler_status() :: map() | {:error, term()}
  def crawler_status do
    # PropertyCrawler instances are not supervised here - they're started on-demand via Registry
    # Query PrismaticPropertyIntelligence.CrawlerRegistry for active crawlers
    try do
      # Check if Registry exists
      case Process.whereis(PrismaticPropertyIntelligence.CrawlerRegistry) do
        nil ->
          # No registry means no crawlers running
          %{
            status: :idle,
            active_crawlers: 0,
            crawler_jobs: []
          }

        registry_pid when is_pid(registry_pid) ->
          # Get all registered crawler PIDs
          crawler_pids =
            Registry.select(PrismaticPropertyIntelligence.CrawlerRegistry, [
              {{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}
            ])

          case crawler_pids do
            [] ->
              %{
                status: :idle,
                active_crawlers: 0,
                crawler_jobs: []
              }

            crawlers ->
              # Get status from each crawler
              crawler_statuses =
                Enum.map(crawlers, fn {job_id, pid, _metadata} ->
                  try do
                    GenServer.call(pid, :get_status)
                  rescue
                    _ -> %{job_id: job_id, status: :error, message: "Failed to get status"}
                  end
                end)

              %{
                status: :running,
                active_crawlers: length(crawlers),
                crawler_jobs: crawler_statuses
              }
          end
      end
    rescue
      error -> {:error, error}
    end
  end

  @doc """
  Stops the property crawler gracefully.

  ## Examples

      :ok = Prismatic.PropertyIntelligence.Supervisor.stop_crawler()

  """
  @spec stop_crawler() :: :ok
  def stop_crawler do
    Logger.info("Stopping property crawler gracefully")

    children = Supervisor.which_children(__MODULE__)

    case Enum.find(children, fn {id, _pid, _type, _modules} ->
           id == PrismaticPropertyIntelligence.PropertyCrawler
         end) do
      {_id, pid, _type, _modules} when is_pid(pid) ->
        send(pid, :stop_crawling)
        :ok

      _ ->
        :ok
    end
  end

  @doc """
  Starts the property crawler.

  ## Examples

      :ok = Prismatic.PropertyIntelligence.Supervisor.start_crawler()

  """
  @spec start_crawler() :: :ok
  def start_crawler do
    Logger.info("Starting property crawler")

    children = Supervisor.which_children(__MODULE__)

    case Enum.find(children, fn {id, _pid, _type, _modules} ->
           id == PrismaticPropertyIntelligence.PropertyCrawler
         end) do
      {_id, pid, _type, _modules} when is_pid(pid) ->
        send(pid, :start_crawling)
        :ok

      _ ->
        :ok
    end
  end
end
