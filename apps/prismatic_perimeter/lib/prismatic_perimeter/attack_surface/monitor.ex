defmodule PrismaticPerimeter.AttackSurface.Monitor do
  @moduledoc """
  Continuous Attack Surface Monitoring Service.

  Provides real-time discovery and change detection for external attack surfaces.
  Integrates with `prismatic_osint_network` for perimeter mapping and
  `prismatic_osint_sources` for comprehensive intelligence gathering.

  ## Features

  - **Continuous Discovery**: Scheduled discovery of domains, IPs, certificates
  - **Change Detection**: Alerts when attack surface changes
  - **Asset Inventory**: Unified view of all discovered assets
  - **Risk Prioritization**: Prioritizes findings by risk level
  - **Multi-tenant Support**: Isolated monitoring per tenant

  ## State Machine

  ```
  :idle -> :discovering -> :analyzing -> :monitoring
                                              |
                                              v
                                    [scheduled check] -> :discovering
  ```

  ## Example

      # Start monitoring
      {:ok, pid} = Monitor.start_link(domain: "example.com", tenant_id: "tenant-123")

      # Trigger discovery
      {:ok, surface} = Monitor.discover("example.com")

      # Get current surface
      {:ok, surface} = Monitor.get_current("example.com")

      # Stop monitoring
      :ok = Monitor.stop("monitor-123")
  """

  use GenServer
  require Logger

  alias PrismaticPerimeter.AttackSurface.ChangeDetector
  alias PrismaticPerimeter.AttackSurface.RealScanner
  # alias PrismaticPerimeter.AttackSurface.AssetInventory  # Future integration
  alias PrismaticPerimeter.Telemetry

  @type t :: %__MODULE__{
          id: String.t(),
          domain: String.t(),
          tenant_id: String.t() | nil,
          state: :idle | :discovering | :analyzing | :monitoring,
          surface: map(),
          previous_surface: map() | nil,
          check_interval: non_neg_integer(),
          alert_threshold: atom(),
          webhook_url: String.t() | nil,
          last_check: DateTime.t() | nil,
          next_check: DateTime.t() | nil,
          stats: map()
        }

  defstruct [
    :id,
    :domain,
    :tenant_id,
    :webhook_url,
    :last_check,
    :next_check,
    state: :idle,
    surface: %{},
    previous_surface: nil,
    check_interval: 60,
    alert_threshold: :medium,
    stats: %{
      discoveries: 0,
      changes_detected: 0,
      alerts_sent: 0
    }
  ]

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts a new monitor for a domain.
  """
  @spec start(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def start(domain, opts \\ []) do
    id = generate_monitor_id(domain)

    child_spec = %{
      id: id,
      start: {__MODULE__, :start_link, [[domain: domain, id: id] ++ opts]},
      restart: :transient
    }

    case DynamicSupervisor.start_child(
           PrismaticPerimeter.AttackSurface.MonitorSupervisor,
           child_spec
         ) do
      {:ok, _pid} -> {:ok, id}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Starts monitoring for a domain (public API).
  """
  @spec start_monitoring(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def start_monitoring(domain, opts \\ []) do
    start(domain, opts)
  end

  @doc """
  Starts the monitor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) when is_list(opts) do
    domain = Keyword.fetch!(opts, :domain)
    name = via_tuple(domain)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec start_link(map()) :: GenServer.on_start()
  def start_link(%{domain: _} = opts) do
    start_link(Map.to_list(opts))
  end

  @doc """
  Stops monitoring for a domain.
  """
  @spec stop(String.t()) :: :ok | {:error, term()}
  def stop(monitor_id) do
    case find_monitor(monitor_id) do
      {:ok, pid} -> GenServer.stop(pid, :normal)
      error -> error
    end
  end

  @doc """
  Gets monitoring status.
  """
  @spec status(String.t()) :: {:ok, map()} | {:error, term()}
  def status(monitor_id) do
    case find_monitor(monitor_id) do
      {:ok, pid} -> GenServer.call(pid, :status)
      error -> error
    end
  end

  @doc """
  Discovers attack surface for a domain (one-time discovery).
  """
  @spec discover(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def discover(domain, opts \\ []) do
    case Registry.lookup(PrismaticPerimeter.TenantRegistry, {:monitor, domain}) do
      [] ->
        # No active monitor, do standalone discovery
        do_discovery(domain, opts)

      [{pid, _}] ->
        GenServer.call(pid, {:discover, opts}, discovery_timeout(opts))
    end
  end

  @doc """
  Gets current attack surface for a monitored domain.
  """
  @spec get_current(String.t()) :: {:ok, map()} | {:error, term()}
  def get_current(domain) do
    case Registry.lookup(PrismaticPerimeter.TenantRegistry, {:monitor, domain}) do
      [] -> {:error, :not_monitored}
      [{pid, _}] -> GenServer.call(pid, :get_surface)
    end
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(opts) do
    domain = Keyword.fetch!(opts, :domain)
    id = Keyword.get(opts, :id, generate_monitor_id(domain))
    tenant_id = Keyword.get(opts, :tenant_id)
    check_interval = Keyword.get(opts, :check_interval, 60)
    alert_threshold = Keyword.get(opts, :alert_threshold, :medium)
    webhook_url = Keyword.get(opts, :webhook_url)

    state = %__MODULE__{
      id: id,
      domain: domain,
      tenant_id: tenant_id,
      check_interval: check_interval,
      alert_threshold: alert_threshold,
      webhook_url: webhook_url
    }

    Logger.info("[Monitor] Starting for #{domain} with interval #{check_interval}m")

    # Trigger initial discovery
    send(self(), :initial_discovery)

    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  def handle_call(:status, _from, state) do
    status = %{
      id: state.id,
      domain: state.domain,
      tenant_id: state.tenant_id,
      state: state.state,
      last_check: state.last_check,
      next_check: state.next_check,
      asset_count: count_assets(state.surface),
      stats: state.stats
    }

    {:reply, {:ok, status}, state}
  end

  def handle_call(:get_surface, _from, state) do
    {:reply, {:ok, state.surface}, state}
  end

  def handle_call({:discover, opts}, _from, state) do
    state = %{state | state: :discovering}
    Telemetry.emit_discovery_start(state.domain, opts)

    start_time = System.monotonic_time(:millisecond)

    case do_discovery(state.domain, opts) do
      {:ok, surface} ->
        duration = System.monotonic_time(:millisecond) - start_time
        Telemetry.emit_discovery_stop(state.domain, duration, surface)

        # Check for changes
        changes = detect_changes(state.previous_surface, surface)
        process_changes(state, changes)

        new_state = %{
          state
          | state: :monitoring,
            surface: surface,
            previous_surface: state.surface,
            last_check: DateTime.utc_now(),
            stats: update_stats(state.stats, :discoveries)
        }

        {:reply, {:ok, surface}, schedule_next_check(new_state)}

      {:error, _reason} = error ->
        {:reply, error, %{state | state: :idle}}
    end
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  def handle_info(:initial_discovery, state) do
    handle_info(:scheduled_check, state)
  end

  def handle_info(:scheduled_check, state) do
    state = %{state | state: :discovering}
    Logger.debug("[Monitor] Running scheduled check for #{state.domain}")

    case do_discovery(state.domain, []) do
      {:ok, surface} ->
        changes = detect_changes(state.previous_surface, surface)
        process_changes(state, changes)

        new_state = %{
          state
          | state: :monitoring,
            surface: surface,
            previous_surface: state.surface,
            last_check: DateTime.utc_now(),
            stats: update_stats(state.stats, :discoveries)
        }

        {:noreply, schedule_next_check(new_state)}

      {:error, reason} ->
        Logger.warning("[Monitor] Discovery failed for #{state.domain}: #{inspect(reason)}")
        {:noreply, schedule_next_check(%{state | state: :monitoring})}
    end
  end

  @impl true
  @spec terminate(atom() | term(), map() | term()) :: :ok
  def terminate(reason, state) do
    Logger.info("[Monitor] Stopping for #{state.domain}: #{inspect(reason)}")
    :ok
  end

  # ============================================================================
  # Discovery Logic
  # ============================================================================

  defp do_discovery(domain, opts) do
    # Use RealScanner for production OSINT integration
    # Connects to prismatic_osint_sources and real DNS intelligence
    case RealScanner.scan_domain(domain, opts) do
      {:ok, surface} ->
        # Add hygiene validation with real DNS data
        enriched_surface = Map.put(surface, :hygiene, RealScanner.validate_hygiene(surface))

        # Emit telemetry (duration will be calculated by caller)
        # Note: Using emit_discovery_stop pattern for consistency

        {:ok, enriched_surface}

      {:error, _reason} = error ->
        error
    end
  end


  # ============================================================================
  # Change Detection
  # ============================================================================

  defp detect_changes(nil, _new_surface), do: []

  defp detect_changes(old_surface, new_surface) do
    ChangeDetector.detect(old_surface, new_surface)
  end

  defp process_changes(_state, []), do: :ok

  defp process_changes(state, changes) do
    significant_changes =
      Enum.filter(changes, &change_meets_threshold?(&1, state.alert_threshold))

    case significant_changes do
      [_ | _] ->
        count = length(significant_changes)

        Logger.info(
          "[Monitor] #{count} significant changes detected for #{state.domain}"
        )

        Enum.each(significant_changes, fn change ->
          Telemetry.emit_monitor_alert(state.domain, change.severity, change)
          send_webhook_alert(state, change)
        end)

      [] ->
        :ok
    end

    :ok
  end

  defp change_meets_threshold?(change, threshold) do
    severity_order = [:minimal, :low, :medium, :high, :critical]
    change_idx = Enum.find_index(severity_order, &(&1 == change.severity))
    threshold_idx = Enum.find_index(severity_order, &(&1 == threshold))
    change_idx >= threshold_idx
  end

  defp send_webhook_alert(%{webhook_url: nil}, _change), do: :ok

  defp send_webhook_alert(%{webhook_url: url} = state, change) do
    payload = %{
      domain: state.domain,
      tenant_id: state.tenant_id,
      change: change,
      timestamp: DateTime.utc_now()
    }

    # Async webhook delivery
    Task.start(fn ->
      case Req.post(url, json: payload) do
        {:ok, %{status: status}} when status in 200..299 ->
          Logger.debug("[Monitor] Webhook delivered to #{url}")

        {:ok, %{status: status}} ->
          Logger.warning("[Monitor] Webhook failed with status #{status}")

        {:error, reason} ->
          Logger.warning("[Monitor] Webhook error: #{inspect(reason)}")
      end
    end)

    :ok
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp schedule_next_check(state) do
    next_check_ms = state.check_interval * 60 * 1000
    Process.send_after(self(), :scheduled_check, next_check_ms)

    next_check = DateTime.add(DateTime.utc_now(), state.check_interval * 60, :second)
    %{state | next_check: next_check}
  end

  defp generate_monitor_id(domain) do
    hash = :crypto.hash(:sha256, domain) |> Base.encode16(case: :lower) |> String.slice(0, 8)
    "monitor-#{hash}"
  end

  defp via_tuple(domain) do
    {:via, Registry, {PrismaticPerimeter.TenantRegistry, {:monitor, domain}}}
  end

  defp find_monitor(monitor_id) do
    case Registry.lookup(PrismaticPerimeter.TenantRegistry, {:monitor_id, monitor_id}) do
      [{pid, _}] -> {:ok, pid}
      [] -> {:error, :not_found}
    end
  end

  defp count_assets(%{assets: assets}) do
    Enum.reduce(assets, 0, fn {_type, list}, acc ->
      acc + length(list)
    end)
  end

  defp count_assets(_), do: 0

  defp update_stats(stats, key) do
    Map.update(stats, key, 1, &(&1 + 1))
  end

  defp discovery_timeout(opts) do
    Keyword.get(opts, :timeout, 60_000)
  end
end
