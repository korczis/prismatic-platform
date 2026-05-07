# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintNetwork.Discovery.Methodology do
  @moduledoc """
  NETWORK INTELLIGENCE COMMANDER - External Attack Surface Mapping (EASM)

  Comprehensive network discovery methodologies for perimeter mapping and
  service enumeration. Implements advanced techniques for passive and active
  reconnaissance within ethical boundaries.

  ## Architecture

      ┌──────────────────────────────────────┐
      │    Network Discovery Orchestrator    │
      └─────────────┬────────────────────────┘
                    │
      ┌─────────────┴─────────────┐
      │                           │
  ┌───▼───────┐         ┌─────────▼─────────┐
  │  Passive  │         │     Active        │
  │Discovery  │         │   Enumeration     │
  └───┬───────┘         └─────────┬─────────┘
      │                           │
      ├─► DNS Mining              ├─► Port Scanning
      ├─► CT Logs                 ├─► Service Probing
      ├─► WHOIS Intel             ├─► Tech Stack Detection
      └─► Cloud Detection         └─► Security Headers

  ## Methodology Phases

  1. **Passive Reconnaissance** - Zero-touch information gathering
  2. **Active Enumeration** - Controlled interaction with targets
  3. **Service Fingerprinting** - Technology identification
  4. **Attack Surface Scoring** - Risk assessment and prioritization
  """

  use GenServer

  alias PrismaticOsintNetwork.Discovery.{
    ActiveScanner,
    CloudDetector,
    PassiveDNS,
    ServiceFingerprint
  }

  require Logger

  # Discovery configuration
  @type discovery_config :: %{
          passive_enabled: boolean(),
          active_enabled: boolean(),
          max_concurrent: non_neg_integer(),
          timeout: non_neg_integer(),
          rate_limit: non_neg_integer(),
          cloud_providers: [atom()],
          service_ports: [non_neg_integer()]
        }

  # Discovery result structure
  @type discovery_result :: %{
          target: String.t(),
          timestamp: DateTime.t(),
          passive_findings: map(),
          active_findings: map(),
          services: [service_info()],
          attack_surface: attack_surface_score(),
          metadata: map()
        }

  @type service_info :: %{
          host: String.t(),
          port: non_neg_integer(),
          protocol: String.t(),
          service: String.t(),
          version: String.t() | nil,
          fingerprint: map(),
          headers: map(),
          vulnerabilities: [String.t()]
        }

  @type attack_surface_score :: %{
          total_score: float(),
          exposure_level: :critical | :high | :medium | :low,
          exposed_services: non_neg_integer(),
          cloud_assets: non_neg_integer(),
          vulnerable_components: non_neg_integer(),
          recommendations: [String.t()]
        }

  defstruct [
    :config,
    :active_discoveries,
    :discovery_cache,
    :metrics,
    :rate_limiter
  ]

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute comprehensive network discovery for a target domain.

  ## Options
    * `:passive_only` - Skip active enumeration
    * `:deep_scan` - Enable exhaustive service scanning
    * `:cloud_focus` - Prioritize cloud infrastructure discovery
    * `:quick_scan` - Fast reconnaissance with limited depth
  """
  @spec discover(String.t(), keyword()) :: {:ok, discovery_result()} | {:error, term()}
  def discover(target, opts \\ []) do
    GenServer.call(__MODULE__, {:discover, target, opts}, 600_000)
  end

  @doc """
  Execute passive DNS reconnaissance for subdomain enumeration.
  """
  @spec passive_dns_enum(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def passive_dns_enum(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:passive_dns, domain, opts}, 5_000)
  end

  @doc """
  Perform service fingerprinting on discovered hosts.
  """
  @spec fingerprint_services([String.t()], keyword()) :: {:ok, [service_info()]} | {:error, term()}
  def fingerprint_services(hosts, opts \\ []) do
    GenServer.call(__MODULE__, {:fingerprint, hosts, opts}, 5_000)
  end

  @doc """
  Calculate attack surface score for discovered assets.
  """
  @spec calculate_attack_surface(discovery_result()) :: attack_surface_score()
  def calculate_attack_surface(discovery_result) do
    GenServer.call(__MODULE__, {:calculate_surface, discovery_result}, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    config = build_config(opts)

    state = %__MODULE__{
      config: config,
      active_discoveries: %{},
      discovery_cache: %{},
      metrics: init_metrics(),
      rate_limiter: init_rate_limiter(config)
    }

    Logger.info("Network Discovery Methodology initialized", config: config)
    {:ok, state}
  end

  @impl true
  def handle_call({:discover, target, opts}, _from, state) do
    case execute_discovery(target, opts, state) do
      {:ok, result} ->
        updated_state = update_discovery_cache(state, target, result)
        {:reply, {:ok, result}, updated_state}

      {:error, reason} = error ->
        Logger.error("Discovery failed for #{target}: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:passive_dns, domain, opts}, _from, state) do
    result = execute_passive_dns(domain, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:fingerprint, hosts, opts}, _from, state) do
    result = execute_fingerprinting(hosts, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:calculate_surface, discovery_result}, _from, state) do
    score = calculate_surface_score(discovery_result, state)
    {:reply, score, state}
  end

  # Private Functions - Discovery Execution

  defp execute_discovery(target, opts, state) do
    with :ok <- validate_target(target),
         {:ok, passive_results} <- run_passive_discovery(target, opts, state),
         {:ok, active_results} <- maybe_run_active_discovery(target, passive_results, opts, state),
         {:ok, services} <- identify_services(passive_results, active_results, state) do
      attack_surface =
        calculate_surface_score(
          %{
            passive_findings: passive_results,
            active_findings: active_results,
            services: services
          },
          state
        )

      {:ok,
       %{
         target: target,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
         passive_findings: passive_results,
         active_findings: active_results,
         services: services,
         attack_surface: attack_surface,
         metadata: build_metadata(opts)
       }}
    end
  end

  defp run_passive_discovery(target, _opts, state) do
    tasks = [
      Task.async(fn -> PassiveDNS.enumerate_subdomains(target) end),
      Task.async(fn -> PassiveDNS.certificate_transparency_search(target) end),
      Task.async(fn -> CloudDetector.detect_cloud_assets(target) end),
      Task.async(fn -> PassiveDNS.whois_intelligence(target) end),
      Task.async(fn -> PassiveDNS.search_engine_discovery(target) end)
    ]

    results = Task.await_many(tasks, state.config.timeout)

    {:ok,
     %{
       subdomains: Enum.at(results, 0),
       certificates: Enum.at(results, 1),
       cloud_assets: Enum.at(results, 2),
       whois_data: Enum.at(results, 3),
       search_results: Enum.at(results, 4)
     }}
  end

  defp maybe_run_active_discovery(target, passive_results, opts, state) do
    if Keyword.get(opts, :passive_only, false) or not state.config.active_enabled do
      {:ok, %{}}
    else
      run_active_discovery(target, passive_results, opts, state)
    end
  end

  defp run_active_discovery(_target, passive_results, opts, state) do
    hosts = extract_hosts(passive_results)

    tasks = [
      Task.async(fn -> ActiveScanner.scan_ports(hosts, state.config.service_ports) end),
      Task.async(fn -> ServiceFingerprint.detect_technologies(hosts) end),
      Task.async(fn -> ActiveScanner.analyze_security_headers(hosts) end),
      Task.async(fn -> ActiveScanner.detect_vulnerabilities(hosts, opts) end)
    ]

    results = Task.await_many(tasks, state.config.timeout)

    {:ok,
     %{
       port_scan: Enum.at(results, 0),
       technologies: Enum.at(results, 1),
       security_headers: Enum.at(results, 2),
       vulnerabilities: Enum.at(results, 3)
     }}
  end

  defp identify_services(_passive_results, active_results, _state) do
    services =
      active_results
      |> Map.get(:port_scan, %{})
      |> Enum.flat_map(fn {host, ports} ->
        Enum.map(ports, fn port_info ->
          %{
            host: host,
            port: port_info.port,
            protocol: port_info.protocol || "tcp",
            service: port_info.service || "unknown",
            version: port_info.version,
            fingerprint: get_fingerprint(host, port_info.port, active_results),
            headers: get_headers(host, active_results),
            vulnerabilities: get_vulnerabilities(host, port_info.port, active_results)
          }
        end)
      end)

    {:ok, services}
  end

  defp calculate_surface_score(discovery_result, _state) do
    services = Map.get(discovery_result, :services, [])
    vulnerabilities = extract_all_vulnerabilities(discovery_result)
    cloud_count = count_cloud_assets(discovery_result)

    exposure_score = calculate_exposure_score(services, vulnerabilities)
    exposure_level = determine_exposure_level(exposure_score)

    %{
      total_score: exposure_score,
      exposure_level: exposure_level,
      exposed_services: length(services),
      cloud_assets: cloud_count,
      vulnerable_components: length(vulnerabilities),
      recommendations: generate_recommendations(discovery_result, exposure_level)
    }
  end

  # Passive DNS Operations

  defp execute_passive_dns(domain, opts, _state) do
    sources = Keyword.get(opts, :sources, [:all])

    results = %{
      subdomains: PassiveDNS.enumerate_subdomains(domain, sources: sources),
      dns_records: PassiveDNS.get_dns_records(domain),
      historical: PassiveDNS.historical_dns_data(domain),
      associated: PassiveDNS.find_associated_domains(domain)
    }

    {:ok, results}
  end

  # Service Fingerprinting

  defp execute_fingerprinting(hosts, opts, state) do
    depth = Keyword.get(opts, :depth, :standard)

    services =
      hosts
      |> Task.async_stream(
        fn host -> ServiceFingerprint.fingerprint_host(host, depth: depth) end,
        max_concurrency: state.config.max_concurrent,
        timeout: state.config.timeout
      )
      |> Enum.map(fn {:ok, result} -> result end)
      |> List.flatten()

    {:ok, services}
  end

  # Utility Functions

  defp validate_target(target) do
    cond do
      valid_domain?(target) -> :ok
      valid_ip?(target) -> :ok
      valid_cidr?(target) -> :ok
      true -> {:error, :invalid_target}
    end
  end

  defp valid_domain?(target) do
    String.match?(target, ~r/^([a-z0-9]+(-[a-z0-9]+)*\.)+[a-z]{2,}$/i)
  end

  defp valid_ip?(target) do
    case :inet.parse_address(String.to_charlist(target)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp valid_cidr?(target) do
    String.match?(target, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\/\d{1,2}$/)
  end

  defp extract_hosts(passive_results) do
    subdomains = Map.get(passive_results, :subdomains, [])

    cloud_hosts =
      passive_results
      |> Map.get(:cloud_assets, %{})
      |> Map.values()
      |> List.flatten()
      |> Enum.map(& &1.hostname)
      |> Enum.filter(& &1)

    Enum.uniq(subdomains ++ cloud_hosts)
  end

  defp get_fingerprint(host, port, active_results) do
    active_results
    |> Map.get(:technologies, %{})
    |> Map.get({host, port}, %{})
  end

  defp get_headers(host, active_results) do
    active_results
    |> Map.get(:security_headers, %{})
    |> Map.get(host, %{})
  end

  defp get_vulnerabilities(host, port, active_results) do
    active_results
    |> Map.get(:vulnerabilities, %{})
    |> Map.get({host, port}, [])
  end

  defp extract_all_vulnerabilities(discovery_result) do
    discovery_result
    |> Map.get(:services, [])
    |> Enum.flat_map(& &1.vulnerabilities)
    |> Enum.uniq()
  end

  defp count_cloud_assets(discovery_result) do
    discovery_result
    |> get_in([:passive_findings, :cloud_assets])
    |> case do
      nil ->
        0

      assets when is_map(assets) ->
        assets |> Map.values() |> List.flatten() |> length()

      _ ->
        0
    end
  end

  defp calculate_exposure_score(services, vulnerabilities) do
    base_score = length(services) * 10
    vuln_score = length(vulnerabilities) * 25

    critical_services =
      services
      |> Enum.filter(fn s -> s.port in [22, 23, 3389, 445, 3306, 5432] end)
      |> length()

    critical_score = critical_services * 50

    min(100, base_score + vuln_score + critical_score)
  end

  defp determine_exposure_level(score) when score >= 80, do: :critical
  defp determine_exposure_level(score) when score >= 60, do: :high
  defp determine_exposure_level(score) when score >= 40, do: :medium
  defp determine_exposure_level(_score), do: :low

  defp generate_recommendations(_discovery_result, exposure_level) do
    base_recommendations = [
      "Implement regular attack surface monitoring",
      "Configure security headers on all web services",
      "Minimize exposed services to internet"
    ]

    exposure_recommendations =
      case exposure_level do
        :critical ->
          [
            "URGENT: Review and restrict exposed critical services",
            "Implement network segmentation immediately",
            "Deploy WAF/DDoS protection"
          ]

        :high ->
          [
            "Review exposed services and apply principle of least privilege",
            "Implement multi-factor authentication on all services",
            "Schedule penetration testing"
          ]

        :medium ->
          [
            "Review service configurations",
            "Implement monitoring and alerting"
          ]

        :low ->
          ["Maintain current security posture"]
      end

    base_recommendations ++ exposure_recommendations
  end

  defp update_discovery_cache(state, target, result) do
    updated_cache = Map.put(state.discovery_cache, target, {result, DateTime.utc_now()})

    # Limit cache size
    trimmed_cache =
      if map_size(updated_cache) > 100 do
        updated_cache
        |> Enum.sort_by(fn {_, {_, timestamp}} -> timestamp end)
        |> Enum.drop(1)
        |> Map.new()
      else
        updated_cache
      end

    %{state | discovery_cache: trimmed_cache}
  end

  defp build_config(opts) do
    %{
      passive_enabled: Keyword.get(opts, :passive_enabled, true),
      active_enabled: Keyword.get(opts, :active_enabled, true),
      max_concurrent: Keyword.get(opts, :max_concurrent, 10),
      timeout: Keyword.get(opts, :timeout, 60_000),
      rate_limit: Keyword.get(opts, :rate_limit, 100),
      cloud_providers: Keyword.get(opts, :cloud_providers, [:aws, :azure, :gcp]),
      service_ports: Keyword.get(opts, :service_ports, common_ports())
    }
  end

  defp common_ports do
    [
      21,
      22,
      23,
      25,
      53,
      80,
      110,
      111,
      135,
      139,
      143,
      443,
      445,
      993,
      995,
      1723,
      3306,
      3389,
      5900,
      8080,
      8443,
      8888,
      10_000
    ]
  end

  defp init_metrics do
    %{
      discoveries_completed: 0,
      discoveries_failed: 0,
      total_services_found: 0,
      total_vulnerabilities: 0,
      start_time: DateTime.utc_now()
    }
  end

  defp init_rate_limiter(config) do
    %{
      max_rate: config.rate_limit,
      window: to_timeout(second: 1),
      current: 0,
      reset_at: DateTime.utc_now()
    }
  end

  defp build_metadata(opts) do
    %{
      scan_type: determine_scan_type(opts),
      options: Keyword.take(opts, [:passive_only, :deep_scan, :cloud_focus, :quick_scan]),
      version: "1.0.0"
    }
  end

  defp determine_scan_type(opts) do
    cond do
      Keyword.get(opts, :passive_only) -> :passive
      Keyword.get(opts, :deep_scan) -> :deep
      Keyword.get(opts, :quick_scan) -> :quick
      true -> :standard
    end
  end
end
