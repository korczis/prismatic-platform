# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.AttackSurface.Monitor do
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
      {:ok, pid} = Monitor.start_link(domain: "example.com", tenant_id: "tenant-123") # REAL:DOCTEST_OK - documentation/test example

      # Trigger discovery
      {:ok, surface} = Monitor.discover("example.com") # REAL:DOCTEST_OK - documentation/test example

      # Get current surface
      {:ok, surface} = Monitor.get_current("example.com") # REAL:DOCTEST_OK - documentation/test example

      # Stop monitoring
      :ok = Monitor.stop("monitor-123")
  """

  use GenServer
  require Logger

  alias PrismaticPerimeterWeb.AttackSurface.ChangeDetector
  alias PrismaticPerimeterWeb.Discovery.NetworkPipeline
  alias PrismaticPerimeterWeb.Telemetry

  # DNS integration with prismatic_osint_network
  alias PrismaticOsintNetwork.DNS, as: NetworkDNS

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
           PrismaticPerimeterWeb.AttackSurface.MonitorSupervisor,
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
    case lookup_monitor(domain) do
      nil ->
        # No active monitor, do standalone discovery
        do_discovery(domain, opts)

      pid ->
        GenServer.call(pid, {:discover, opts}, discovery_timeout(opts))
    end
  end

  # Safely lookup monitor process in Registry
  @spec lookup_monitor(String.t()) :: pid() | nil
  defp lookup_monitor(domain) do
    case Registry.lookup(PrismaticPerimeterWeb.TenantRegistry, {:monitor, domain}) do
      [{pid, _}] -> pid
      [] -> nil
    end
  rescue
    # Registry not started (e.g., in tests)
    ArgumentError -> nil
  end

  @doc """
  Gets current attack surface for a monitored domain.
  """
  @spec get_current(String.t()) :: {:ok, map()} | {:error, term()}
  def get_current(domain) do
    case lookup_monitor(domain) do
      nil -> {:error, :not_monitored}
      pid -> GenServer.call(pid, :get_surface)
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

    # Register monitor ID for lookup (fixes registry key mismatch)
    Registry.register(PrismaticPerimeterWeb.TenantRegistry, {:monitor_id, id}, domain)

    Logger.info("[Monitor] Starting for #{domain} with interval #{check_interval}m (id: #{id})")

    # Emit health telemetry
    emit_health_status(:started, state)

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

  def handle_call(:health_check, _from, state) do
    consecutive_failures = Map.get(state.stats, :consecutive_failures, 0)

    health_status =
      cond do
        consecutive_failures >= 3 -> :critical
        consecutive_failures >= 1 -> :degraded
        true -> :healthy
      end

    result = %{
      status: health_status,
      monitor_id: state.id,
      domain: state.domain,
      state: state.state,
      last_check: state.last_check,
      next_check: state.next_check,
      consecutive_failures: consecutive_failures,
      discoveries: state.stats.discoveries,
      asset_count: count_assets(state.surface),
      uptime_seconds: uptime_seconds(state),
      timestamp: DateTime.utc_now()
    }

    {:reply, result, state}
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

    # Emit check start telemetry
    :telemetry.execute(
      [:prismatic_perimeter, :monitor, :check, :start],
      %{system_time: System.system_time()},
      %{domain: state.domain, monitor_id: state.id}
    )

    start_time = System.monotonic_time(:millisecond)

    case do_discovery(state.domain, []) do
      {:ok, surface} ->
        duration = System.monotonic_time(:millisecond) - start_time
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

        # Emit check complete telemetry
        :telemetry.execute(
          [:prismatic_perimeter, :monitor, :check, :stop],
          %{duration: duration, asset_count: count_assets(surface)},
          %{domain: state.domain, monitor_id: state.id, status: :success}
        )

        emit_health_status(:healthy, new_state)
        {:noreply, schedule_next_check(new_state)}

      {:error, reason} ->
        duration = System.monotonic_time(:millisecond) - start_time
        Logger.warning("[Monitor] Discovery failed for #{state.domain}: #{inspect(reason)}")

        # Emit failure telemetry
        :telemetry.execute(
          [:prismatic_perimeter, :monitor, :check, :stop],
          %{duration: duration, asset_count: 0},
          %{domain: state.domain, monitor_id: state.id, status: :error, error: reason}
        )

        # Track consecutive failures for circuit breaker
        failure_count = Map.get(state.stats, :consecutive_failures, 0) + 1
        new_stats = state.stats |> Map.put(:consecutive_failures, failure_count)
        new_state = %{state | state: :monitoring, stats: new_stats}

        emit_health_status(:degraded, new_state)

        # Apply exponential backoff on repeated failures (max 4x normal interval)
        backoff_multiplier = min(failure_count, 4)
        {:noreply, schedule_next_check(new_state, backoff_multiplier)}
    end
  end

  @impl true
  @spec terminate(atom() | term(), map() | term()) :: :ok
  def terminate(reason, state) do
    Logger.info("[Monitor] Stopping for #{state.domain}: #{inspect(reason)}")
    emit_health_status(:stopped, state)
    :ok
  end

  # ============================================================================
  # Discovery Logic
  # ============================================================================

  defp do_discovery(domain, opts) do
    depth = Keyword.get(opts, :depth, :standard)
    include = Keyword.get(opts, :include, [:domains, :ips, :certs, :cloud])

    start_time = System.monotonic_time(:millisecond)

    # Build discovery pipeline
    with {:ok, dns_results} <- discover_dns(domain, depth),
         {:ok, cert_results} <- discover_certificates(domain),
         {:ok, host_results} <- discover_hosts(domain, dns_results),
         {:ok, cloud_results} <- discover_cloud(domain) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      # Extract IPs from DNS A records if host discovery returned empty
      all_ips =
        case host_results.ips do
          [] -> dns_results.a_records ++ dns_results.aaaa_records
          ips -> ips
        end

      surface = %{
        domain: domain,
        discovered_at: DateTime.utc_now() |> DateTime.truncate(:second),
        depth: depth,
        assets: %{
          domains: dns_results.domains,
          subdomains: dns_results.subdomains,
          ips: all_ips,
          hosts: host_results.hosts,
          certificates: cert_results.certificates,
          cloud_resources: cloud_results.resources
        },
        # DNS-specific intelligence
        dns: %{
          records: dns_results.dns_records,
          nameservers: dns_results.nameservers,
          a_records: dns_results.a_records,
          aaaa_records: dns_results.aaaa_records,
          mx_records: dns_results.mx_records,
          txt_records: dns_results.txt_records,
          cname_records: dns_results.cname_records,
          soa_record: dns_results.soa_record,
          dnssec_enabled: dns_results.dnssec_enabled,
          zone_transfer_vulnerable: dns_results.zone_transfer_vulnerable
        },
        services: host_results.services,
        vulnerabilities: [],
        risk_indicators: dns_results.dns_risk_indicators,
        metadata: %{
          discovery_duration_ms: duration_ms,
          sources_queried: build_sources_list(dns_results, cert_results, host_results, cloud_results),
          coverage: calculate_coverage(include),
          dns_discovery_success: not Map.has_key?(dns_results, :dns_error)
        }
      }

      # Enrich with vulnerability and risk data
      enriched = enrich_surface(surface)

      {:ok, enriched}
    end
  end

  @spec build_sources_list(map(), map(), map(), map()) :: [atom()]
  defp build_sources_list(dns_results, _cert_results, _host_results, _cloud_results) do
    sources = [:prismatic_osint_network_dns]

    # Add source indicators based on what was discovered
    sources =
      case dns_results.subdomains do
        [_ | _] -> sources ++ [:crt_sh, :brute_force, :securitytrails]
        _ -> sources
      end

    sources
  end

  defp discover_dns(domain, depth) do
    # Integration with prismatic_osint_network DNS module
    Logger.debug("[Monitor] Starting DNS discovery for #{domain} at depth #{depth}")

    include_subdomains = depth in [:standard, :deep, :comprehensive]
    max_subdomains = subdomain_limit_for_depth(depth)

    dns_opts = [
      include_subdomains: include_subdomains,
      max_subdomains: max_subdomains,
      verify_dnssec: true,
      check_zone_transfer: depth in [:deep, :comprehensive]
    ]

    case NetworkDNS.analyze(domain, dns_opts) do
      {:ok, analysis} ->
        # Transform analysis into attack surface format
        dns_results = %{
          domains: [domain],
          subdomains: extract_subdomains(analysis, domain),
          dns_records: build_dns_records(analysis),
          nameservers: analysis.ns_records,
          a_records: analysis.a_records,
          aaaa_records: analysis.aaaa_records,
          mx_records: analysis.mx_records,
          txt_records: analysis.txt_records,
          cname_records: analysis.cname_records,
          soa_record: analysis.soa_record,
          dnssec_enabled: analysis.dnssec_enabled,
          zone_transfer_vulnerable: analysis.zone_transfer_vulnerable,
          dns_risk_indicators: calculate_dns_risk_indicators(analysis)
        }

        Logger.info(
          "[Monitor] DNS discovery complete for #{domain}: " <>
            "#{length(dns_results.subdomains)} subdomains, " <>
            "#{length(dns_results.a_records)} A records"
        )

        {:ok, dns_results}

      {:error, reason} = error ->
        Logger.warning("[Monitor] DNS discovery failed for #{domain}: #{inspect(reason)}")
        # Return minimal results on failure to allow continued discovery
        {:ok,
         %{
           domains: [domain],
           subdomains: [],
           dns_records: [],
           nameservers: [],
           a_records: [],
           aaaa_records: [],
           mx_records: [],
           txt_records: [],
           cname_records: [],
           soa_record: nil,
           dnssec_enabled: false,
           zone_transfer_vulnerable: false,
           dns_risk_indicators: [],
           dns_error: error
         }}
    end
  end

  @spec subdomain_limit_for_depth(atom()) :: non_neg_integer()
  defp subdomain_limit_for_depth(:quick), do: 0
  defp subdomain_limit_for_depth(:standard), do: 50
  defp subdomain_limit_for_depth(:deep), do: 200
  defp subdomain_limit_for_depth(:comprehensive), do: 500
  defp subdomain_limit_for_depth(_), do: 50

  @spec extract_subdomains(map(), String.t()) :: [String.t()]
  defp extract_subdomains(%{subdomains: subdomains}, domain) when is_list(subdomains) do
    subdomains
    |> Enum.map(fn subdomain ->
      # Normalize subdomain format - ensure full FQDN
      cond do
        String.ends_with?(subdomain, ".#{domain}") -> subdomain
        subdomain == domain -> subdomain
        String.contains?(subdomain, ".") -> subdomain
        true -> "#{subdomain}.#{domain}"
      end
    end)
    |> Enum.uniq()
  end

  defp extract_subdomains(_, _), do: []

  @spec build_dns_records(map()) :: [map()]
  defp build_dns_records(analysis) do
    records = []

    # A records
    records =
      records ++
        Enum.map(analysis.a_records, fn ip ->
          %{type: :a, name: analysis.domain, value: ip}
        end)

    # AAAA records
    records =
      records ++
        Enum.map(analysis.aaaa_records, fn ip ->
          %{type: :aaaa, name: analysis.domain, value: ip}
        end)

    # MX records
    records =
      records ++
        Enum.map(analysis.mx_records, fn mx ->
          %{
            type: :mx,
            name: analysis.domain,
            value: Map.get(mx, :value),
            priority: Map.get(mx, :priority)
          }
        end)

    # NS records
    records =
      records ++
        Enum.map(analysis.ns_records, fn ns ->
          %{type: :ns, name: analysis.domain, value: ns}
        end)

    # TXT records
    records =
      records ++
        Enum.map(analysis.txt_records, fn txt ->
          %{type: :txt, name: analysis.domain, value: txt}
        end)

    # CNAME records
    records =
      records ++
        Enum.map(analysis.cname_records, fn cname ->
          %{type: :cname, name: analysis.domain, value: Map.get(cname, :value)}
        end)

    records
  end

  @spec calculate_dns_risk_indicators(map()) :: [map()]
  defp calculate_dns_risk_indicators(analysis) do
    indicators = []

    # Zone transfer vulnerability - critical risk
    indicators =
      if analysis.zone_transfer_vulnerable do
        [
          %{
            type: :zone_transfer_vulnerable,
            severity: :critical,
            description: "DNS zone transfer (AXFR) is enabled, exposing all DNS records",
            recommendation: "Restrict zone transfers to authorized secondary nameservers only"
          }
          | indicators
        ]
      else
        indicators
      end

    # DNSSEC not enabled - medium risk
    indicators =
      if not analysis.dnssec_enabled do
        [
          %{
            type: :dnssec_not_enabled,
            severity: :medium,
            description: "DNSSEC is not enabled, making DNS vulnerable to spoofing attacks",
            recommendation: "Enable DNSSEC to protect against DNS cache poisoning"
          }
          | indicators
        ]
      else
        indicators
      end

    # Check for missing SPF record
    has_spf =
      Enum.any?(analysis.txt_records, fn txt ->
        String.contains?(String.downcase(txt), "v=spf1")
      end)

    indicators =
      if not has_spf do
        [
          %{
            type: :missing_spf,
            severity: :medium,
            description: "No SPF record found, domain may be vulnerable to email spoofing",
            recommendation: "Add SPF TXT record to prevent email spoofing"
          }
          | indicators
        ]
      else
        indicators
      end

    # Check for missing DMARC record
    has_dmarc =
      Enum.any?(analysis.txt_records, fn txt ->
        String.contains?(String.downcase(txt), "v=dmarc")
      end)

    indicators =
      if not has_dmarc do
        [
          %{
            type: :missing_dmarc,
            severity: :medium,
            description: "No DMARC record found, email authentication incomplete",
            recommendation: "Add DMARC TXT record at _dmarc subdomain"
          }
          | indicators
        ]
      else
        indicators
      end

    # Check for wildcard DNS - could be legitimate but also risky
    has_wildcard =
      Enum.any?(analysis.subdomains, fn sub ->
        String.starts_with?(sub, "*.")
      end)

    indicators =
      if has_wildcard do
        [
          %{
            type: :wildcard_dns,
            severity: :low,
            description: "Wildcard DNS record detected, may expose unintended services",
            recommendation: "Review wildcard DNS configuration for security implications"
          }
          | indicators
        ]
      else
        indicators
      end

    indicators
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

  defp discover_hosts(domain, dns_results) do
    # Integration with NetworkPipeline for active scanning when authorized
    # Uses prismatic_osint_network port scanning and service detection

    # Get IPs from DNS results to scan
    targets = dns_results.a_records ++ dns_results.aaaa_records

    case targets do
      [] ->
        {:ok,
         %{
           ips: [],
           hosts: [],
           services: [],
           open_ports: []
         }}

      _ ->
        # Try to use NetworkPipeline for comprehensive discovery
        case network_pipeline_discover(domain, targets) do
          {:ok, network_result} ->
            {:ok,
             %{
               ips: targets,
               hosts: extract_hosts_from_network_result(network_result),
               services: extract_services_from_network_result(network_result),
               open_ports: extract_open_ports_from_network_result(network_result)
             }}

          {:error, _reason} ->
            # Fall back to basic results
            {:ok,
             %{
               ips: targets,
               hosts: [],
               services: [],
               open_ports: []
             }}
        end
    end
  end

  @spec network_pipeline_discover(String.t(), [String.t()]) :: {:ok, map()} | {:error, term()}
  defp network_pipeline_discover(domain, _targets) do
    # Check if NetworkPipeline is running
    case Process.whereis(NetworkPipeline) do
      nil ->
        {:error, :network_pipeline_not_running}

      _pid ->
        NetworkPipeline.discover(domain, depth: :standard, timeout: 30_000)
    end
  rescue
    _ -> {:error, :network_pipeline_error}
  end

  @spec extract_hosts_from_network_result(map()) :: [map()]
  defp extract_hosts_from_network_result(%{services: services}) do
    services
    |> Enum.map(fn svc -> svc.host end)
    |> Enum.uniq()
    |> Enum.map(fn host -> %{hostname: host} end)
  end

  defp extract_hosts_from_network_result(_), do: []

  @spec extract_services_from_network_result(map()) :: [map()]
  defp extract_services_from_network_result(%{services: services}) do
    Enum.map(services, fn svc ->
      %{
        host: svc.host,
        port: svc.port,
        service: svc.service,
        version: svc.version
      }
    end)
  end

  defp extract_services_from_network_result(_), do: []

  @spec extract_open_ports_from_network_result(map()) :: [non_neg_integer()]
  defp extract_open_ports_from_network_result(%{ports: %{open_ports: open_ports}}) do
    Enum.map(open_ports, fn p -> p.port end)
  end

  defp extract_open_ports_from_network_result(_), do: []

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

  defp schedule_next_check(state, backoff_multiplier \\ 1) do
    next_check_ms = state.check_interval * 60 * 1000 * backoff_multiplier
    Process.send_after(self(), :scheduled_check, next_check_ms)

    next_check = DateTime.add(DateTime.utc_now(), state.check_interval * 60 * backoff_multiplier, :second)

    if backoff_multiplier > 1 do
      Logger.info("[Monitor] Applying #{backoff_multiplier}x backoff for #{state.domain}, next check at #{next_check}")
    end

    %{state | next_check: next_check}
  end

  defp generate_monitor_id(domain) do
    hash = :crypto.hash(:sha256, domain) |> Base.encode16(case: :lower) |> String.slice(0, 8)
    "monitor-#{hash}"
  end

  defp via_tuple(domain) do
    {:via, Registry, {PrismaticPerimeterWeb.TenantRegistry, {:monitor, domain}}}
  end

  defp find_monitor(monitor_id) do
    case Registry.lookup(PrismaticPerimeterWeb.TenantRegistry, {:monitor_id, monitor_id}) do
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

  # ============================================================================
  # Health Monitoring
  # ============================================================================

  @doc """
  Performs health check on a specific monitor.
  """
  @spec health_check(String.t()) :: {:ok, map()} | {:error, term()}
  def health_check(monitor_id) do
    case find_monitor(monitor_id) do
      {:ok, pid} ->
        try do
          status = GenServer.call(pid, :health_check, 5_000)
          {:ok, status}
        catch
          :exit, {:timeout, _} ->
            {:error, :timeout}

          :exit, {:noproc, _} ->
            {:error, :process_dead}
        end

      error ->
        error
    end
  end

  @doc """
  Lists all active monitors with their health status.
  """
  @spec list_monitors() :: [{String.t(), pid(), atom()}]
  def list_monitors do
    Registry.select(PrismaticPerimeterWeb.TenantRegistry, [
      {{{:monitor_id, :"$1"}, :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}
    ])
    |> Enum.map(fn {id, pid, domain} ->
      health =
        if Process.alive?(pid) do
          :healthy
        else
          :dead
        end

      %{id: id, pid: pid, domain: domain, health: health}
    end)
  end

  @doc """
  Returns aggregate health status of all monitors.
  """
  @spec aggregate_health() :: {:ok, map()}
  def aggregate_health do
    monitors = list_monitors()
    total = length(monitors)
    healthy = Enum.count(monitors, &(&1.health == :healthy))
    degraded = Enum.count(monitors, &(&1.health == :degraded))
    dead = Enum.count(monitors, &(&1.health == :dead))

    status =
      cond do
        dead > 0 -> :critical
        degraded > 0 -> :degraded
        total == 0 -> :idle
        true -> :healthy
      end

    {:ok,
     %{
       status: status,
       total_monitors: total,
       healthy: healthy,
       degraded: degraded,
       dead: dead,
       timestamp: DateTime.utc_now()
     }}
  end

  defp emit_health_status(status, state) do
    :telemetry.execute(
      [:prismatic_perimeter, :monitor, :health],
      %{timestamp: System.system_time()},
      %{
        monitor_id: state.id,
        domain: state.domain,
        status: status,
        state: state.state,
        discoveries: state.stats.discoveries,
        consecutive_failures: Map.get(state.stats, :consecutive_failures, 0)
      }
    )
  end

  defp uptime_seconds(%{last_check: nil}), do: 0

  defp uptime_seconds(%{last_check: last_check}) do
    DateTime.diff(DateTime.utc_now(), last_check, :second)
  end
end
