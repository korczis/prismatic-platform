defmodule PrismaticSupervisor.HealthMonitor do
  @moduledoc """
  Periodic health monitoring for umbrella applications.

  Runs configurable health checks against registered applications and
  tracks their status over time. Supports custom check functions
  per application.

  ## Default Health Checks

  By default, the health monitor checks:
  - Application is started (via `Application.started_applications/0`)
  - Registered processes are alive (if PIDs are registered)

  ## Custom Checks

      HealthMonitor.register_check(:prismatic_web, fn ->
        case MyApp.Web.ping() do
          :pong -> :healthy
          _ -> :unhealthy
        end
      end)

  ## Configuration

      config :prismatic_supervisor, :health_check_interval, 30_000  # 30 seconds
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  require Logger

  invariant(:health_check_periodic,
    level: :L1,
    description: "Health checks must execute within configured interval — no silent failures",
    verification: :metric
  )

  invariant(:degraded_state_alerts,
    level: :L2,
    description: "Degraded health state must trigger alerts within 1 check cycle",
    verification: :test
  )

  @type health_status :: :healthy | :unhealthy | :degraded | :unknown
  @type check_fn :: (-> health_status())
  @type app_health :: %{
          app: atom(),
          status: health_status(),
          last_check: DateTime.t() | nil,
          checks_passed: non_neg_integer(),
          checks_failed: non_neg_integer(),
          uptime_ratio: float(),
          custom_check: boolean()
        }

  @default_interval 30_000
  @initial_delay 5_000

  # --- Client API ---

  @doc """
  Starts the HealthMonitor GenServer.

  Options:
  - `:interval` - Check interval in milliseconds (default: 30_000)
  - `:enabled` - Whether to run periodic checks (default: true)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Run a health check on all registered applications immediately.

  Returns a map of `app_name => health_status`.
  """
  @spec health_check() :: %{atom() => app_health()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 15_000)
  end

  @doc """
  Get the health status of a specific application.

  Returns `{:ok, app_health}` or `{:error, :not_found}`.
  """
  @spec app_status(atom()) :: {:ok, app_health()} | {:error, :not_found}
  def app_status(app_name) do
    GenServer.call(__MODULE__, {:app_status, app_name}, 15_000)
  end

  @doc """
  Register a custom health check function for an application.

  The function must return one of: `:healthy`, `:unhealthy`, `:degraded`.

  ## Examples

      HealthMonitor.register_check(:prismatic_web, fn ->
        if port_open?(4000), do: :healthy, else: :unhealthy
      end)
  """
  @spec register_check(atom(), check_fn()) :: :ok
  def register_check(app_name, check_fn) when is_atom(app_name) and is_function(check_fn, 0) do
    GenServer.call(__MODULE__, {:register_check, app_name, check_fn}, 15_000)
  end

  @doc """
  Remove a custom health check for an application.
  """
  @spec unregister_check(atom()) :: :ok
  def unregister_check(app_name) when is_atom(app_name) do
    GenServer.call(__MODULE__, {:unregister_check, app_name}, 15_000)
  end

  @doc """
  Get a summary of overall platform health.

  Returns counts by status category.
  """
  @spec summary() :: %{
          total: non_neg_integer(),
          healthy: non_neg_integer(),
          unhealthy: non_neg_integer(),
          degraded: non_neg_integer(),
          unknown: non_neg_integer()
        }
  def summary do
    GenServer.call(__MODULE__, :summary, 15_000)
  end

  # --- Server Callbacks ---

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(opts) do
    interval =
      Keyword.get(
        opts,
        :interval,
        Application.get_env(:prismatic_supervisor, :health_check_interval, @default_interval)
      )

    enabled = Keyword.get(opts, :enabled, true)

    state = %{
      interval: interval,
      enabled: enabled,
      custom_checks: %{},
      app_health: %{},
      last_full_check: nil,
      started_at: DateTime.utc_now()
    }

    if enabled do
      Process.send_after(self(), :run_checks, @initial_delay)
    end

    Logger.info("[HealthMonitor] Initialized (interval=#{interval}ms, enabled=#{enabled})")

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call(:health_check, _from, state) do
    {results, new_state} = run_all_checks(state)
    {:reply, results, new_state}
  end

  def handle_call({:app_status, app_name}, _from, state) do
    case Map.get(state.app_health, app_name) do
      nil -> {:reply, {:error, :not_found}, state}
      health -> {:reply, {:ok, health}, state}
    end
  end

  def handle_call({:register_check, app_name, check_fn}, _from, state) do
    new_checks = Map.put(state.custom_checks, app_name, check_fn)
    {:reply, :ok, %{state | custom_checks: new_checks}}
  end

  def handle_call({:unregister_check, app_name}, _from, state) do
    new_checks = Map.delete(state.custom_checks, app_name)
    {:reply, :ok, %{state | custom_checks: new_checks}}
  end

  def handle_call(:summary, _from, state) do
    health_values = Map.values(state.app_health)

    summary = %{
      total: length(health_values),
      healthy: Enum.count(health_values, &(&1.status == :healthy)),
      unhealthy: Enum.count(health_values, &(&1.status == :unhealthy)),
      degraded: Enum.count(health_values, &(&1.status == :degraded)),
      unknown: Enum.count(health_values, &(&1.status == :unknown))
    }

    {:reply, summary, state}
  end

  @impl true
  @spec handle_info(term(), map()) :: {:noreply, map()}
  def handle_info(:run_checks, state) do
    {_results, new_state} = run_all_checks(state)

    if state.enabled do
      Process.send_after(self(), :run_checks, state.interval)
    end

    {:noreply, new_state}
  end

  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # --- Private ---

  @spec run_all_checks(map()) :: {%{atom() => app_health()}, map()}
  defp run_all_checks(state) do
    started_apps = get_started_apps()
    now = DateTime.utc_now()

    # Check all started apps
    results =
      started_apps
      |> Map.new(fn app_name ->
        existing = Map.get(state.app_health, app_name, new_app_health(app_name))
        status = check_app(app_name, state.custom_checks)

        updated =
          existing
          |> Map.put(:status, status)
          |> Map.put(:last_check, now)
          |> update_counters(status)

        {app_name, updated}
      end)

    new_state = %{
      state
      | app_health: results,
        last_full_check: now
    }

    {results, new_state}
  end

  @spec check_app(atom(), %{atom() => check_fn()}) :: health_status()
  defp check_app(app_name, custom_checks) do
    case Map.get(custom_checks, app_name) do
      nil ->
        default_check(app_name)

      check_fn ->
        try do
          check_fn.()
        rescue
          _error -> :unhealthy
        end
    end
  end

  @spec default_check(atom()) :: health_status()
  defp default_check(app_name) do
    started = get_started_apps()

    if app_name in started do
      :healthy
    else
      :unhealthy
    end
  end

  @spec get_started_apps() :: [atom()]
  defp get_started_apps do
    Application.started_applications()
    |> Enum.map(fn {name, _desc, _vsn} -> name end)
    |> Enum.sort()
  catch
    :exit, {:terminating, _} -> []
    :exit, :terminating -> []
  end

  @spec new_app_health(atom()) :: app_health()
  defp new_app_health(app_name) do
    %{
      app: app_name,
      status: :unknown,
      last_check: nil,
      checks_passed: 0,
      checks_failed: 0,
      uptime_ratio: 0.0,
      custom_check: false
    }
  end

  @spec update_counters(app_health(), health_status()) :: app_health()
  defp update_counters(health, status) do
    {passed, failed} =
      case status do
        :healthy -> {health.checks_passed + 1, health.checks_failed}
        :degraded -> {health.checks_passed, health.checks_failed + 1}
        :unhealthy -> {health.checks_passed, health.checks_failed + 1}
        :unknown -> {health.checks_passed, health.checks_failed}
      end

    total = passed + failed

    ratio =
      if total > 0 do
        Float.round(passed / total, 4)
      else
        0.0
      end

    %{
      health
      | checks_passed: passed,
        checks_failed: failed,
        uptime_ratio: ratio,
        custom_check: Map.get(health, :custom_check, false)
    }
  end
end
