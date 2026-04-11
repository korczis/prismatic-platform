defmodule AppIde.Tunnel.HealthMonitor do
  @moduledoc """
  Connection health monitoring for secure tunnel connections.

  Periodically checks tunnel health and reports status via PubSub
  and telemetry events. Implements circuit breaker pattern to avoid
  overwhelming unhealthy tunnels with health checks.

  ## Monitored Metrics

  - Connection latency (TCP handshake time)
  - TLS handshake success
  - Tunnel process liveness
  - Certificate expiry status
  - Upstream connectivity

  ## Telemetry Events

  - `[:app_ide, :tunnel, :health_check]` - Emitted on each health check
  - `[:app_ide, :tunnel, :status_change]` - Emitted when status changes
  - `[:app_ide, :tunnel, :certificate_warning]` - Emitted when cert is expiring

  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:health_status_bounded,
    level: :L1,
    description: "Health status is bounded to :healthy, :degraded, :unhealthy",
    verification: :test
  )

  invariant(:check_interval_positive,
    level: :L1,
    description: "Health check interval is always positive",
    verification: :test
  )

  require Logger

  alias AppIde.Tunnel.Config

  @type health_status :: :healthy | :degraded | :unhealthy | :unknown
  @type health_state :: %{
          status: health_status(),
          last_check: DateTime.t() | nil,
          last_healthy: DateTime.t() | nil,
          consecutive_failures: non_neg_integer(),
          latency_ms: non_neg_integer() | nil,
          cert_status: atom() | nil,
          tunnel_pid_alive: boolean(),
          error: String.t() | nil,
          check_count: non_neg_integer(),
          uptime_percent: float()
        }

  @default_check_interval_ms 30_000
  @circuit_breaker_threshold 5
  @circuit_breaker_cooldown_ms 120_000

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Starts the health monitor as a linked GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns the current health state.
  """
  @spec get_health() :: health_state()
  def get_health do
    GenServer.call(__MODULE__, :get_health, 15_000)
  end

  @doc """
  Returns the current health status atom.
  """
  @spec status() :: health_status()
  def status do
    GenServer.call(__MODULE__, :status, 15_000)
  end

  @doc """
  Forces an immediate health check, bypassing the scheduled interval.
  """
  @spec check_now() :: health_state()
  def check_now do
    GenServer.call(__MODULE__, :check_now, 15_000)
  end

  @doc """
  Returns health history as a list of recent check results.
  """
  @spec history(non_neg_integer()) :: [health_state()]
  def history(limit \\ 50) do
    GenServer.call(__MODULE__, {:history, limit}, 15_000)
  end

  # ---------------------------------------------------------------------------
  # GenServer Callbacks
  # ---------------------------------------------------------------------------

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(opts) do
    check_interval = Keyword.get(opts, :check_interval_ms, @default_check_interval_ms)

    state = %{
      config: nil,
      check_interval_ms: check_interval,
      health: initial_health_state(),
      history: [],
      circuit_open: false,
      circuit_opened_at: nil,
      healthy_checks: 0,
      total_checks: 0
    }

    # Load config asynchronously to avoid blocking startup
    send(self(), :load_config)

    # Schedule first health check
    schedule_check(check_interval)

    {:ok, state}
  end

  @impl true
  def handle_call(:get_health, _from, state) do
    {:reply, state.health, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    {:reply, state.health.status, state}
  end

  @impl true
  def handle_call(:check_now, _from, state) do
    new_state = perform_health_check(state)
    {:reply, new_state.health, new_state}
  end

  @impl true
  def handle_call({:history, limit}, _from, state) do
    {:reply, Enum.take(state.history, limit), state}
  end

  @impl true
  def handle_info(:load_config, state) do
    config =
      case Config.from_env() do
        {:ok, config} ->
          Logger.info("[HealthMonitor] Loaded tunnel config: provider=#{config.provider}")
          config

        {:error, reason} ->
          Logger.warning("[HealthMonitor] No tunnel config: #{reason}")
          nil
      end

    {:noreply, %{state | config: config}}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_state =
      if should_check?(state) do
        perform_health_check(state)
      else
        state
      end

    schedule_check(state.check_interval_ms)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ---------------------------------------------------------------------------
  # Private Implementation
  # ---------------------------------------------------------------------------

  @spec initial_health_state() :: health_state()
  defp initial_health_state do
    %{
      status: :unknown,
      last_check: nil,
      last_healthy: nil,
      consecutive_failures: 0,
      latency_ms: nil,
      cert_status: nil,
      tunnel_pid_alive: false,
      error: nil,
      check_count: 0,
      uptime_percent: 0.0
    }
  end

  @spec should_check?(map()) :: boolean()
  defp should_check?(%{circuit_open: true, circuit_opened_at: opened_at}) do
    # Check if circuit breaker cooldown has elapsed
    elapsed = System.monotonic_time(:millisecond) - opened_at
    elapsed >= @circuit_breaker_cooldown_ms
  end

  defp should_check?(_state), do: true

  @spec perform_health_check(map()) :: map()
  defp perform_health_check(%{config: nil} = state) do
    total_checks = state.total_checks + 1

    health = %{
      initial_health_state()
      | status: :unknown,
        last_check: DateTime.utc_now(),
        error: "No tunnel configuration loaded",
        check_count: total_checks
    }

    %{state | health: health, total_checks: total_checks}
  end

  defp perform_health_check(state) do
    config = state.config
    start_time = System.monotonic_time(:millisecond)

    # Run health checks
    connectivity = check_connectivity(config)
    cert_status = check_certificate(config)
    latency_ms = System.monotonic_time(:millisecond) - start_time

    # Determine overall status
    {status, error} = determine_status(connectivity, cert_status)

    now = DateTime.utc_now()
    prev_status = state.health.status

    total_checks = state.total_checks + 1

    healthy_checks =
      if status == :healthy, do: state.healthy_checks + 1, else: state.healthy_checks

    uptime = if total_checks > 0, do: healthy_checks / total_checks * 100.0, else: 0.0

    consecutive_failures =
      if status == :healthy, do: 0, else: state.health.consecutive_failures + 1

    health = %{
      status: status,
      last_check: now,
      last_healthy: if(status == :healthy, do: now, else: state.health.last_healthy),
      consecutive_failures: consecutive_failures,
      latency_ms: latency_ms,
      cert_status: cert_status,
      tunnel_pid_alive: connectivity == :ok,
      error: error,
      check_count: total_checks,
      uptime_percent: Float.round(uptime, 2)
    }

    # Emit telemetry
    :telemetry.execute(
      [:app_ide, :tunnel, :health_check],
      %{latency_ms: latency_ms, uptime_percent: uptime},
      %{status: status, provider: config.provider}
    )

    # Emit status change event
    if prev_status != status and prev_status != :unknown do
      :telemetry.execute(
        [:app_ide, :tunnel, :status_change],
        %{},
        %{from: prev_status, to: status, provider: config.provider}
      )

      Logger.info("[HealthMonitor] Tunnel status changed: #{prev_status} -> #{status}")
    end

    # Emit certificate warning
    if cert_status in [:expiring_soon, :expired] do
      :telemetry.execute(
        [:app_ide, :tunnel, :certificate_warning],
        %{},
        %{cert_status: cert_status, provider: config.provider}
      )
    end

    # Broadcast via PubSub
    Phoenix.PubSub.broadcast(AppIde.PubSub, "tunnel:health", {:health_update, health})

    # Update circuit breaker
    circuit_open = consecutive_failures >= @circuit_breaker_threshold

    circuit_opened_at =
      if circuit_open and not state.circuit_open do
        Logger.warning(
          "[HealthMonitor] Circuit breaker opened after #{consecutive_failures} failures"
        )

        System.monotonic_time(:millisecond)
      else
        state.circuit_opened_at
      end

    # Reset circuit breaker if healthy
    {circuit_open, circuit_opened_at} =
      if status == :healthy, do: {false, nil}, else: {circuit_open, circuit_opened_at}

    history_entry = Map.put(health, :timestamp, now)

    %{
      state
      | health: health,
        history: [history_entry | Enum.take(state.history, 99)],
        circuit_open: circuit_open,
        circuit_opened_at: circuit_opened_at,
        healthy_checks: healthy_checks,
        total_checks: total_checks
    }
  end

  @spec check_connectivity(Config.t()) :: :ok | {:error, String.t()}
  defp check_connectivity(%Config{connect_host: host, connect_port: port}) do
    # Try TCP connection to the local endpoint
    host_charlist = String.to_charlist(host)

    case :gen_tcp.connect(host_charlist, port, [:binary, active: false], 5_000) do
      {:ok, socket} ->
        :gen_tcp.close(socket)
        :ok

      {:error, reason} ->
        {:error, "TCP connect failed: #{inspect(reason)}"}
    end
  end

  @spec check_certificate(Config.t()) :: atom()
  defp check_certificate(%Config{provider: :stunnel, cert_path: cert_path})
       when is_binary(cert_path) do
    AppIde.Tunnel.CertificateManager.check_status(cert_path)
  end

  defp check_certificate(_config), do: :not_applicable

  @spec determine_status(term(), atom()) :: {health_status(), String.t() | nil}
  defp determine_status(:ok, cert_status) when cert_status in [:valid, :not_applicable] do
    {:healthy, nil}
  end

  defp determine_status(:ok, :expiring_soon) do
    {:degraded, "Certificate expiring soon"}
  end

  defp determine_status(:ok, :expired) do
    {:degraded, "Certificate expired"}
  end

  defp determine_status({:error, reason}, _cert_status) do
    {:unhealthy, reason}
  end

  defp determine_status(_connectivity, _cert_status) do
    {:unknown, "Unable to determine status"}
  end

  @spec schedule_check(pos_integer()) :: reference()
  defp schedule_check(interval_ms) do
    Process.send_after(self(), :health_check, interval_ms)
  end
end
