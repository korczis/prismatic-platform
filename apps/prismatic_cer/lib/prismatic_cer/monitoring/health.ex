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
  @health_check_interval_ms 30_000  # 30 seconds
  @recovery_threshold 3  # Consecutive failures before recovery
  @circuit_breaker_cooldown_ms 60_000  # 1 minute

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
    # Schedule first health check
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
    available = is_component_available?(state, component)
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
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Check each component
    components =
      state.components
      |> Map.keys()
      |> Enum.map(fn component ->
        {component, check_component(component, state)}
      end)
      |> Map.new()

    # Determine overall status
    overall_status = calculate_overall_status(components)

    # Trigger recovery if needed
    recovery_actions = maybe_trigger_recovery(components, state.recovery_actions)

    # Emit telemetry
    emit_health_telemetry(overall_status, components)

    new_state = %{
      state
      | components: components,
        overall_status: overall_status,
        last_check: now,
        recovery_actions: recovery_actions
    }

    # Log status changes
    if state.overall_status != overall_status do
      Logger.warning("Monitoring health status changed: #{state.overall_status} -> #{overall_status}")
    end

    new_state
  end

  defp check_component(:ares, state) do
    if is_circuit_breaker_open?(state, :ares) do
      %{status: :degraded, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: :circuit_breaker_open, consecutive_failures: get_failures(state, :ares)}
    else
      case Ares.health_check() do
        :ok ->
          %{status: :ok, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: nil, consecutive_failures: 0}

        {:error, reason} ->
          %{status: :error, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: reason, consecutive_failures: get_failures(state, :ares) + 1}
      end
    end
  rescue
    e ->
      %{status: :error, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: {:exception, e}, consecutive_failures: get_failures(state, :ares) + 1}
  end

  defp check_component(:isir, state) do
    if is_circuit_breaker_open?(state, :isir) do
      %{status: :degraded, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: :circuit_breaker_open, consecutive_failures: get_failures(state, :isir)}
    else
      case ISIR.health_check() do
        :ok ->
          %{status: :ok, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: nil, consecutive_failures: 0}

        {:error, reason} ->
          %{status: :error, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: reason, consecutive_failures: get_failures(state, :isir) + 1}
      end
    end
  rescue
    e ->
      %{status: :error, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: {:exception, e}, consecutive_failures: get_failures(state, :isir) + 1}
  end

  defp check_component(:commercial_register, state) do
    if is_circuit_breaker_open?(state, :commercial_register) do
      %{status: :degraded, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: :circuit_breaker_open, consecutive_failures: get_failures(state, :commercial_register)}
    else
      case CommercialRegister.health_check() do
        :ok ->
          %{status: :ok, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: nil, consecutive_failures: 0}

        {:error, reason} ->
          %{status: :error, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: reason, consecutive_failures: get_failures(state, :commercial_register) + 1}
      end
    end
  rescue
    e ->
      %{status: :error, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: {:exception, e}, consecutive_failures: get_failures(state, :commercial_register) + 1}
  end

  defp check_component(:workers, _state) do
    try do
      count = MonitoringSupervisor.count_monitors()

      %{
        status: :ok,
        last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        error: nil,
        consecutive_failures: 0,
        active_workers: count
      }
    rescue
      e ->
        %{status: :error, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: {:exception, e}, consecutive_failures: 1}
    end
  end

  defp check_component(:oban, _state) do
    try do
      # Check if Oban is running by checking the registry
      case Process.whereis(Oban) do
        nil ->
          %{status: :degraded, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: :oban_not_running, consecutive_failures: 1}

        _pid ->
          %{status: :ok, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: nil, consecutive_failures: 0}
      end
    rescue
      _ ->
        %{status: :ok, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: nil, consecutive_failures: 0}
    end
  end

  defp check_component(:cache, _state) do
    try do
      if Cache.table_exists?(:cer_monitoring) do
        %{status: :ok, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: nil, consecutive_failures: 0}
      else
        %{status: :error, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: :table_missing, consecutive_failures: 1}
      end
    rescue
      e ->
        %{status: :error, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: {:exception, e}, consecutive_failures: 1}
    end
  end

  defp check_component(:webhooks, _state) do
    # Check webhook delivery health by looking at dead letter queue size
    try do
      dead_letters = PrismaticCer.Monitoring.WebhookDelivery.list_dead_letters()

      status =
        cond do
          length(dead_letters) > 50 -> :error
          length(dead_letters) > 10 -> :degraded
          true -> :ok
        end

      %{
        status: status,
        last_check: DateTime.utc_now() |> DateTime.truncate(:second),
        error: if(status != :ok, do: {:dead_letters, length(dead_letters)}, else: nil),
        consecutive_failures: 0,
        dead_letter_count: length(dead_letters)
      }
    rescue
      _ ->
        %{status: :ok, last_check: DateTime.utc_now() |> DateTime.truncate(:second), error: nil, consecutive_failures: 0}
    end
  end

  # ============================================================================
  # Private Functions - Status Calculation
  # ============================================================================

  defp calculate_overall_status(components) do
    error_count = Enum.count(components, fn {_, c} -> c.status == :error end)
    degraded_count = Enum.count(components, fn {_, c} -> c.status == :degraded end)

    # Critical components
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

  defp is_circuit_breaker_open?(state, component) do
    case Map.get(state.circuit_breakers, component) do
      nil -> false
      %{open_until: open_until} -> System.monotonic_time(:millisecond) < open_until
    end
  end

  defp is_component_available?(state, component) do
    case Map.get(state.components, component) do
      nil -> false
      %{status: :ok} -> true
      %{status: :degraded} -> not is_circuit_breaker_open?(state, component)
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
      Map.update(state.components, component, %{status: :error, error: error, consecutive_failures: 1}, fn current ->
        %{current | status: :error, error: error, consecutive_failures: current.consecutive_failures + 1, last_check: DateTime.utc_now() |> DateTime.truncate(:second)}
      end)

    # Open circuit breaker if threshold exceeded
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
      Map.update(state.components, component, %{status: :ok, error: nil, consecutive_failures: 0}, fn current ->
        %{current | status: :ok, error: nil, consecutive_failures: 0, last_check: DateTime.utc_now() |> DateTime.truncate(:second)}
      end)

    # Close circuit breaker
    circuit_breakers = Map.delete(state.circuit_breakers, component)

    %{state | components: components, circuit_breakers: circuit_breakers}
  end

  # ============================================================================
  # Private Functions - Recovery
  # ============================================================================

  defp maybe_trigger_recovery(components, previous_actions) do
    recovery_actions = []

    # Check for cache issues - try to recreate tables
    recovery_actions =
      if Map.get(components, :cache, %{status: :ok}).status == :error do
        Logger.warning("Attempting cache recovery")
        Cache.ensure_table(:cer_monitoring)
        [%{component: :cache, action: :recreate_table, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)} | recovery_actions]
      else
        recovery_actions
      end

    # Keep last 10 recovery actions
    Enum.take(recovery_actions ++ previous_actions, 10)
  end

  # ============================================================================
  # Private Functions - Helpers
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
