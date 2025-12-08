defmodule PrismaticCer.Monitoring.Health do
  @moduledoc """
  Health monitoring and automatic recovery for the monitoring system.

  Implements comprehensive health checks for:
  - Registry connectivity (ARES, ISIR, Commercial Register)
  - Worker process health
  - Oban queue health
  - Alert delivery health
  - Cache availability

  ## Features

  - Periodic health checks (every 30 seconds)
  - Automatic recovery actions
  - Circuit breaker pattern for failing sources
  - Health history tracking
  - Dashboard-ready health metrics

  ## Health States

  - `:healthy` - All systems operational
  - `:degraded` - Some sources unavailable, core functioning
  - `:unhealthy` - Critical systems failing
  - `:recovering` - Automatic recovery in progress
  """

  use GenServer

  require Logger

  alias PrismaticCer.Cache
  alias PrismaticCer.Monitoring.Supervisor, as: MonitoringSupervisor
  alias PrismaticCer.Monitoring.WebhookDelivery
  alias PrismaticOsintSources.Adapters.Czech.{Ares, ISIR, CommercialRegister}

  @type health_status :: :healthy | :degraded | :unhealthy | :recovering
  @type component :: :ares | :isir | :commercial_register | :workers | :oban | :cache | :webhooks

  @type health_report :: %{
          status: health_status(),
          components: %{component() => component_health()},
          last_check: DateTime.t(),
          uptime_seconds: non_neg_integer(),
          recovery_actions: [map()]
        }

  @type component_health :: %{
          status: :ok | :error | :degraded,
          last_check: DateTime.t(),
          error: term() | nil,
          consecutive_failures: non_neg_integer()
        }

  # Configuration
  @health_check_interval_ms 30_000
  @recovery_threshold 3
  @circuit_breaker_cooldown_ms 60_000

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the health monitoring GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets the current health report.
  """
  @spec get_health_report() :: health_report()
  def get_health_report do
    GenServer.call(__MODULE__, :get_health_report, 10_000)
  end

  @doc """
  Gets the overall health status.
  """
  @spec get_status() :: health_status()
  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  @doc """
  Forces an immediate health check.
  """
  @spec check_now() :: health_report()
  def check_now do
    GenServer.call(__MODULE__, :check_now, 30_000)
  end

  @doc """
  Checks if a specific component is available (circuit breaker aware).
  """
  @spec component_available?(component()) :: boolean()
  def component_available?(component) do
    GenServer.call(__MODULE__, {:component_available, component}, 5_000)
  end

  @doc """
  Reports a component failure (for circuit breaker).
  """
  @spec report_failure(component(), term()) :: :ok
  def report_failure(component, error) do
    GenServer.cast(__MODULE__, {:report_failure, component, error})
  end

  @doc """
  Reports a component success (for circuit breaker recovery).
  """
  @spec report_success(component()) :: :ok
  def report_success(component) do
    GenServer.cast(__MODULE__, {:report_success, component})
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(_opts) do
    schedule_health_check()

    state = %{
      started_at: System.monotonic_time(:second),
      components: initialize_components(),
      overall_status: :healthy,
      last_check: nil,
      recovery_actions: [],
      circuit_breakers: %{}
    }

    Logger.info("Monitoring health checker started")
    {:ok, state}
  end

  @impl true
  def handle_call(:get_health_report, _from, state) do
    report = build_health_report(state)
    {:reply, report, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    {:reply, state.overall_status, state}
  end

  @impl true
  def handle_call(:check_now, _from, state) do
    new_state = perform_health_check(state)
    report = build_health_report(new_state)
    {:reply, report, new_state}
  end

  @impl true
  def handle_call({:component_available, component}, _from, state) do
    available = component_available_internal?(state, component)
    {:reply, available, state}
  end

  @impl true
  def handle_cast({:report_failure, component, error}, state) do
    new_state = record_component_failure(state, component, error)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:report_success, component}, state) do
    new_state = record_component_success(state, component)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state = perform_health_check(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Helpers
  # ============================================================================

  defp now do
    DateTime.utc_now() |> DateTime.truncate(:second)
  end

  defp build_health_status(status, error, failures, extra \\ %{}) do
    Map.merge(
      %{
        status: status,
        last_check: now(),
        error: error,
        consecutive_failures: failures
      },
      extra
    )
  end

  # ============================================================================
  # Private Functions - Health Checks
  # ============================================================================

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval_ms)
  end

  defp initialize_components do
    components = [:ares, :isir, :commercial_register, :workers, :oban, :cache, :webhooks]

    Map.new(components, fn component ->
      {component,
       %{
         status: :ok,
         last_check: nil,
         error: nil,
         consecutive_failures: 0
       }}
    end)
  end

  defp perform_health_check(state) do
    Logger.debug("Performing health check")
    check_time = now()

    components =
      state.components
      |> Map.keys()
      |> Enum.map(fn component ->
        {component, check_component(component, state)}
      end)
      |> Map.new()

    overall_status = calculate_overall_status(components)
    recovery_actions = maybe_trigger_recovery(components, state.recovery_actions)

    emit_health_telemetry(overall_status, components)

    new_state = %{
      state
      | components: components,
        overall_status: overall_status,
        last_check: check_time,
        recovery_actions: recovery_actions
    }

    if state.overall_status != overall_status do
      Logger.warning(
        "Monitoring health status changed: #{state.overall_status} -> #{overall_status}"
      )
    end

    new_state
  end

  defp check_component(:ares, state) do
    if circuit_breaker_open?(state, :ares) do
      build_health_status(:degraded, :circuit_breaker_open, get_failures(state, :ares))
    else
      case Ares.health_check() do
        :ok ->
          build_health_status(:ok, nil, 0)

        {:error, reason} ->
          build_health_status(:error, reason, get_failures(state, :ares) + 1)
      end
    end
  rescue
    e ->
      build_health_status(:error, {:exception, e}, get_failures(state, :ares) + 1)
  end

  defp check_component(:isir, state) do
    if circuit_breaker_open?(state, :isir) do
      build_health_status(:degraded, :circuit_breaker_open, get_failures(state, :isir))
    else
      case ISIR.health_check() do
        :ok ->
          build_health_status(:ok, nil, 0)

        {:error, reason} ->
          build_health_status(:error, reason, get_failures(state, :isir) + 1)
      end
    end
  rescue
    e ->
      build_health_status(:error, {:exception, e}, get_failures(state, :isir) + 1)
  end

  defp check_component(:commercial_register, state) do
    if circuit_breaker_open?(state, :commercial_register) do
      failures = get_failures(state, :commercial_register)
      build_health_status(:degraded, :circuit_breaker_open, failures)
    else
      case CommercialRegister.health_check() do
        :ok ->
          build_health_status(:ok, nil, 0)

        {:error, reason} ->
          failures = get_failures(state, :commercial_register) + 1
          build_health_status(:error, reason, failures)
      end
    end
  rescue
    e ->
      failures = get_failures(state, :commercial_register) + 1
      build_health_status(:error, {:exception, e}, failures)
  end

  defp check_component(:workers, _state) do
    count = MonitoringSupervisor.count_monitors()
    build_health_status(:ok, nil, 0, %{active_workers: count})
  rescue
    e ->
      build_health_status(:error, {:exception, e}, 1)
  end

  defp check_component(:oban, _state) do
    case Process.whereis(Oban) do
      nil ->
        build_health_status(:degraded, :oban_not_running, 1)

      _pid ->
        build_health_status(:ok, nil, 0)
    end
  rescue
    _ ->
      build_health_status(:ok, nil, 0)
  end

  defp check_component(:cache, _state) do
    if Cache.table_exists?(:cer_monitoring) do
      build_health_status(:ok, nil, 0)
    else
      build_health_status(:error, :table_missing, 1)
    end
  rescue
    e ->
      build_health_status(:error, {:exception, e}, 1)
  end

  defp check_component(:webhooks, _state) do
    dead_letters = WebhookDelivery.list_dead_letters()
    dead_count = length(dead_letters)

    status =
      cond do
        dead_count > 50 -> :error
        dead_count > 10 -> :degraded
        true -> :ok
      end

    error = if status != :ok, do: {:dead_letters, dead_count}, else: nil
    build_health_status(status, error, 0, %{dead_letter_count: dead_count})
  rescue
    _ ->
      build_health_status(:ok, nil, 0)
  end

  # ============================================================================
  # Private Functions - Status Calculation
  # ============================================================================

  defp calculate_overall_status(components) do
    error_count = Enum.count(components, fn {_, c} -> c.status == :error end)
    degraded_count = Enum.count(components, fn {_, c} -> c.status == :degraded end)

    critical = [:cache, :workers]
    critical_errors = Enum.count(critical, fn c -> components[c].status == :error end)

    cond do
      critical_errors > 0 -> :unhealthy
      error_count >= 3 -> :unhealthy
      error_count > 0 or degraded_count > 0 -> :degraded
      true -> :healthy
    end
  end

  # ============================================================================
  # Private Functions - Circuit Breaker
  # ============================================================================

  defp circuit_breaker_open?(state, component) do
    case Map.get(state.circuit_breakers, component) do
      nil -> false
      %{open_until: open_until} -> System.monotonic_time(:millisecond) < open_until
    end
  end

  defp component_available_internal?(state, component) do
    case Map.get(state.components, component) do
      nil -> false
      %{status: :ok} -> true
      %{status: :degraded} -> not circuit_breaker_open?(state, component)
      _ -> false
    end
  end

  defp get_failures(state, component) do
    case Map.get(state.components, component) do
      nil -> 0
      %{consecutive_failures: failures} -> failures
    end
  end

  defp record_component_failure(state, component, error) do
    components =
      Map.update(
        state.components,
        component,
        %{status: :error, error: error, consecutive_failures: 1},
        fn current ->
          %{
            current
            | status: :error,
              error: error,
              consecutive_failures: current.consecutive_failures + 1,
              last_check: now()
          }
        end
      )

    circuit_breakers =
      if get_failures(%{components: components}, component) >= @recovery_threshold do
        Map.put(state.circuit_breakers, component, %{
          open_until: System.monotonic_time(:millisecond) + @circuit_breaker_cooldown_ms,
          reason: error
        })
      else
        state.circuit_breakers
      end

    %{state | components: components, circuit_breakers: circuit_breakers}
  end

  defp record_component_success(state, component) do
    components =
      Map.update(
        state.components,
        component,
        %{status: :ok, error: nil, consecutive_failures: 0},
        fn current ->
          %{
            current
            | status: :ok,
              error: nil,
              consecutive_failures: 0,
              last_check: now()
          }
        end
      )

    circuit_breakers = Map.delete(state.circuit_breakers, component)

    %{state | components: components, circuit_breakers: circuit_breakers}
  end

  # ============================================================================
  # Private Functions - Recovery
  # ============================================================================

  defp maybe_trigger_recovery(components, previous_actions) do
    recovery_actions =
      if Map.get(components, :cache, %{status: :ok}).status == :error do
        Logger.warning("Attempting cache recovery")
        Cache.ensure_table(:cer_monitoring)

        [
          %{component: :cache, action: :recreate_table, timestamp: now()}
          | []
        ]
      else
        []
      end

    Enum.take(recovery_actions ++ previous_actions, 10)
  end

  # ============================================================================
  # Private Functions - Reporting
  # ============================================================================

  defp build_health_report(state) do
    uptime = System.monotonic_time(:second) - state.started_at

    %{
      status: state.overall_status,
      components: state.components,
      last_check: state.last_check,
      uptime_seconds: uptime,
      recovery_actions: state.recovery_actions,
      circuit_breakers: Map.keys(state.circuit_breakers)
    }
  end

  defp emit_health_telemetry(status, components) do
    healthy_count = Enum.count(components, fn {_, c} -> c.status == :ok end)
    total_count = map_size(components)

    :telemetry.execute(
      [:prismatic_cer, :monitoring, :health],
      %{healthy_components: healthy_count, total_components: total_count},
      %{status: status}
    )
  end
end
