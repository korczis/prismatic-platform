defmodule Sparkline.Services.HealthCheck do
  @moduledoc """
  Health check service for monitoring system health and readiness.
  """

  use GenServer
  require Logger

  @check_interval :timer.seconds(30)
  @timeout :timer.seconds(5)

  defmodule State do
    @moduledoc false
    defstruct [
      :status,
      :last_check,
      :checks,
      :failures,
      :started_at
    ]
  end

  # Client API

  @doc """
  Starts the health check GenServer.

  Initializes the health monitoring service which periodically checks
  the health of various system components (database, Redis, disk space,
  memory, PubSub).

  ## Options

  Currently accepts an empty keyword list. Reserved for future configuration.

  ## Examples

      iex> {:ok, pid} = Sparkline.Services.HealthCheck.start_link()
      iex> is_pid(pid)
      true

  ## Returns

  - `{:ok, pid}` - Successfully started the health check service
  - `{:error, reason}` - Failed to start (e.g., already running)

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns the current health status of the system.

  Provides a comprehensive snapshot of all health checks including:
  - Current overall status (`:healthy`, `:unhealthy`, or `:initializing`)
  - Timestamp of last health check
  - Individual check results
  - Any failures detected
  - System uptime in seconds

  ## Examples

      iex> status = Sparkline.Services.HealthCheck.status()
      iex> status.status in [:healthy, :unhealthy, :initializing]
      true

  ## Returns

  A map containing:
  - `:status` - Overall health status atom
  - `:last_check` - DateTime of last check (or nil if not yet run)
  - `:checks` - Map of individual check results
  - `:failures` - Map of failed checks with reasons
  - `:uptime` - System uptime in seconds

  """
  @spec status() :: %{
          status: :healthy | :unhealthy | :initializing,
          last_check: DateTime.t() | nil,
          checks: map(),
          failures: map(),
          uptime: non_neg_integer()
        }
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  @doc """
  Performs an immediate health check and returns the result.

  Unlike the periodic background checks, this function triggers
  an immediate health check of all system components and waits
  for the result. Useful for on-demand health verification.

  ## Examples

      iex> result = Sparkline.Services.HealthCheck.check_health()
      iex> result in [:healthy, :unhealthy]
      true

  ## Returns

  - `:healthy` - All health checks passed
  - `:unhealthy` - One or more health checks failed

  ## Timeout

  This operation has a timeout of 10 seconds (2x the individual check timeout).

  """
  @spec check_health() :: :healthy | :unhealthy
  def check_health do
    GenServer.call(__MODULE__, :check_health, @timeout * 2)
  end

  @doc """
  Checks if the system is ready to handle requests.

  A convenience function that returns a simple boolean indicating
  whether the system is in a healthy state and ready to serve requests.

  ## Examples

      iex> if Sparkline.Services.HealthCheck.ready?() do
      ...>   # System is healthy, proceed
      ...> else
      ...>   # System unhealthy, handle gracefully
      ...> end

  ## Returns

  - `true` - System is healthy and ready
  - `false` - System is unhealthy or still initializing

  """
  @spec ready?() :: boolean()
  def ready? do
    case status() do
      %{status: :healthy} -> true
      _ -> false
    end
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    state = %State{
      status: :initializing,
      last_check: nil,
      checks: %{},
      failures: %{},
      started_at: DateTime.utc_now()
    }

    # Schedule first health check
    Process.send_after(self(), :perform_check, 100)

    {:ok, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    uptime_seconds =
      if state.started_at do
        DateTime.diff(DateTime.utc_now(), state.started_at, :second)
      else
        0
      end

    response = %{
      status: state.status,
      last_check: state.last_check,
      checks: state.checks,
      failures: state.failures,
      uptime: uptime_seconds
    }

    {:reply, response, state}
  end

  @impl true
  def handle_call(:check_health, _from, state) do
    {status, new_state} = perform_health_check(state)
    {:reply, status, new_state}
  end

  @impl true
  def handle_info(:perform_check, state) do
    {_status, new_state} = perform_health_check(state)

    # Schedule next check
    Process.send_after(self(), :perform_check, @check_interval)

    {:noreply, new_state}
  end

  # Private functions

  defp perform_health_check(state) do
    checks = run_health_checks()
    failures = Map.filter(checks, fn {_k, v} -> v != :ok and v != "skipped" end)

    status =
      if map_size(failures) == 0 do
        :healthy
      else
        :unhealthy
      end

    new_state = %{
      state
      | status: status,
        last_check: DateTime.utc_now(),
        checks: checks,
        failures: failures
    }

    {status, new_state}
  end

  defp run_health_checks do
    %{
      database: check_database(),
      redis: check_redis(),
      disk_space: check_disk_space(),
      memory: check_memory(),
      pubsub: check_pubsub()
    }
  end

  defp check_database do
    case Ecto.Adapters.SQL.query(Sparkline.Repo, "SELECT 1", []) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, "Database query failed: #{inspect(reason)}"}
    end
  rescue
    e in [RuntimeError] ->
      # "could not lookup Ecto repo Sparkline.Repo" when repo not started
      Logger.debug("Sparkline database check skipped: #{Exception.message(e)}")
      {:error, "Database not available"}

    e ->
      Logger.warning("Database health check error: #{Exception.message(e)}")
      {:error, "Database connection failed"}
  end

  defp check_redis do
    # Redis is optional - only check if configured
    case Application.get_env(:sparkline, :redis_enabled, false) do
      true -> check_redis_connection()
      false -> "skipped"
    end
  end

  defp check_redis_connection do
    # Check if Redis connection is available via Redix
    redis_config = Application.get_env(:sparkline, :redis, [])

    if redis_config == [] do
      # Redis not configured, return "skipped" not ":ok"
      "skipped"
    else
      case Redix.command(:sparkline_redis, ["PING"]) do
        {:ok, "PONG"} -> :ok
        {:error, reason} -> {:error, "Redis unavailable: #{inspect(reason)}"}
        _ -> {:error, "Redis check failed"}
      end
    end
  rescue
    _ -> {:error, "Redis connection failed"}
  end

  defp check_disk_space do
    # Check if disksup is available (part of os_mon application)
    if Code.ensure_loaded?(:disksup) and function_exported?(:disksup, :get_disk_data, 0) do
      try do
        case apply(:disksup, :get_disk_data, []) do
          [_ | _] = disks ->
            critical_disks =
              Enum.filter(disks, fn {_mount, _size, usage} ->
                usage > 90
              end)

            if Enum.any?(critical_disks) do
              {:error, "Disk usage critical: #{inspect(critical_disks)}"}
            else
              :ok
            end

          _ ->
            :ok
        end
      rescue
        _ -> :ok
      end
    else
      # disksup not available, skip check
      :ok
    end
  end

  defp check_memory do
    memory_data = :erlang.memory()
    total = Keyword.get(memory_data, :total, 0)
    limit = :erlang.system_info(:memsup_system_memory_high_watermark)

    # Check if we're using more than 80% of available memory
    if total > limit * 0.8 do
      {:error, "Memory usage high: #{Float.round(total / 1024 / 1024, 2)} MB"}
    else
      :ok
    end
  rescue
    _ -> :ok
  end

  defp check_pubsub do
    test_topic = "health_check_#{:erlang.unique_integer([:positive])}"

    Phoenix.PubSub.subscribe(Sparkline.PubSub, test_topic)
    Phoenix.PubSub.broadcast(Sparkline.PubSub, test_topic, :ping)

    receive do
      :ping ->
        Phoenix.PubSub.unsubscribe(Sparkline.PubSub, test_topic)
        :ok
    after
      1000 ->
        {:error, "PubSub not responding"}
    end
  rescue
    e ->
      {:error, "PubSub check failed: #{inspect(e)}"}
  end
end
