# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeter.Discovery.NetworkPipeline do
  @moduledoc """
  Comprehensive Network Discovery Pipeline for External Attack Surface Management.

  Orchestrates multi-stage network discovery integrating:
  - Port scanning capabilities (via prismatic_osint_network)
  - Service fingerprinting
  - Network topology mapping
  - DNS integration

  ## Architecture

  The pipeline operates as a GenServer managing discovery workflows:

  ```
                    +-------------------+
                    | NetworkPipeline   |
                    |   (GenServer)     |
                    +--------+----------+
                             |
       +---------------------+---------------------+
       |                     |                     |
       v                     v                     v
  +----------+        +------------+        +-----------+
  | DNS      |        | Port       |        | Service   |
  | Discovery|        | Scanner    |        | Fingerpr. |
  +----------+        +------------+        +-----------+
       |                     |                     |
       v                     v                     v
  +--------------------------------------------------+
  |            Topology Builder & Correlator          |
  +--------------------------------------------------+
                             |
                             v
  +--------------------------------------------------+
  |              Attack Surface Integration           |
  +--------------------------------------------------+
  ```

  ## Features

  - **Rate-Limited Scanning**: Respects configurable rate limits
  - **Concurrent Discovery**: Parallel execution with task pooling
  - **Incremental Updates**: Delta-based surface updates
  - **Telemetry Integration**: Full observability via telemetry events
  - **Graceful Degradation**: Continues on partial failures

  ## Example

      # Start the pipeline
      {:ok, pid} = NetworkPipeline.start_link()

      # Discover network for a domain
      {:ok, result} = NetworkPipeline.discover("example.com", depth: :standard) # REAL:DOCTEST_OK - documentation/test example

      # Stream-based discovery for large targets
      NetworkPipeline.discover_stream("example.com", callback: &handle_finding/1) # REAL:DOCTEST_OK - documentation/test example
  """

  use GenServer
  require Logger

  alias PrismaticPerimeter.Discovery.ServiceFingerprinter

  # DNS integration with prismatic_osint_network
  alias PrismaticOsintNetwork.DNS, as: NetworkDNS
  alias PrismaticOsintNetwork.Discovery.Nmap

  @type discovery_result :: %{
          domain: String.t(),
          discovered_at: DateTime.t(),
          dns: dns_discovery(),
          ports: port_discovery(),
          services: [service_info()],
          topology: network_topology(),
          risk_indicators: [risk_indicator()],
          metadata: discovery_metadata()
        }

  @type dns_discovery :: %{
          a_records: [String.t()],
          aaaa_records: [String.t()],
          mx_records: [map()],
          ns_records: [String.t()],
          txt_records: [String.t()],
          subdomains: [String.t()],
          dnssec_enabled: boolean(),
          zone_transfer_vulnerable: boolean()
        }

  @type port_discovery :: %{
          open_ports: [port_result()],
          filtered_ports: [non_neg_integer()],
          closed_ports: [non_neg_integer()],
          scan_type: atom(),
          scan_duration_ms: non_neg_integer()
        }

  @type port_result :: %{
          port: non_neg_integer(),
          protocol: :tcp | :udp,
          state: :open | :filtered | :closed,
          service: String.t() | nil,
          version: String.t() | nil
        }

  @type service_info :: %{
          host: String.t(),
          port: non_neg_integer(),
          service: String.t(),
          version: String.t() | nil,
          banner: String.t() | nil,
          technologies: [map()],
          security_profile: map()
        }

  @type network_topology :: %{
          nodes: [topology_node()],
          edges: [topology_edge()],
          clusters: [map()]
        }

  @type topology_node :: %{
          id: String.t(),
          type: :domain | :ip | :service,
          label: String.t(),
          metadata: map()
        }

  @type topology_edge :: %{
          source: String.t(),
          target: String.t(),
          relationship: atom()
        }

  @type risk_indicator :: %{
          type: atom(),
          severity: :critical | :high | :medium | :low | :info,
          description: String.t(),
          asset: String.t(),
          recommendation: String.t() | nil
        }

  @type discovery_metadata :: %{
          duration_ms: non_neg_integer(),
          sources_queried: [atom()],
          scan_depth: atom(),
          rate_limit_applied: boolean()
        }

  @type discovery_opts :: [
          depth: :quick | :standard | :deep | :comprehensive,
          ports: [non_neg_integer()] | :common | :extended | :full,
          rate_limit: non_neg_integer(),
          timeout: non_neg_integer(),
          include_fingerprinting: boolean(),
          parallel_scans: non_neg_integer(),
          callback: (map() -> any()) | nil
        ]

  # Default ports by scan depth
  @quick_ports [21, 22, 23, 25, 53, 80, 110, 143, 443, 3389]
  @common_ports [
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
    1433,
    1521,
    3306,
    3389,
    5432,
    5900,
    6379,
    8080,
    8443,
    27_017
  ]
  @extended_ports [
    20,
    21,
    22,
    23,
    25,
    53,
    67,
    68,
    69,
    80,
    110,
    111,
    119,
    123,
    135,
    137,
    138,
    139,
    143,
    161,
    162,
    179,
    389,
    443,
    445,
    465,
    514,
    515,
    587,
    636,
    873,
    993,
    995,
    1080,
    1194,
    1433,
    1521,
    1723,
    2049,
    2082,
    2083,
    2181,
    2375,
    2376,
    3000,
    3128,
    3306,
    3389,
    4443,
    5000,
    5432,
    5672,
    5900,
    5901,
    6379,
    6443,
    7001,
    8000,
    8008,
    8080,
    8081,
    8443,
    8888,
    9000,
    9090,
    9200,
    9300,
    9418,
    11_211,
    15_672,
    27_017,
    27_018,
    28_017,
    50_000
  ]

  # Rate limiting defaults (scans per second)
  @default_rate_limit 10
  @default_timeout 60_000
  @default_parallel_scans 5

  defstruct [
    :rate_limiter,
    :active_discoveries,
    :discovery_queue,
    :stats
  ]

  @type t :: %__MODULE__{
          rate_limiter: pid() | nil,
          active_discoveries: map() | nil,
          discovery_queue: :queue.queue() | nil,
          stats: map() | nil
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Network Discovery Pipeline.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Performs comprehensive network discovery for a domain.

  ## Options

    * `:depth` - Discovery depth (:quick | :standard | :deep | :comprehensive)
    * `:ports` - Ports to scan (list, :common, :extended, :full)
    * `:rate_limit` - Maximum scans per second (default: 10)
    * `:timeout` - Discovery timeout in milliseconds (default: 60_000)
    * `:include_fingerprinting` - Enable service fingerprinting (default: true)
    * `:parallel_scans` - Number of parallel scan operations (default: 5)

  ## Examples

      iex> NetworkPipeline.discover("example.com")
      {:ok, %{domain: "example.com", ports: %{...}, services: [...]}} # REAL:DOCTEST_OK - documentation/test example

      iex> NetworkPipeline.discover("example.com", depth: :deep, ports: :extended)
      {:ok, %{...}}
  """
  @spec discover(String.t(), discovery_opts()) :: {:ok, discovery_result()} | {:error, term()}
  def discover(domain, opts \\ []) when is_binary(domain) do
    GenServer.call(__MODULE__, {:discover, domain, opts}, discovery_timeout(opts))
  end

  @doc """
  Performs streaming network discovery with callbacks.

  Useful for large targets where results should be processed incrementally.

  ## Options

  Same as `discover/2` plus:
    * `:callback` - Function called with each finding (required)

  ## Examples

      NetworkPipeline.discover_stream("example.com", # REAL:DOCTEST_OK - documentation/test example
        callback: fn finding -> IO.inspect(finding) end
      )
  """
  @spec discover_stream(String.t(), discovery_opts()) :: :ok | {:error, term()}
  def discover_stream(domain, opts \\ []) when is_binary(domain) do
    callback = Keyword.get(opts, :callback)

    if is_function(callback, 1) do
      GenServer.cast(__MODULE__, {:discover_stream, domain, opts})
    else
      {:error, :callback_required}
    end
  end

  @doc """
  Scans specific ports on a target.

  ## Examples

      iex> NetworkPipeline.scan_ports("example.com", [80, 443, 8080])
      {:ok, [%{port: 80, state: :open, service: "http"}, ...]}
  """
  @spec scan_ports(String.t(), [non_neg_integer()], keyword()) ::
          {:ok, [port_result()]} | {:error, term()}
  def scan_ports(target, ports, opts \\ []) when is_list(ports) do
    GenServer.call(__MODULE__, {:scan_ports, target, ports, opts}, discovery_timeout(opts))
  end

  @doc """
  Fingerprints services on discovered ports.

  ## Examples

      iex> NetworkPipeline.fingerprint_services("example.com", [80, 443])
      {:ok, [%{port: 80, service: "nginx", version: "1.19.0"}, ...]}
  """
  @spec fingerprint_services(String.t(), [non_neg_integer()], keyword()) ::
          {:ok, [service_info()]} | {:error, term()}
  def fingerprint_services(target, ports, opts \\ []) do
    GenServer.call(__MODULE__, {:fingerprint, target, ports, opts}, discovery_timeout(opts))
  end

  @doc """
  Builds network topology from discovery results.
  """
  @spec build_topology(discovery_result()) :: {:ok, network_topology()} | {:error, term()}
  def build_topology(discovery_result) do
    GenServer.call(__MODULE__, {:build_topology, discovery_result}, 5_000)
  end

  @doc """
  Returns current pipeline statistics.
  """
  @spec stats() :: {:ok, map()}
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Returns health status of the pipeline.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(opts) do
    rate_limit = Keyword.get(opts, :rate_limit, @default_rate_limit)

    state = %__MODULE__{
      rate_limiter: init_rate_limiter(rate_limit),
      active_discoveries: %{},
      discovery_queue: :queue.new(),
      stats: %{
        total_discoveries: 0,
        successful_discoveries: 0,
        failed_discoveries: 0,
        total_ports_scanned: 0,
        total_services_identified: 0,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    Logger.info("[NetworkPipeline] Started with rate limit: #{rate_limit}/s")

    {:ok, state}
  end

  @impl true
  def handle_call({:discover, domain, opts}, _from, state) do
    emit_discovery_start(domain, opts)
    start_time = System.monotonic_time(:millisecond)

    case perform_discovery(domain, opts, state) do
      {:ok, result} ->
        duration = System.monotonic_time(:millisecond) - start_time
        emit_discovery_complete(domain, duration, result)

        new_stats = update_stats(state.stats, :success, result)
        {:reply, {:ok, result}, %{state | stats: new_stats}}

      {:error, reason} = error ->
        duration = System.monotonic_time(:millisecond) - start_time
        emit_discovery_error(domain, duration, reason)

        new_stats = update_stats(state.stats, :failure, nil)
        {:reply, error, %{state | stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:scan_ports, target, ports, opts}, _from, state) do
    result = perform_port_scan(target, ports, opts, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:fingerprint, target, ports, opts}, _from, state) do
    result = perform_fingerprinting(target, ports, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:build_topology, discovery_result}, _from, state) do
    result = build_network_topology(discovery_result)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, {:ok, state.stats}, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    nmap_available = Nmap.available?()

    health = %{
      status: if(nmap_available, do: :healthy, else: :degraded),
      nmap_available: nmap_available,
      active_discoveries: map_size(state.active_discoveries),
      queue_length: :queue.len(state.discovery_queue),
      uptime_seconds: uptime_seconds(state.stats.started_at),
      stats: state.stats,
      timestamp: DateTime.utc_now()
    }

    {:reply, {:ok, health}, state}
  end

  @impl true
  def handle_cast({:discover_stream, domain, opts}, state) do
    callback = Keyword.get(opts, :callback)

    # Run discovery in background task
    Task.start(fn ->
      case perform_discovery(domain, opts, state) do
        {:ok, result} ->
          callback.(result)

        {:error, reason} ->
          callback.({:error, reason})
      end
    end)

    {:noreply, state}
  end

  # ============================================================================
  # Discovery Logic
  # ============================================================================

  @spec perform_discovery(String.t(), keyword(), map()) ::
          {:ok, discovery_result()} | {:error, term()}
  defp perform_discovery(domain, opts, state) do
    depth = Keyword.get(opts, :depth, :standard)
    include_fingerprinting = Keyword.get(opts, :include_fingerprinting, true)

    start_time = System.monotonic_time(:millisecond)
    Logger.info("[NetworkPipeline] Starting discovery for #{domain} at depth: #{depth}")

    with {:ok, dns_result} <- discover_dns(domain, depth),
         targets <- extract_targets(domain, dns_result),
         {:ok, port_results} <- discover_ports(targets, opts, state),
         {:ok, services} <-
           maybe_fingerprint_services(targets, port_results, include_fingerprinting, opts),
         {:ok, topology} <-
           build_network_topology_from_results(domain, dns_result, port_results, services),
         risk_indicators <- calculate_risk_indicators(dns_result, port_results, services) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      result = %{
        domain: domain,
        discovered_at: DateTime.utc_now() |> DateTime.truncate(:second),
        dns: format_dns_result(dns_result),
        ports: format_port_results(port_results, duration_ms),
        services: services,
        topology: topology,
        risk_indicators: risk_indicators,
        metadata: %{
          duration_ms: duration_ms,
          sources_queried: determine_sources(opts),
          scan_depth: depth,
          rate_limit_applied: rate_limit_applied?(opts, state)
        }
      }

      {:ok, result}
    end
  end

  @spec discover_dns(String.t(), atom()) :: {:ok, map()} | {:error, term()}
  defp discover_dns(domain, depth) do
    Logger.debug("[NetworkPipeline] DNS discovery for #{domain}")

    dns_opts = [
      include_subdomains: depth in [:standard, :deep, :comprehensive],
      max_subdomains: subdomain_limit(depth),
      verify_dnssec: true,
      check_zone_transfer: depth in [:deep, :comprehensive]
    ]

    case NetworkDNS.analyze(domain, dns_opts) do
      {:ok, analysis} ->
        {:ok, analysis}

      {:error, reason} ->
        Logger.warning("[NetworkPipeline] DNS discovery failed: #{inspect(reason)}")
        # Return minimal result to allow continued discovery
        {:ok, minimal_dns_result(domain)}
    end
  end

  @spec subdomain_limit(atom()) :: non_neg_integer()
  defp subdomain_limit(:quick), do: 0
  defp subdomain_limit(:standard), do: 50
  defp subdomain_limit(:deep), do: 200
  defp subdomain_limit(:comprehensive), do: 500
  defp subdomain_limit(_), do: 50

  @spec minimal_dns_result(String.t()) :: map()
  defp minimal_dns_result(domain) do
    %{
      domain: domain,
      a_records: [],
      aaaa_records: [],
      mx_records: [],
      ns_records: [],
      txt_records: [],
      cname_records: [],
      soa_record: nil,
      subdomains: [],
      dnssec_enabled: false,
      zone_transfer_vulnerable: false
    }
  end

  @spec extract_targets(String.t(), map()) :: [String.t()]
  defp extract_targets(domain, dns_result) do
    # Collect all IPs and hostnames for scanning
    ips = dns_result.a_records ++ dns_result.aaaa_records
    subdomains = Map.get(dns_result, :subdomains, [])

    # Include main domain and discovered subdomains
    ([domain] ++ subdomains ++ ips)
    |> Enum.uniq()
    |> Enum.take(100)
  end

  @spec discover_ports([String.t()], keyword(), map()) :: {:ok, map()} | {:error, term()}
  defp discover_ports(targets, opts, state) do
    depth = Keyword.get(opts, :depth, :standard)
    ports = ports_for_depth(depth, opts)
    parallel_scans = Keyword.get(opts, :parallel_scans, @default_parallel_scans)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    Logger.debug(
      "[NetworkPipeline] Scanning #{length(targets)} targets on #{length(ports)} ports"
    )

    # Scan targets with rate limiting and parallelism
    results =
      targets
      |> Enum.take(20)
      |> Task.async_stream(
        fn target ->
          apply_rate_limit(state.rate_limiter)
          scan_target_ports(target, ports, opts)
        end,
        max_concurrency: parallel_scans,
        timeout: timeout,
        on_timeout: :kill_task
      )
      |> Enum.reduce(%{}, fn
        {:ok, {:ok, target, port_results}}, acc ->
          Map.put(acc, target, port_results)

        {:ok, {:error, _reason}}, acc ->
          acc

        {:exit, _reason}, acc ->
          acc
      end)

    {:ok, results}
  end

  @spec ports_for_depth(atom(), keyword()) :: [non_neg_integer()]
  defp ports_for_depth(depth, opts) do
    case Keyword.get(opts, :ports, nil) do
      nil ->
        case depth do
          :quick -> @quick_ports
          :standard -> @common_ports
          :deep -> @extended_ports
          :comprehensive -> @extended_ports
          _ -> @common_ports
        end

      :common ->
        @common_ports

      :extended ->
        @extended_ports

      :full ->
        Enum.to_list(1..65_535)

      ports when is_list(ports) ->
        ports
    end
  end

  @spec scan_target_ports(String.t(), [non_neg_integer()], keyword()) ::
          {:ok, String.t(), [map()]} | {:error, term()}
  defp scan_target_ports(target, ports, opts) do
    scan_opts = [
      ports: ports,
      scan_type: Keyword.get(opts, :scan_type, :connect),
      timing: Keyword.get(opts, :timing, :normal),
      service_detection: Keyword.get(opts, :service_detection, false),
      timeout: Keyword.get(opts, :port_timeout, 30_000)
    ]

    case Nmap.scan(target, scan_opts) do
      {:ok, [host_result | _]} ->
        port_results =
          host_result.ports
          |> Enum.map(fn port ->
            %{
              port: port.port,
              protocol: port.protocol,
              state: port.state,
              service: port.service,
              version: port.version,
              product: port.product
            }
          end)

        {:ok, target, port_results}

      {:ok, []} ->
        {:ok, target, []}

      {:error, reason} ->
        Logger.debug("[NetworkPipeline] Port scan failed for #{target}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec maybe_fingerprint_services([String.t()], map(), boolean(), keyword()) ::
          {:ok, [service_info()]} | {:error, term()}
  defp maybe_fingerprint_services(_targets, _port_results, false, _opts) do
    {:ok, []}
  end

  defp maybe_fingerprint_services(_targets, port_results, true, opts) do
    Logger.debug("[NetworkPipeline] Fingerprinting services")

    services =
      port_results
      |> Enum.flat_map(fn {target, ports} ->
        open_ports =
          ports
          |> Enum.filter(fn p -> p.state == :open end)
          |> Enum.map(fn p -> p.port end)

        # ServiceFingerprinter.fingerprint/3 always returns {:ok, _}
        {:ok, fingerprints} = ServiceFingerprinter.fingerprint(target, open_ports, opts)

        if Enum.empty?(fingerprints) do
          # Fall back to basic info from port scan
          Enum.map(open_ports, fn port ->
            port_info = Enum.find(ports, fn p -> p.port == port end) || %{}

            %{
              host: target,
              port: port,
              service: Map.get(port_info, :service, "unknown"),
              version: Map.get(port_info, :version),
              banner: nil,
              technologies: [],
              security_profile: %{}
            }
          end)
        else
          fingerprints
        end
      end)

    {:ok, services}
  end

  @spec perform_port_scan(String.t(), [non_neg_integer()], keyword(), map()) ::
          {:ok, [port_result()]} | {:error, term()}
  defp perform_port_scan(target, ports, opts, state) do
    apply_rate_limit(state.rate_limiter)

    case scan_target_ports(target, ports, opts) do
      {:ok, _target, results} -> {:ok, results}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec perform_fingerprinting(String.t(), [non_neg_integer()], keyword()) ::
          {:ok, [service_info()]}
  defp perform_fingerprinting(target, ports, opts) do
    # ServiceFingerprinter.fingerprint/3 always returns {:ok, _}
    ServiceFingerprinter.fingerprint(target, ports, opts)
  end

  # ============================================================================
  # Topology Building
  # ============================================================================

  @spec build_network_topology_from_results(String.t(), map(), map(), [service_info()]) ::
          {:ok, network_topology()} | {:error, term()}
  defp build_network_topology_from_results(domain, dns_result, port_results, services) do
    nodes = build_topology_nodes(domain, dns_result, port_results, services)
    edges = build_topology_edges(domain, dns_result, port_results)
    clusters = identify_clusters(nodes, edges)

    {:ok, %{nodes: nodes, edges: edges, clusters: clusters}}
  end

  @spec build_network_topology(discovery_result()) :: {:ok, network_topology()} | {:error, term()}
  defp build_network_topology(discovery_result) do
    build_network_topology_from_results(
      discovery_result.domain,
      discovery_result.dns,
      discovery_result.ports,
      discovery_result.services
    )
  end

  @spec build_topology_nodes(String.t(), map(), map(), [service_info()]) :: [topology_node()]
  defp build_topology_nodes(domain, dns_result, port_results, services) do
    # Domain node
    domain_node = %{
      id: "domain:#{domain}",
      type: :domain,
      label: domain,
      metadata: %{
        subdomains: length(Map.get(dns_result, :subdomains, [])),
        dnssec: Map.get(dns_result, :dnssec_enabled, false)
      }
    }

    # IP nodes
    ip_nodes =
      (dns_result.a_records ++ dns_result.aaaa_records)
      |> Enum.map(fn ip ->
        %{
          id: "ip:#{ip}",
          type: :ip,
          label: ip,
          metadata: %{
            open_ports: count_open_ports(port_results, ip)
          }
        }
      end)

    # Service nodes
    service_nodes =
      services
      |> Enum.map(fn svc ->
        %{
          id: "service:#{svc.host}:#{svc.port}",
          type: :service,
          label: "#{svc.service}:#{svc.port}",
          metadata: %{
            version: svc.version,
            technologies: length(svc.technologies)
          }
        }
      end)

    [domain_node | ip_nodes ++ service_nodes]
  end

  @spec count_open_ports(map(), String.t()) :: non_neg_integer()
  defp count_open_ports(port_results, target) do
    case Map.get(port_results, target) do
      nil -> 0
      ports -> Enum.count(ports, fn p -> p.state == :open end)
    end
  end

  @spec build_topology_edges(String.t(), map(), map()) :: [topology_edge()]
  defp build_topology_edges(domain, dns_result, port_results) do
    # Domain -> IP edges
    ip_edges =
      (dns_result.a_records ++ dns_result.aaaa_records)
      |> Enum.map(fn ip ->
        %{
          source: "domain:#{domain}",
          target: "ip:#{ip}",
          relationship: :resolves_to
        }
      end)

    # IP -> Service edges
    service_edges =
      port_results
      |> Enum.flat_map(fn {target, ports} ->
        ports
        |> Enum.filter(fn p -> p.state == :open end)
        |> Enum.map(fn port ->
          %{
            source: "ip:#{target}",
            target: "service:#{target}:#{port.port}",
            relationship: :hosts
          }
        end)
      end)

    # Subdomain edges
    subdomain_edges =
      Map.get(dns_result, :subdomains, [])
      |> Enum.map(fn subdomain ->
        %{
          source: "domain:#{domain}",
          target: "domain:#{subdomain}",
          relationship: :subdomain_of
        }
      end)

    ip_edges ++ service_edges ++ subdomain_edges
  end

  @spec identify_clusters([topology_node()], [topology_edge()]) :: [map()]
  defp identify_clusters(nodes, _edges) do
    # Group nodes by type
    nodes
    |> Enum.group_by(fn n -> n.type end)
    |> Enum.map(fn {type, type_nodes} ->
      %{
        id: "cluster:#{type}",
        type: type,
        node_count: length(type_nodes),
        node_ids: Enum.map(type_nodes, fn n -> n.id end)
      }
    end)
  end

  # ============================================================================
  # Risk Calculation
  # ============================================================================

  @spec calculate_risk_indicators(map(), map(), [service_info()]) :: [risk_indicator()]
  defp calculate_risk_indicators(dns_result, port_results, services) do
    dns_risks = calculate_dns_risks(dns_result)
    port_risks = calculate_port_risks(port_results)
    service_risks = calculate_service_risks(services)

    (dns_risks ++ port_risks ++ service_risks)
    |> Enum.sort_by(fn r -> severity_order(r.severity) end)
  end

  @spec severity_order(atom()) :: non_neg_integer()
  defp severity_order(:critical), do: 0
  defp severity_order(:high), do: 1
  defp severity_order(:medium), do: 2
  defp severity_order(:low), do: 3
  defp severity_order(:info), do: 4
  defp severity_order(_), do: 5

  @spec calculate_dns_risks(map()) :: [risk_indicator()]
  defp calculate_dns_risks(dns_result) do
    risks = []

    # Zone transfer vulnerability
    risks =
      if Map.get(dns_result, :zone_transfer_vulnerable, false) do
        [
          %{
            type: :zone_transfer_vulnerable,
            severity: :critical,
            description: "DNS zone transfer (AXFR) is enabled, exposing all DNS records",
            asset: dns_result.domain,
            recommendation: "Restrict zone transfers to authorized secondary nameservers only"
          }
          | risks
        ]
      else
        risks
      end

    # DNSSEC not enabled
    risks =
      if not Map.get(dns_result, :dnssec_enabled, false) do
        [
          %{
            type: :dnssec_not_enabled,
            severity: :medium,
            description: "DNSSEC is not enabled, making DNS vulnerable to spoofing attacks",
            asset: dns_result.domain,
            recommendation: "Enable DNSSEC to protect against DNS cache poisoning"
          }
          | risks
        ]
      else
        risks
      end

    risks
  end

  @spec calculate_port_risks(map()) :: [risk_indicator()]
  defp calculate_port_risks(port_results) do
    # Critical ports that should not be exposed
    critical_ports = %{
      22 => {:high, "SSH", "Restrict SSH access to trusted IPs only"},
      23 => {:critical, "Telnet", "Disable Telnet and use SSH instead"},
      3389 => {:high, "RDP", "Restrict RDP access and use VPN"},
      445 => {:critical, "SMB", "Block SMB from internet access"},
      3306 => {:critical, "MySQL", "Do not expose database to internet"},
      5432 => {:critical, "PostgreSQL", "Do not expose database to internet"},
      6379 => {:critical, "Redis", "Do not expose Redis to internet"},
      27_017 => {:critical, "MongoDB", "Do not expose MongoDB to internet"},
      11_211 => {:critical, "Memcached", "Do not expose Memcached to internet"}
    }

    port_results
    |> Enum.flat_map(fn {target, ports} ->
      ports
      |> Enum.filter(fn p -> p.state == :open and Map.has_key?(critical_ports, p.port) end)
      |> Enum.map(fn port ->
        {severity, service, recommendation} = Map.fetch!(critical_ports, port.port)

        %{
          type: :exposed_critical_service,
          severity: severity,
          description: "Exposed #{service} service on port #{port.port}",
          asset: "#{target}:#{port.port}",
          recommendation: recommendation
        }
      end)
    end)
  end

  @spec calculate_service_risks([service_info()]) :: [risk_indicator()]
  defp calculate_service_risks(services) do
    services
    |> Enum.flat_map(fn svc ->
      risks = []

      # Check for outdated/vulnerable versions
      risks =
        if version_vulnerable?(svc.service, svc.version) do
          [
            %{
              type: :outdated_software,
              severity: :high,
              description: "Potentially outdated #{svc.service} version: #{svc.version}",
              asset: "#{svc.host}:#{svc.port}",
              recommendation: "Update to latest stable version"
            }
            | risks
          ]
        else
          risks
        end

      # Check for missing security headers (for HTTP services)
      risks =
        if svc.service in ["http", "https"] and missing_security_headers?(svc.security_profile) do
          [
            %{
              type: :missing_security_headers,
              severity: :medium,
              description: "Missing security headers on HTTP service",
              asset: "#{svc.host}:#{svc.port}",
              recommendation: "Implement HSTS, CSP, X-Frame-Options headers"
            }
            | risks
          ]
        else
          risks
        end

      risks
    end)
  end

  @spec version_vulnerable?(String.t(), String.t() | nil) :: boolean()
  defp version_vulnerable?(_service, nil), do: false

  defp version_vulnerable?(service, version) do
    vulnerable_patterns = %{
      "nginx" => ~r/^1\.[0-9]\./,
      "apache" => ~r/^2\.[0-2]\./,
      "openssh" => ~r/^[0-6]\./,
      "php" => ~r/^[0-5]\./
    }

    case Map.get(vulnerable_patterns, String.downcase(service)) do
      nil -> false
      pattern -> Regex.match?(pattern, version)
    end
  end

  @spec missing_security_headers?(map()) :: boolean()
  defp missing_security_headers?(security_profile) do
    headers = Map.get(security_profile, :headers, %{})
    required_headers = ["strict-transport-security", "content-security-policy", "x-frame-options"]

    Enum.any?(required_headers, fn h -> not Map.has_key?(headers, h) end)
  end

  # ============================================================================
  # Result Formatting
  # ============================================================================

  @spec format_dns_result(map()) :: dns_discovery()
  defp format_dns_result(dns_result) do
    %{
      a_records: Map.get(dns_result, :a_records, []),
      aaaa_records: Map.get(dns_result, :aaaa_records, []),
      mx_records: Map.get(dns_result, :mx_records, []),
      ns_records: Map.get(dns_result, :ns_records, []),
      txt_records: Map.get(dns_result, :txt_records, []),
      subdomains: Map.get(dns_result, :subdomains, []),
      dnssec_enabled: Map.get(dns_result, :dnssec_enabled, false),
      zone_transfer_vulnerable: Map.get(dns_result, :zone_transfer_vulnerable, false)
    }
  end

  @spec format_port_results(map(), non_neg_integer()) :: port_discovery()
  defp format_port_results(port_results, duration_ms) do
    all_ports =
      port_results
      |> Enum.flat_map(fn {_target, ports} -> ports end)

    %{
      open_ports: Enum.filter(all_ports, fn p -> p.state == :open end),
      filtered_ports:
        Enum.filter(all_ports, fn p -> p.state == :filtered end) |> Enum.map(fn p -> p.port end),
      closed_ports:
        Enum.filter(all_ports, fn p -> p.state == :closed end) |> Enum.map(fn p -> p.port end),
      scan_type: :tcp_connect,
      scan_duration_ms: duration_ms
    }
  end

  # ============================================================================
  # Rate Limiting
  # ============================================================================

  @spec init_rate_limiter(non_neg_integer()) :: map()
  defp init_rate_limiter(rate_limit) do
    %{
      rate_limit: rate_limit,
      last_scan: System.monotonic_time(:millisecond),
      interval_ms: div(1000, max(rate_limit, 1))
    }
  end

  @spec apply_rate_limit(map()) :: :ok
  defp apply_rate_limit(rate_limiter) do
    elapsed = System.monotonic_time(:millisecond) - rate_limiter.last_scan

    if elapsed < rate_limiter.interval_ms do
      # ARCHER SUPREME FIX: Use receive/after instead of blocking Process.sleep
      # This allows message handling during the wait period (OTP compliance)
      wait_time = rate_limiter.interval_ms - elapsed

      receive do
      after
        wait_time -> :ok
      end
    end

    :ok
  end

  @spec rate_limit_applied?(keyword(), map()) :: boolean()
  defp rate_limit_applied?(opts, state) do
    rate_limit = Keyword.get(opts, :rate_limit, @default_rate_limit)
    rate_limit < state.rate_limiter.rate_limit
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_discovery_start(String.t(), keyword()) :: :ok
  defp emit_discovery_start(domain, opts) do
    :telemetry.execute(
      [:prismatic_perimeter, :network_pipeline, :discovery, :start],
      %{system_time: System.system_time()},
      %{domain: domain, depth: Keyword.get(opts, :depth, :standard)}
    )
  end

  @spec emit_discovery_complete(String.t(), non_neg_integer(), discovery_result()) :: :ok
  defp emit_discovery_complete(domain, duration_ms, result) do
    :telemetry.execute(
      [:prismatic_perimeter, :network_pipeline, :discovery, :stop],
      %{
        duration: duration_ms,
        services_found: length(result.services),
        risk_indicators: length(result.risk_indicators)
      },
      %{domain: domain, status: :success}
    )
  end

  @spec emit_discovery_error(String.t(), non_neg_integer(), term()) :: :ok
  defp emit_discovery_error(domain, duration_ms, reason) do
    :telemetry.execute(
      [:prismatic_perimeter, :network_pipeline, :discovery, :stop],
      %{duration: duration_ms, services_found: 0, risk_indicators: 0},
      %{domain: domain, status: :error, error: reason}
    )
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  @spec discovery_timeout(keyword()) :: non_neg_integer()
  defp discovery_timeout(opts) do
    Keyword.get(opts, :timeout, @default_timeout) + 10_000
  end

  @spec determine_sources(keyword()) :: [atom()]
  defp determine_sources(opts) do
    sources = [:dns, :port_scan]

    sources =
      if Keyword.get(opts, :include_fingerprinting, true) do
        sources ++ [:service_fingerprint]
      else
        sources
      end

    sources
  end

  @spec update_stats(map(), :success | :failure, discovery_result() | nil) :: map()
  defp update_stats(stats, :success, result) do
    %{
      stats
      | total_discoveries: stats.total_discoveries + 1,
        successful_discoveries: stats.successful_discoveries + 1,
        total_ports_scanned: stats.total_ports_scanned + count_scanned_ports(result),
        total_services_identified: stats.total_services_identified + length(result.services)
    }
  end

  defp update_stats(stats, :failure, _result) do
    %{
      stats
      | total_discoveries: stats.total_discoveries + 1,
        failed_discoveries: stats.failed_discoveries + 1
    }
  end

  @spec count_scanned_ports(discovery_result()) :: non_neg_integer()
  defp count_scanned_ports(result) do
    result.ports.open_ports
    |> length()
  end

  @spec uptime_seconds(DateTime.t()) :: non_neg_integer()
  defp uptime_seconds(started_at) do
    DateTime.diff(DateTime.utc_now(), started_at, :second)
  end
end
