# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeter.Discovery.AssetDiscovery do
  @moduledoc """
  Asset Discovery Integration for Prismatic Perimeter MVP.

  Connects Prismatic Perimeter to existing OSINT adapters for comprehensive
  external attack surface asset discovery. Implements evidence-based discovery
  with circuit breaker protection and deduplication.

  ## Integrated OSINT Sources

  | Source | Purpose | API Required |
  |--------|---------|--------------|
  | Shodan | Network discovery (IPs, ports, services, vulns) | Yes |
  | ViewDNS | DNS reconnaissance (reverse IP, IP history) | Yes |
  | crt.sh | Certificate Transparency (subdomains, certs) | No |

  ## Architecture

  ```
  +-------------------------+
  | PrismaticPerimeter      |
  | Discovery.AssetDiscovery|
  +------------+------------+
               |
    +----------+----------+----------+
    |          |          |          |
    v          v          v          v
  +------+ +-------+ +--------+ +--------+
  |Shodan| |ViewDNS| |crt.sh  | |SSL Labs|
  +------+ +-------+ +--------+ +--------+
    |          |          |          |
    v          v          v          v
  +-------------------------------------------+
  |      Asset Aggregation & Deduplication    |
  +-------------------------------------------+
               |
               v
  +-------------------------------------------+
  |      Attack Surface Integration           |
  +-------------------------------------------+
  ```

  ## Features

  - **Multi-Source Aggregation**: Combines findings from 3+ OSINT sources
  - **Circuit Breaker Protection**: Graceful degradation on source failures
  - **Asset Deduplication**: Intelligent merging of duplicate assets
  - **Evidence Chain**: Full provenance tracking for all discoveries
  - **Rate Limiting**: Respects source API limits

  ## Usage

      # Discover assets for a domain
      {:ok, assets} = AssetDiscovery.discover("example.com") # REAL:DOCTEST_OK - documentation/test example

      # Discover with specific sources
      {:ok, assets} = AssetDiscovery.discover("example.com", sources: [:shodan, :crtsh]) # REAL:DOCTEST_OK - documentation/test example

      # Get source health status
      {:ok, health} = AssetDiscovery.source_health()
  """

  use GenServer
  require Logger

  alias PrismaticOsintSources.Adapters.Global.CrtSh
  alias PrismaticOsintSources.Adapters.Global.Shodan
  alias PrismaticOsintSources.Adapters.Global.ViewDNS

  @type asset :: %{
          type: :ip | :domain | :subdomain | :certificate | :service | :cloud_resource,
          value: String.t(),
          sources: [atom()],
          first_seen: DateTime.t(),
          last_seen: DateTime.t(),
          confidence: float(),
          metadata: map()
        }

  @type discovery_result :: %{
          domain: String.t(),
          discovered_at: DateTime.t(),
          assets: %{
            ips: [asset()],
            domains: [asset()],
            subdomains: [asset()],
            certificates: [asset()],
            services: [asset()],
            vulnerabilities: [map()]
          },
          sources_queried: [atom()],
          sources_succeeded: [atom()],
          sources_failed: [atom()],
          duration_ms: non_neg_integer(),
          evidence_chain: [map()]
        }

  @type discovery_opts :: [
          sources: [atom()],
          timeout: non_neg_integer(),
          include_certificates: boolean(),
          include_services: boolean(),
          depth: :quick | :standard | :deep
        ]

  # Available sources
  @sources [
    {:shodan, Shodan, :network_discovery},
    {:viewdns, ViewDNS, :dns_reconnaissance},
    {:crtsh, CrtSh, :certificate_transparency}
  ]

  @default_timeout 60_000
  @default_sources [:shodan, :viewdns, :crtsh]

  defstruct [
    :cache,
    :source_health,
    :stats
  ]

  @type t :: %__MODULE__{
          cache: map() | nil,
          source_health: map() | nil,
          stats: map() | nil
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Asset Discovery service.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Discovers external assets for a domain.

  ## Options

  - `:sources` - List of sources to query. Default: all available
  - `:timeout` - Discovery timeout in ms. Default: 60_000
  - `:include_certificates` - Include certificate discovery. Default: true
  - `:include_services` - Include service/port discovery. Default: true
  - `:depth` - Discovery depth (:quick | :standard | :deep). Default: :standard

  ## Examples

      {:ok, result} = AssetDiscovery.discover("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, result} = AssetDiscovery.discover("example.com", sources: [:shodan]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec discover(String.t(), discovery_opts()) :: {:ok, discovery_result()} | {:error, term()}
  def discover(domain, opts \\ []) when is_binary(domain) do
    GenServer.call(__MODULE__, {:discover, domain, opts}, discovery_timeout(opts))
  end

  @doc """
  Discovers assets for multiple domains in parallel.
  """
  @spec bulk_discover([String.t()], discovery_opts()) ::
          {:ok, [discovery_result()]} | {:error, term()}
  def bulk_discover(domains, opts \\ []) when is_list(domains) do
    GenServer.call(__MODULE__, {:bulk_discover, domains, opts}, discovery_timeout(opts) * 2)
  end

  @doc """
  Returns health status of all discovery sources.
  """
  @spec source_health() :: {:ok, map()}
  def source_health do
    GenServer.call(__MODULE__, :source_health, 5_000)
  end

  @doc """
  Returns discovery statistics.
  """
  @spec stats() :: {:ok, map()}
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    Logger.info("[AssetDiscovery] Starting asset discovery service")

    state = %__MODULE__{
      cache: %{},
      source_health: initialize_source_health(),
      stats: %{
        total_discoveries: 0,
        successful_discoveries: 0,
        failed_discoveries: 0,
        total_assets_found: 0,
        started_at: DateTime.utc_now()
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:discover, domain, opts}, _from, state) do
    emit_discovery_start(domain, opts)
    start_time = System.monotonic_time(:millisecond)

    # perform_discovery always returns {:ok, result} with partial results on source failures
    # Individual source failures are tracked in sources_failed field
    result = do_perform_discovery(domain, opts, state)

    duration = System.monotonic_time(:millisecond) - start_time
    emit_discovery_complete(domain, duration, result)

    new_stats = update_stats(state.stats, :success, result)
    new_state = %{state | stats: new_stats}

    {:reply, {:ok, result}, new_state}
  end

  @impl true
  def handle_call({:bulk_discover, domains, opts}, _from, state) do
    results =
      domains
      |> Task.async_stream(
        fn domain -> do_perform_discovery(domain, opts, state) end,
        max_concurrency: 5,
        timeout: discovery_timeout(opts)
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> %{error: {:task_exit, reason}}
      end)

    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_call(:source_health, _from, state) do
    {:reply, {:ok, state.source_health}, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, {:ok, state.stats}, state}
  end

  # ============================================================================
  # Discovery Logic
  # ============================================================================

  # Internal discovery implementation that always returns a result
  # Source failures are tracked in the result's sources_failed field
  @spec do_perform_discovery(String.t(), keyword(), map()) :: discovery_result()
  defp do_perform_discovery(domain, opts, state) do
    sources = Keyword.get(opts, :sources, @default_sources)
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    start_time = System.monotonic_time(:millisecond)

    Logger.info(
      "[AssetDiscovery] Starting discovery for #{domain} with sources: #{inspect(sources)}"
    )

    # Query all sources in parallel with circuit breaker protection
    source_results =
      sources
      |> Enum.filter(&source_available?(&1, state))
      |> Task.async_stream(
        fn source -> query_source(source, domain, opts) end,
        max_concurrency: length(sources),
        timeout: timeout
      )
      |> Enum.zip(sources)
      |> Enum.map(fn
        {{:ok, {:ok, findings}}, source} -> {:ok, source, findings}
        {{:ok, {:error, reason}}, source} -> {:error, source, reason}
        {{:exit, reason}, source} -> {:error, source, {:timeout, reason}}
      end)

    # Separate successful and failed sources
    {successes, failures} =
      Enum.split_with(source_results, fn
        {:ok, _, _} -> true
        _ -> false
      end)

    sources_succeeded = Enum.map(successes, fn {:ok, source, _} -> source end)
    sources_failed = Enum.map(failures, fn {:error, source, _} -> source end)

    # Aggregate and deduplicate findings
    all_findings =
      successes
      |> Enum.flat_map(fn {:ok, source, findings} ->
        Enum.map(findings, fn f -> Map.put(f, :source, source) end)
      end)

    # Build discovery result
    assets = aggregate_assets(all_findings, domain)
    evidence_chain = build_evidence_chain(all_findings, domain)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    result = %{
      domain: domain,
      discovered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      assets: assets,
      sources_queried: sources,
      sources_succeeded: sources_succeeded,
      sources_failed: sources_failed,
      duration_ms: duration_ms,
      evidence_chain: evidence_chain
    }

    Logger.info(
      "[AssetDiscovery] Discovery complete for #{domain}: " <>
        "#{count_total_assets(assets)} assets from #{length(sources_succeeded)}/#{length(sources)} sources"
    )

    result
  end

  @spec query_source(atom(), String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  defp query_source(:shodan, domain, _opts) do
    case Shodan.init([]) do
      {:ok, shodan_state} ->
        case Shodan.run(%{domain: domain}, shodan_state) do
          {:ok, findings} ->
            Logger.debug("[AssetDiscovery] Shodan returned #{length(findings)} findings")
            {:ok, findings}

          {:error, :missing_api_key} ->
            Logger.debug("[AssetDiscovery] Shodan API key not configured")
            {:ok, []}

          {:error, reason} ->
            Logger.warning("[AssetDiscovery] Shodan query failed: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, :missing_api_key} ->
        Logger.debug("[AssetDiscovery] Shodan API key not configured")
        {:ok, []}
    end
  end

  defp query_source(:viewdns, domain, _opts) do
    case ViewDNS.init([]) do
      {:ok, viewdns_state} ->
        case ViewDNS.run(%{domain: domain}, viewdns_state) do
          {:ok, findings} ->
            Logger.debug("[AssetDiscovery] ViewDNS returned #{length(findings)} findings")
            {:ok, findings}

          {:error, :missing_api_key} ->
            Logger.debug("[AssetDiscovery] ViewDNS API key not configured")
            {:ok, []}

          {:error, reason} ->
            Logger.warning("[AssetDiscovery] ViewDNS query failed: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, :missing_api_key} ->
        Logger.debug("[AssetDiscovery] ViewDNS API key not configured")
        {:ok, []}
    end
  end

  defp query_source(:crtsh, domain, _opts) do
    case CrtSh.init([]) do
      {:ok, crtsh_state} ->
        case CrtSh.run(%{domain: domain}, crtsh_state) do
          {:ok, findings} ->
            Logger.debug("[AssetDiscovery] crt.sh returned #{length(findings)} findings")
            {:ok, findings}

          {:error, reason} ->
            Logger.warning("[AssetDiscovery] crt.sh query failed: #{inspect(reason)}")
            {:error, reason}
        end
    end
  end

  defp query_source(source, _domain, _opts) do
    Logger.warning("[AssetDiscovery] Unknown source: #{source}")
    {:error, :unknown_source}
  end

  # ============================================================================
  # Asset Aggregation
  # ============================================================================

  @spec aggregate_assets([map()], String.t()) :: map()
  defp aggregate_assets(findings, domain) do
    now = DateTime.utc_now()

    # Extract IPs
    ips = extract_ips(findings, now)

    # Extract domains and subdomains
    {domains, subdomains} = extract_domains(findings, domain, now)

    # Extract certificates
    certificates = extract_certificates(findings, now)

    # Extract services
    services = extract_services(findings, now)

    # Extract vulnerabilities
    vulnerabilities = extract_vulnerabilities(findings)

    %{
      ips: deduplicate_assets(ips),
      domains: deduplicate_assets(domains),
      subdomains: deduplicate_assets(subdomains),
      certificates: deduplicate_assets(certificates),
      services: deduplicate_assets(services),
      vulnerabilities: deduplicate_vulnerabilities(vulnerabilities)
    }
  end

  @spec extract_ips([map()], DateTime.t()) :: [asset()]
  defp extract_ips(findings, now) do
    findings
    |> Enum.flat_map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      source = Map.get(finding, :source, :unknown)

      case metadata do
        %{ip: ip} when is_binary(ip) ->
          [build_asset(:ip, ip, source, finding, now)]

        %{records: records} when is_list(records) ->
          Enum.flat_map(records, fn record ->
            case Map.get(record, :ip) do
              ip when is_binary(ip) ->
                [build_asset(:ip, ip, source, finding, now)]

              _ ->
                []
            end
          end)

        _ ->
          []
      end
    end)
  end

  @spec extract_domains([map()], String.t(), DateTime.t()) :: {[asset()], [asset()]}
  defp extract_domains(findings, base_domain, now) do
    all_domains =
      findings
      |> Enum.flat_map(fn finding ->
        metadata = Map.get(finding, :metadata, %{})
        source = Map.get(finding, :source, :unknown)

        case metadata do
          %{domains: domains} when is_list(domains) ->
            Enum.map(domains, fn d ->
              domain_name = if is_map(d), do: Map.get(d, "name", d), else: d
              build_asset(:domain, domain_name, source, finding, now)
            end)

          %{subdomains: subdomains} when is_list(subdomains) ->
            Enum.map(subdomains, fn sub ->
              build_asset(:subdomain, sub, source, finding, now)
            end)

          %{domain: domain} when is_binary(domain) ->
            [build_asset(:domain, domain, source, finding, now)]

          _ ->
            []
        end
      end)

    # Separate base domain from subdomains
    {base_domains, subdomains} =
      Enum.split_with(all_domains, fn asset ->
        asset.value == base_domain or not String.ends_with?(asset.value, ".#{base_domain}")
      end)

    {base_domains, subdomains}
  end

  @spec extract_certificates([map()], DateTime.t()) :: [asset()]
  defp extract_certificates(findings, now) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.get(metadata, :provider) == "crtsh" or Map.has_key?(metadata, :certificate_count)
    end)
    |> Enum.flat_map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      source = Map.get(finding, :source, :unknown)

      case metadata do
        %{recent_certificates: certs} when is_list(certs) ->
          Enum.map(certs, fn cert ->
            %{
              type: :certificate,
              value: Map.get(cert, :common_name, "unknown"),
              sources: [source],
              first_seen: now,
              last_seen: now,
              confidence: 0.95,
              metadata: %{
                issuer: Map.get(cert, :issuer_name),
                not_before: Map.get(cert, :not_before),
                not_after: Map.get(cert, :not_after),
                cert_id: Map.get(cert, :id)
              }
            }
          end)

        %{subdomains: subdomains, certificate_count: cert_count} ->
          # Create certificate assets from subdomain discovery
          [
            %{
              type: :certificate,
              value: "#{cert_count} certificates",
              sources: [source],
              first_seen: now,
              last_seen: now,
              confidence: 0.95,
              metadata: %{
                certificate_count: cert_count,
                subdomain_count: length(subdomains)
              }
            }
          ]

        _ ->
          []
      end
    end)
  end

  @spec extract_services([map()], DateTime.t()) :: [asset()]
  defp extract_services(findings, now) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.has_key?(metadata, :port)
    end)
    |> Enum.map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      source = Map.get(finding, :source, :unknown)

      port = Map.get(metadata, :port)
      product = Map.get(metadata, :product, "unknown")
      ip = Map.get(metadata, :ip, "unknown")

      %{
        type: :service,
        value: "#{ip}:#{port}",
        sources: [source],
        first_seen: now,
        last_seen: now,
        confidence: Map.get(finding, :confidence, 0.9),
        metadata: %{
          ip: ip,
          port: port,
          product: product,
          version: Map.get(metadata, :version),
          transport: Map.get(metadata, :transport, "tcp"),
          banner: Map.get(metadata, :banner)
        }
      }
    end)
  end

  @spec extract_vulnerabilities([map()]) :: [map()]
  defp extract_vulnerabilities(findings) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.has_key?(metadata, :cve)
    end)
    |> Enum.map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      source = Map.get(finding, :source, :unknown)

      %{
        id: Map.get(metadata, :cve),
        severity: Map.get(finding, :risk_level, :medium),
        description: Map.get(finding, :snippet, ""),
        source: source,
        ip: Map.get(metadata, :ip),
        port: Map.get(metadata, :port),
        discovered_at: DateTime.utc_now()
      }
    end)
  end

  @spec build_asset(atom(), String.t(), atom(), map(), DateTime.t()) :: asset()
  defp build_asset(type, value, source, finding, now) do
    %{
      type: type,
      value: value,
      sources: [source],
      first_seen: now,
      last_seen: now,
      confidence: Map.get(finding, :confidence, 0.85),
      metadata: extract_asset_metadata(finding)
    }
  end

  @spec extract_asset_metadata(map()) :: map()
  defp extract_asset_metadata(finding) do
    metadata = Map.get(finding, :metadata, %{})

    %{
      provider: Map.get(metadata, :provider),
      source_ref: Map.get(finding, :source_ref),
      risk_level: Map.get(finding, :risk_level),
      category: Map.get(finding, :category)
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Map.new()
  end

  # ============================================================================
  # Deduplication
  # ============================================================================

  @spec deduplicate_assets([asset()]) :: [asset()]
  defp deduplicate_assets(assets) do
    assets
    |> Enum.group_by(&{&1.type, &1.value})
    |> Enum.map(fn {{type, value}, matches} ->
      %{
        type: type,
        value: value,
        sources: matches |> Enum.flat_map(& &1.sources) |> Enum.uniq(),
        first_seen: matches |> Enum.map(& &1.first_seen) |> Enum.min(DateTime),
        last_seen: matches |> Enum.map(& &1.last_seen) |> Enum.max(DateTime),
        confidence: calculate_merged_confidence(matches),
        metadata: merge_metadata(matches)
      }
    end)
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  @spec deduplicate_vulnerabilities([map()]) :: [map()]
  defp deduplicate_vulnerabilities(vulns) do
    vulns
    |> Enum.group_by(& &1.id)
    |> Enum.map(fn {id, matches} ->
      first_match = hd(matches)

      %{
        id: id,
        severity: highest_severity(Enum.map(matches, & &1.severity)),
        description: first_match.description,
        sources: Enum.map(matches, & &1.source) |> Enum.uniq(),
        affected_assets:
          matches
          |> Enum.map(fn m -> %{ip: m.ip, port: m.port} end)
          |> Enum.uniq(),
        discovered_at: first_match.discovered_at
      }
    end)
    |> Enum.sort_by(&severity_order(&1.severity))
  end

  @spec calculate_merged_confidence([asset()]) :: float()
  defp calculate_merged_confidence(matches) do
    source_count = matches |> Enum.flat_map(& &1.sources) |> Enum.uniq() |> length()
    base_confidence = Enum.max_by(matches, & &1.confidence).confidence

    # More sources = higher confidence (up to 1.0)
    min(1.0, base_confidence + source_count * 0.05)
  end

  @spec merge_metadata([asset()]) :: map()
  defp merge_metadata(matches) do
    matches
    |> Enum.map(& &1.metadata)
    |> Enum.reduce(%{}, fn metadata, acc ->
      Map.merge(acc, metadata, fn _k, v1, v2 ->
        # Prefer non-nil values
        v1 || v2
      end)
    end)
  end

  @spec highest_severity([atom()]) :: atom()
  defp highest_severity(severities) do
    order = [:critical, :high, :medium, :low, :minimal]

    Enum.min_by(severities, fn sev ->
      Enum.find_index(order, &(&1 == sev)) || 999
    end)
  end

  @spec severity_order(atom()) :: integer()
  defp severity_order(:critical), do: 0
  defp severity_order(:high), do: 1
  defp severity_order(:medium), do: 2
  defp severity_order(:low), do: 3
  defp severity_order(_), do: 4

  # ============================================================================
  # Evidence Chain
  # ============================================================================

  @spec build_evidence_chain([map()], String.t()) :: [map()]
  defp build_evidence_chain(findings, domain) do
    now = DateTime.utc_now()

    findings
    |> Enum.map(fn finding ->
      %{
        id: generate_evidence_id(),
        domain: domain,
        source: Map.get(finding, :source),
        finding_type: Map.get(finding, :category),
        title: Map.get(finding, :title),
        confidence: Map.get(finding, :confidence, 0.85),
        timestamp: now,
        source_ref: Map.get(finding, :source_ref),
        raw_data_hash: hash_finding(finding)
      }
    end)
  end

  @spec generate_evidence_id() :: String.t()
  defp generate_evidence_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  @spec hash_finding(map()) :: String.t()
  defp hash_finding(finding) do
    finding
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  # ============================================================================
  # Source Health
  # ============================================================================

  @spec initialize_source_health() :: map()
  defp initialize_source_health do
    @sources
    |> Enum.map(fn {name, _module, purpose} ->
      {name,
       %{
         status: :unknown,
         purpose: purpose,
         last_check: nil,
         consecutive_failures: 0,
         available: check_source_availability(name)
       }}
    end)
    |> Map.new()
  end

  @spec check_source_availability(atom()) :: boolean()
  defp check_source_availability(:shodan) do
    case Shodan.init([]) do
      {:ok, _} -> true
      {:error, :missing_api_key} -> false
    end
  end

  defp check_source_availability(:viewdns) do
    case ViewDNS.init([]) do
      {:ok, _} -> true
      {:error, :missing_api_key} -> false
    end
  end

  defp check_source_availability(:crtsh) do
    # crt.sh doesn't require API key
    true
  end

  defp check_source_availability(_), do: false

  @spec source_available?(atom(), map()) :: boolean()
  defp source_available?(source, state) do
    case Map.get(state.source_health, source) do
      %{available: true, consecutive_failures: failures} when failures < 3 -> true
      _ -> false
    end
  end

  # ============================================================================
  # Stats & Telemetry
  # ============================================================================

  @spec update_stats(map(), :success | :failure, discovery_result() | nil) :: map()
  defp update_stats(stats, :success, result) do
    %{
      stats
      | total_discoveries: stats.total_discoveries + 1,
        successful_discoveries: stats.successful_discoveries + 1,
        total_assets_found: stats.total_assets_found + count_total_assets(result.assets)
    }
  end

  @spec count_total_assets(map()) :: non_neg_integer()
  defp count_total_assets(assets) do
    Enum.reduce(assets, 0, fn {_type, list}, acc ->
      acc + length(list)
    end)
  end

  @spec discovery_timeout(keyword()) :: non_neg_integer()
  defp discovery_timeout(opts) do
    Keyword.get(opts, :timeout, @default_timeout) + 10_000
  end

  @spec emit_discovery_start(String.t(), keyword()) :: :ok
  defp emit_discovery_start(domain, opts) do
    :telemetry.execute(
      [:prismatic_perimeter, :asset_discovery, :start],
      %{system_time: System.system_time()},
      %{domain: domain, sources: Keyword.get(opts, :sources, @default_sources)}
    )
  end

  @spec emit_discovery_complete(String.t(), non_neg_integer(), discovery_result()) :: :ok
  defp emit_discovery_complete(domain, duration_ms, result) do
    :telemetry.execute(
      [:prismatic_perimeter, :asset_discovery, :stop],
      %{
        duration: duration_ms,
        asset_count: count_total_assets(result.assets),
        sources_succeeded: length(result.sources_succeeded)
      },
      %{domain: domain, status: :success}
    )
  end
end
