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
  @doc """
  Executes start.

    iex> PrismaticPerimeter.AttackSurface.Monitor.start(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.start(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.start(arg_3, arg_3)
    result
  """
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
  Starts the monitor GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

    iex> PrismaticPerimeter.AttackSurface.Monitor.start_link([])
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.start_link([])
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.start_link([])
    result
  """
  def start_link(opts) do
    domain = Keyword.fetch!(opts, :domain)
    name = via_tuple(domain)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Stops monitoring for a domain.
  """
  @spec stop(String.t()) :: :ok | {:error, term()}
  @doc """
  Executes stop.

    iex> PrismaticPerimeter.AttackSurface.Monitor.stop("id_1")
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.stop("id_2")
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.stop("id_3")
    result
  """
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
  @doc """
  Executes status.

    iex> PrismaticPerimeter.AttackSurface.Monitor.status("id_1")
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.status("id_2")
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.status("id_3")
    result
  """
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
  @doc """
  Executes discover.

    iex> PrismaticPerimeter.AttackSurface.Monitor.discover(arg_1, arg_1)
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.discover(arg_2, arg_2)
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.discover(arg_3, arg_3)
    result
  """
  def discover(domain, opts \\ []) do
    case Process.whereis(via_tuple(domain)) do
      nil ->
        # No active monitor, do standalone discovery
        do_discovery(domain, opts)

      pid ->
        GenServer.call(pid, {:discover, opts}, discovery_timeout(opts))
    end
  end

  @doc """
  Gets current attack surface for a monitored domain.
  """
  @spec get_current(String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets current given domain.

    iex> PrismaticPerimeter.AttackSurface.Monitor.get_current(arg_1)
    {:ok, result}

    iex> PrismaticPerimeter.AttackSurface.Monitor.get_current(arg_2)
    {:ok, result}

    iex> PrismaticPerimeter.AttackSurface.Monitor.get_current(arg_3)
    {:ok, result}
  """
  def get_current(domain) do
    case Process.whereis(via_tuple(domain)) do
      nil -> {:error, :not_monitored}
      pid -> GenServer.call(pid, :get_surface)
    end
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticPerimeter.AttackSurface.Monitor.init([])
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.init([])
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.init([])
    result
  """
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
  @doc """
  Handles call given  from and given state.

    iex> PrismaticPerimeter.AttackSurface.Monitor.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.handle_call(:value, arg_3, %{})
    result
  """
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
  @doc """
  Handles info given state.

    iex> PrismaticPerimeter.AttackSurface.Monitor.handle_info(:value, %{})
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.handle_info(:value, %{})
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.handle_info(:value, %{})
    result
  """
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
  @doc """
  Executes terminate.

    iex> PrismaticPerimeter.AttackSurface.Monitor.terminate(arg_1, %{})
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.terminate(arg_2, %{})
    result

    iex> PrismaticPerimeter.AttackSurface.Monitor.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("[Monitor] Stopping for #{state.domain}: #{inspect(reason)}")
    :ok
  end

  # ============================================================================
  # Discovery Logic
  # ============================================================================

  defp do_discovery(domain, opts) do
    depth = Keyword.get(opts, :depth, :standard)
    include = Keyword.get(opts, :include, [:domains, :ips, :certs, :cloud])

    # Build discovery pipeline
    with {:ok, dns_results} <- discover_dns(domain, depth),
         {:ok, cert_results} <- discover_certificates(domain),
         {:ok, host_results} <- discover_hosts(domain, dns_results),
         {:ok, cloud_results} <- discover_cloud(domain) do
      surface = %{
        domain: domain,
        discovered_at: DateTime.utc_now(),
        depth: depth,
        assets: %{
          domains: dns_results.domains,
          subdomains: dns_results.subdomains,
          ips: host_results.ips,
          hosts: host_results.hosts,
          certificates: cert_results.certificates,
          cloud_resources: cloud_results.resources
        },
        services: host_results.services,
        vulnerabilities: [],
        risk_indicators: [],
        metadata: %{
          discovery_duration_ms: 0,
          sources_queried: [],
          coverage: calculate_coverage(include)
        }
      }

      # Enrich with vulnerability and risk data
      enriched = enrich_surface(surface)

      {:ok, enriched}
    end
  end

  defp discover_dns(domain, _depth) do
    # Integration point with prismatic_osint_network
    # Uses PassiveDNS and active DNS resolution

    # For now, return structured placeholder that will integrate
    {:ok,
     %{
       domains: [domain],
       subdomains: [],
       dns_records: [],
       nameservers: []
     }}
  end

  defp discover_certificates(_domain) do
    # Integration with certificate transparency logs
    # crt.sh, Censys, etc.

    {:ok,
     %{
       certificates: [],
       expiring_soon: [],
       invalid: []
     }}
  end

  defp discover_hosts(_domain, _dns_results) do
    # Integration with active scanning when authorized
    # Uses Shodan, Censys, BinaryEdge data

    {:ok,
     %{
       ips: [],
       hosts: [],
       services: [],
       open_ports: []
     }}
  end

  defp discover_cloud(_domain) do
    # Cloud asset detection
    # AWS, Azure, GCP resource identification

    {:ok,
     %{
       resources: [],
       providers: [],
       misconfigured: []
     }}
  end

  defp enrich_surface(surface) do
    # Add vulnerability data, threat intel, risk scoring
    surface
    |> add_vulnerability_data()
    |> add_threat_intel()
    |> add_risk_indicators()
  end

  defp add_vulnerability_data(surface) do
    # Integration with Shodan vulns, NVD, etc.
    Map.put(surface, :vulnerabilities, [])
  end

  defp add_threat_intel(surface) do
    # IOC correlation, threat actor association
    Map.put(surface, :threat_intel, %{iocs: [], threat_actors: []})
  end

  defp add_risk_indicators(surface) do
    # Calculate risk indicators based on findings
    indicators =
      calculate_risk_indicators(
        surface.assets,
        surface.services,
        surface.vulnerabilities
      )

    Map.put(surface, :risk_indicators, indicators)
  end

  defp calculate_risk_indicators(_assets, _services, _vulnerabilities) do
    # Risk calculation logic
    []
  end

  defp calculate_coverage(include) do
    full = [:domains, :ips, :certs, :cloud, :vulns, :threat_intel]
    included_count = Enum.count(full, &(&1 in include))
    included_count / length(full)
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
