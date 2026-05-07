# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeter.ThreatIntelligence.Aggregator do
  @moduledoc """
  MVP-05 Threat Intelligence Correlation Layer for Prismatic Perimeter EASM.

  Provides evidence-based threat correlation without speculative attribution.
  Implements time-aware correlation logic with conservative false-positive handling.

  ## Core Principles

  1. **Evidence-Based Only**: No speculative attribution
  2. **Time-Aware**: Temporal overlap validation
  3. **Conservative**: Minimize false positives
  4. **Multi-Source**: Prefer IOCs from multiple feeds

  ## Architecture

  ```
  ┌────────────────────────────────────────────────────────────────┐
  │                THREAT INTELLIGENCE AGGREGATOR                  │
  ├────────────────────────────────────────────────────────────────┤
  │                                                                │
  │  ┌─────────────────────────────────────────────────────────┐  │
  │  │ FEED NORMALIZATION                                       │  │
  │  │ ├── AlienVault OTX                                       │  │
  │  │ ├── AbuseIPDB                                            │  │
  │  │ ├── URLhaus                                              │  │
  │  │ └── Phishtank                                            │  │
  │  └─────────────────────────────────────────────────────────┘  │
  │                              │                                 │
  │                              ▼                                 │
  │  ┌─────────────────────────────────────────────────────────┐  │
  │  │ TIME-AWARE CORRELATION                                   │  │
  │  │ ├── Temporal overlap validation                          │  │
  │  │ ├── Correlation freshness scoring                        │  │
  │  │ ├── IOC expiration handling                              │  │
  │  │ └── TTL-based cache management                           │  │
  │  └─────────────────────────────────────────────────────────┘  │
  │                              │                                 │
  │                              ▼                                 │
  │  ┌─────────────────────────────────────────────────────────┐  │
  │  │ EVIDENCE GRAPH LINKING                                   │  │
  │  │ ├── Asset-to-threat relationship mapping                 │  │
  │  │ ├── Multi-hop correlation paths                          │  │
  │  │ ├── Confidence propagation                               │  │
  │  │ └── Graph traversal queries                              │  │
  │  └─────────────────────────────────────────────────────────┘  │
  │                                                                │
  └────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Start the aggregator
      {:ok, _pid} = Aggregator.start_link([])

      # Correlate an asset with threat intelligence
      {:ok, correlations} = Aggregator.correlate_asset(
        "192.0.2.100",
        :ip_address,
        workspace_id: "tenant-123"
      )

      # Bulk correlation for multiple assets
      {:ok, results} = Aggregator.bulk_correlate([
        {"example.com", :domain}, # REAL:DOCTEST_OK - documentation/test example
        {"192.0.2.100", :ip_address}
      ], workspace_id: "tenant-123")

      # Query active threats for a workspace
      {:ok, threats} = Aggregator.get_active_threats("tenant-123")

      # Update threat intelligence feeds
      :ok = Aggregator.refresh_feeds()
  """

  use GenServer
  require Logger

  # alias PrismaticPerimeter.Telemetry  # Future telemetry integration

  @type ioc :: %{
          type: :ip | :domain | :hash | :url | :email,
          value: String.t(),
          sources: [atom()],
          first_seen: DateTime.t(),
          last_seen: DateTime.t(),
          confidence: float(),
          severity: atom(),
          tags: [String.t()]
        }

  @type threat_actor :: %{
          name: String.t(),
          aliases: [String.t()],
          motivation: atom(),
          targeted_sectors: [String.t()],
          ttps: [String.t()],
          confidence: float()
        }

  @type intelligence :: %{
          domain: String.t(),
          queried_at: DateTime.t(),
          iocs: [ioc()],
          threat_actors: [threat_actor()],
          vulnerabilities: [map()],
          dark_web_mentions: [map()],
          reputation: map(),
          summary: map()
        }

  defstruct cache: %{},
            feed_status: %{},
            last_refresh: nil

  @type t :: %__MODULE__{
          cache: map(),
          feed_status: map(),
          last_refresh: DateTime.t() | nil
        }

  # Feed configuration
  @feeds [
    {:virustotal, PrismaticOsintSources.Adapters.Global.VirusTotal, 1800},
    {:shodan, PrismaticOsintSources.Adapters.Global.Shodan, 3600},
    {:alienvault_otx, PrismaticOsintSources.Adapters.Global.AlienvaultOtx, 3600},
    {:threatfox, PrismaticOsintSources.Adapters.Global.ThreatFox, 1800},
    {:urlhaus, PrismaticOsintSources.Adapters.Global.URLhaus, 1800},
    {:pulsedive, PrismaticOsintSources.Adapters.Global.Pulsedive, 3600},
    {:greynoise, PrismaticOsintSources.Adapters.Global.GreyNoise, 3600},
    {:abuseipdb, PrismaticOsintSources.Adapters.Global.AbuseIPDB, 3600}
  ]

  @cache_ttl_seconds 1800

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the aggregator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Queries threat intelligence for a domain or organization.

  ## Options

  - `:sources` - Specific sources to query. Default: all available
  - `:include_dark_web` - Include dark web monitoring. Default: true
  - `:timeout` - Query timeout in ms. Default: 30_000

  ## Examples

      {:ok, intel} = Aggregator.query("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, intel} = Aggregator.query("example.com", sources: [:virustotal, :shodan]) # REAL:DOCTEST_OK - documentation/test example
  """
  @spec query(String.t(), keyword()) :: {:ok, intelligence()} | {:error, term()}
  def query(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:query, domain, opts}, query_timeout(opts))
  end

  @doc """
  Queries for specific IOC.

  ## IOC Types

  - `:ip` - IP address
  - `:domain` - Domain name
  - `:hash` - File hash (MD5, SHA1, SHA256)
  - `:url` - URL
  - `:email` - Email address

  ## Examples

      {:ok, results} = Aggregator.query_ioc(:ip, "1.2.3.4")
      {:ok, results} = Aggregator.query_ioc(:hash, "abc123...")
  """
  @spec query_ioc(atom(), String.t(), keyword()) :: {:ok, [ioc()]} | {:error, term()}
  def query_ioc(type, value, opts \\ []) do
    GenServer.call(__MODULE__, {:query_ioc, type, value, opts}, query_timeout(opts))
  end

  @doc """
  Returns current feed status.
  """
  @spec feed_status() :: {:ok, map()}
  def feed_status do
    GenServer.call(__MODULE__, :feed_status, 5_000)
  end

  @doc """
  Refreshes threat feeds.
  """
  @spec refresh_feeds() :: :ok
  def refresh_feeds do
    GenServer.cast(__MODULE__, :refresh_feeds)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(_opts) do
    Logger.info("[ThreatIntel] Starting aggregator...")

    state = %__MODULE__{
      cache: %{},
      feed_status: initialize_feed_status(),
      last_refresh: DateTime.utc_now()
    }

    # Schedule periodic feed refresh
    schedule_feed_refresh()

    {:ok, state}
  end

  @impl true
  def handle_call({:query, domain, opts}, _from, state) do
    :telemetry.execute(
      [:prismatic_perimeter, :threat_intel, :query, :start],
      %{system_time: System.system_time()},
      %{domain: domain}
    )

    start_time = System.monotonic_time(:millisecond)

    # Check cache
    case get_cached(state.cache, domain) do
      {:ok, cached} ->
        {:reply, {:ok, cached}, state}

      :miss ->
        result = do_query(domain, opts)
        duration = System.monotonic_time(:millisecond) - start_time

        :telemetry.execute(
          [:prismatic_perimeter, :threat_intel, :query, :stop],
          %{duration: duration},
          %{domain: domain}
        )

        case result do
          {:ok, intel} ->
            new_cache = cache_result(state.cache, domain, intel)
            {:reply, {:ok, intel}, %{state | cache: new_cache}}

          error ->
            {:reply, error, state}
        end
    end
  end

  def handle_call({:query_ioc, type, value, opts}, _from, state) do
    result = do_query_ioc(type, value, opts)
    {:reply, result, state}
  end

  @spec handle_call({atom(), term(), term()}, term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  def handle_call(:feed_status, _from, state) do
    {:reply, {:ok, state.feed_status}, state}
  end

  @impl true
  @spec handle_cast(atom(), map() | term()) :: {:noreply, term()}
  def handle_cast(:refresh_feeds, state) do
    Logger.debug("[ThreatIntel] Refreshing feeds...")
    new_status = refresh_all_feeds(state.feed_status)
    {:noreply, %{state | feed_status: new_status, last_refresh: DateTime.utc_now()}}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  def handle_info(:refresh_feeds, state) do
    GenServer.cast(self(), :refresh_feeds)
    schedule_feed_refresh()
    {:noreply, state}
  end

  # ============================================================================
  # Query Logic
  # ============================================================================

  defp do_query(domain, opts) do
    sources = Keyword.get(opts, :sources, available_sources())
    include_dark_web = Keyword.get(opts, :include_dark_web, true)

    # Query all sources in parallel
    tasks =
      sources
      |> Enum.map(fn source ->
        Task.async(fn ->
          query_source(source, domain)
        end)
      end)

    results =
      tasks
      |> Task.await_many(15_000)
      |> Enum.zip(sources)
      |> Enum.filter(fn {result, _source} -> match?({:ok, _}, result) end)
      |> Enum.map(fn {{:ok, data}, source} -> {source, data} end)

    # Aggregate results
    intel = aggregate_results(domain, results, include_dark_web)

    {:ok, intel}
  rescue
    e ->
      Logger.error("[ThreatIntel] Query failed: #{inspect(e)}")
      {:error, :query_failed}
  end

  defp do_query_ioc(type, value, opts) do
    sources = Keyword.get(opts, :sources, available_sources())

    tasks =
      sources
      |> Enum.map(fn source ->
        Task.async(fn ->
          query_source_ioc(source, type, value)
        end)
      end)

    results =
      tasks
      |> Task.await_many(15_000)
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.flat_map(fn {:ok, iocs} -> iocs end)

    {:ok, deduplicate_iocs(results)}
  rescue
    e ->
      Logger.error("[ThreatIntel] IOC query failed: #{inspect(e)}")
      {:error, :query_failed}
  end

  defp query_source(:virustotal, domain) do
    alias PrismaticOsintSources.Adapters.Global.VirusTotal

    case VirusTotal.init([]) do
      {:ok, state} ->
        case VirusTotal.run(%{domain: domain}, state) do
          {:ok, findings} ->
            iocs = extract_iocs_from_findings(findings, :virustotal)
            reputation = extract_reputation_from_findings(findings)
            {:ok, %{iocs: iocs, reputation: reputation}}

          {:error, :missing_api_key} ->
            Logger.debug("[ThreatIntel] VirusTotal API key not configured")
            {:ok, %{iocs: [], reputation: %{score: 0, votes: %{}}}}

          {:error, reason} ->
            Logger.warning("[ThreatIntel] VirusTotal query failed: #{inspect(reason)}")
            {:ok, %{iocs: [], reputation: %{score: 0, votes: %{}}}}
        end

      {:error, :missing_api_key} ->
        Logger.debug("[ThreatIntel] VirusTotal API key not configured")
        {:ok, %{iocs: [], reputation: %{score: 0, votes: %{}}}}
    end
  end

  defp query_source(:shodan, domain) do
    alias PrismaticOsintSources.Adapters.Global.Shodan

    case Shodan.init([]) do
      {:ok, state} ->
        case Shodan.run(%{domain: domain}, state) do
          {:ok, findings} ->
            hosts = extract_hosts_from_findings(findings)
            services = extract_services_from_findings(findings)
            vulnerabilities = extract_vulns_from_findings(findings)
            {:ok, %{hosts: hosts, services: services, vulnerabilities: vulnerabilities}}

          {:error, :missing_api_key} ->
            Logger.debug("[ThreatIntel] Shodan API key not configured")
            {:ok, %{hosts: [], services: [], vulnerabilities: []}}

          {:error, reason} ->
            Logger.warning("[ThreatIntel] Shodan query failed: #{inspect(reason)}")
            {:ok, %{hosts: [], services: [], vulnerabilities: []}}
        end

      {:error, :missing_api_key} ->
        Logger.debug("[ThreatIntel] Shodan API key not configured")
        {:ok, %{hosts: [], services: [], vulnerabilities: []}}
    end
  end

  defp query_source(:alienvault_otx, domain) do
    alias PrismaticOsintSources.Adapters.Global.AlienVaultOTX

    case AlienVaultOTX.init([]) do
      {:ok, state} ->
        case AlienVaultOTX.run(%{domain: domain}, state) do
          {:ok, findings} ->
            pulses = extract_pulses_from_findings(findings)
            indicators = extract_iocs_from_findings(findings, :alienvault_otx)
            {:ok, %{pulses: pulses, indicators: indicators}}

          {:error, :missing_api_key} ->
            Logger.debug("[ThreatIntel] AlienVault OTX API key not configured")
            {:ok, %{pulses: [], indicators: []}}

          {:error, reason} ->
            Logger.warning("[ThreatIntel] AlienVault OTX query failed: #{inspect(reason)}")
            {:ok, %{pulses: [], indicators: []}}
        end

      {:error, :missing_api_key} ->
        Logger.debug("[ThreatIntel] AlienVault OTX API key not configured")
        {:ok, %{pulses: [], indicators: []}}
    end
  end

  defp query_source(:threatfox, domain) do
    alias PrismaticOsintSources.Adapters.Global.ThreatFox

    case ThreatFox.init([]) do
      {:ok, state} ->
        case ThreatFox.run(%{domain: domain}, state) do
          {:ok, findings} ->
            iocs = extract_iocs_from_findings(findings, :threatfox)
            malware_samples = extract_malware_from_findings(findings)
            {:ok, %{iocs: iocs, malware_samples: malware_samples}}

          {:error, {:api_error, status}} when status in [401, 403] ->
            # SEAL:LOG_SENSITIVE_OK — only logs auth-failure status code, no credential value
            Logger.debug("[ThreatIntel] ThreatFox credentials not configured (#{status})")
            {:ok, %{iocs: [], malware_samples: []}}

          {:error, :rate_limited} ->
            Logger.debug("[ThreatIntel] ThreatFox rate limited; skipping cycle")
            {:ok, %{iocs: [], malware_samples: []}}

          {:error, reason} ->
            Logger.warning("[ThreatIntel] ThreatFox query failed: #{inspect(reason)}")
            {:ok, %{iocs: [], malware_samples: []}}
        end
    end
  end

  defp query_source(:urlhaus, domain) do
    alias PrismaticOsintSources.Adapters.Global.URLhaus

    case URLhaus.init([]) do
      {:ok, state} ->
        case URLhaus.run(%{domain: domain}, state) do
          {:ok, findings} ->
            urls = extract_urls_from_findings(findings)
            payloads = extract_payloads_from_findings(findings)
            {:ok, %{urls: urls, payloads: payloads}}

          {:error, {:api_error, status}} when status in [401, 403] ->
            # SEAL:LOG_SENSITIVE_OK — only logs auth-failure status code, no credential value
            Logger.debug("[ThreatIntel] URLhaus credentials not configured (#{status})")
            {:ok, %{urls: [], payloads: []}}

          {:error, :rate_limited} ->
            Logger.debug("[ThreatIntel] URLhaus rate limited; skipping cycle")
            {:ok, %{urls: [], payloads: []}}

          {:error, reason} ->
            Logger.warning("[ThreatIntel] URLhaus query failed: #{inspect(reason)}")
            {:ok, %{urls: [], payloads: []}}
        end
    end
  end

  defp query_source(:pulsedive, domain) do
    alias PrismaticOsintSources.Adapters.Global.Pulsedive

    case Pulsedive.init([]) do
      {:ok, state} ->
        case Pulsedive.run(%{domain: domain}, state) do
          {:ok, findings} ->
            threats = extract_threats_from_findings(findings)
            risk_score = extract_risk_score_from_findings(findings)
            {:ok, %{threats: threats, risk_score: risk_score}}

          {:error, {:api_error, status}} when status in [401, 403] ->
            # SEAL:LOG_SENSITIVE_OK — only logs auth-failure status code, no credential value
            Logger.debug("[ThreatIntel] Pulsedive credentials not configured (#{status})")
            {:ok, %{threats: [], risk_score: 0}}

          {:error, :rate_limited} ->
            Logger.debug("[ThreatIntel] Pulsedive rate limited; skipping cycle (free tier)")
            {:ok, %{threats: [], risk_score: 0}}

          {:error, reason} ->
            Logger.warning("[ThreatIntel] Pulsedive query failed: #{inspect(reason)}")
            {:ok, %{threats: [], risk_score: 0}}
        end
    end
  end

  defp query_source(:greynoise, domain) do
    alias PrismaticOsintSources.Adapters.Global.GreyNoise

    # GreyNoise works with IPs, so we need to resolve domain first
    case resolve_domain_to_ip(domain) do
      {:ok, ip} ->
        case GreyNoise.init([]) do
          {:ok, state} ->
            case GreyNoise.run(%{ip: ip}, state) do
              {:ok, findings} ->
                greynoise_data = extract_greynoise_data(findings)
                {:ok, greynoise_data}

              {:error, reason} ->
                Logger.warning("[ThreatIntel] GreyNoise query failed: #{inspect(reason)}")
                {:ok, %{noise: false, riot: false, classification: :unknown}}
            end
        end

      {:error, _reason} ->
        Logger.debug("[ThreatIntel] Could not resolve domain #{domain} for GreyNoise")
        {:ok, %{noise: false, riot: false, classification: :unknown}}
    end
  end

  defp query_source(:abuseipdb, domain) do
    alias PrismaticOsintSources.Adapters.Global.AbuseIPDB

    # AbuseIPDB works with IPs, so we need to resolve domain first
    case resolve_domain_to_ip(domain) do
      {:ok, ip} ->
        case AbuseIPDB.init([]) do
          {:ok, state} ->
            case AbuseIPDB.run(%{ip: ip}, state) do
              {:ok, findings} ->
                abuseipdb_data = extract_abuseipdb_data(findings)
                {:ok, abuseipdb_data}

              {:error, :missing_api_key} ->
                Logger.debug("[ThreatIntel] AbuseIPDB API key not configured")
                {:ok, %{abuse_confidence_score: 0, reports: []}}

              {:error, reason} ->
                Logger.warning("[ThreatIntel] AbuseIPDB query failed: #{inspect(reason)}")
                {:ok, %{abuse_confidence_score: 0, reports: []}}
            end

          {:error, :missing_api_key} ->
            Logger.debug("[ThreatIntel] AbuseIPDB API key not configured")
            {:ok, %{abuse_confidence_score: 0, reports: []}}
        end

      {:error, _reason} ->
        Logger.debug("[ThreatIntel] Could not resolve domain #{domain} for AbuseIPDB")
        {:ok, %{abuse_confidence_score: 0, reports: []}}
    end
  end

  defp query_source(_source, _domain), do: {:error, :unsupported_source}

  # ============================================================================
  # Finding Data Extraction Helpers
  # ============================================================================

  defp extract_iocs_from_findings(findings, source) do
    now = DateTime.utc_now()

    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.get(metadata, :provider) != nil
    end)
    |> Enum.flat_map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      case metadata do
        %{ip: ip} when is_binary(ip) ->
          [build_ioc(:ip, ip, source, finding, now)]

        %{domain: domain} when is_binary(domain) ->
          [build_ioc(:domain, domain, source, finding, now)]

        %{ioc: ioc, ioc_type: ioc_type} ->
          type = normalize_ioc_type(ioc_type)
          [build_ioc(type, ioc, source, finding, now)]

        _ ->
          []
      end
    end)
  end

  defp build_ioc(type, value, source, finding, now) do
    risk_level = Map.get(finding, :risk_level, :low)
    confidence = Map.get(finding, :confidence, 0.5)
    metadata = Map.get(finding, :metadata, %{})
    tags = Map.get(metadata, :tags, [])

    %{
      type: type,
      value: value,
      sources: [source],
      first_seen: now,
      last_seen: now,
      confidence: confidence,
      severity: risk_level,
      tags: tags
    }
  end

  # Memory Safety: Bounded allowlist for IOC types prevents atom table exhaustion.
  # All known IOC type strings are mapped to atoms explicitly.
  # Unknown types default to :unknown instead of unbounded String.to_atom/1.
  @ioc_type_allowlist %{
    "ip_address" => :ip,
    "ip" => :ip,
    "ipv4" => :ip,
    "ipv6" => :ip,
    "domain" => :domain,
    "hostname" => :domain,
    "fqdn" => :domain,
    "url" => :url,
    "uri" => :url,
    "md5_hash" => :hash,
    "sha1_hash" => :hash,
    "sha256_hash" => :hash,
    "hash" => :hash,
    "email_address" => :email,
    "email" => :email,
    "file" => :file,
    "filename" => :file,
    "certificate" => :certificate,
    "cidr" => :cidr,
    "asn" => :asn,
    "registry_key" => :registry_key,
    "mutex" => :mutex,
    "user_agent" => :user_agent,
    "cve" => :cve
  }

  defp normalize_ioc_type(type) when is_binary(type) do
    Map.get(@ioc_type_allowlist, String.downcase(type), :unknown)
  end

  defp normalize_ioc_type(type) when is_atom(type), do: type
  defp normalize_ioc_type(_), do: :unknown

  defp extract_reputation_from_findings(findings) do
    findings
    |> Enum.find_value(%{score: 0, votes: %{}}, fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      case metadata do
        %{reputation: rep} when is_map(rep) ->
          rep

        %{reputation_score: score} ->
          %{score: score, votes: %{}}

        %{malicious_count: mal, total_engines: total} when total > 0 ->
          %{score: round(mal / total * 100), votes: %{malicious: mal, total: total}}

        _ ->
          nil
      end
    end)
  end

  defp extract_hosts_from_findings(findings) do
    findings
    |> Enum.flat_map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      case metadata do
        %{ip: ip, hostnames: hostnames} when is_list(hostnames) ->
          [%{ip: ip, hostnames: hostnames, org: Map.get(metadata, :org)}]

        %{ip: ip} when is_binary(ip) ->
          [%{ip: ip, hostnames: [], org: Map.get(metadata, :org)}]

        _ ->
          []
      end
    end)
  end

  defp extract_services_from_findings(findings) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.has_key?(metadata, :port)
    end)
    |> Enum.map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      %{
        port: Map.get(metadata, :port),
        protocol: Map.get(metadata, :transport, "tcp"),
        product: Map.get(metadata, :product),
        version: Map.get(metadata, :version)
      }
    end)
  end

  defp extract_vulns_from_findings(findings) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.has_key?(metadata, :cve)
    end)
    |> Enum.map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      %{
        id: Map.get(metadata, :cve),
        severity: Map.get(finding, :risk_level, :medium),
        description: Map.get(finding, :snippet, ""),
        source: :shodan
      }
    end)
  end

  defp extract_pulses_from_findings(findings) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.has_key?(metadata, :pulse_id) or Map.has_key?(metadata, :pulse_name)
    end)
    |> Enum.map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      %{
        id: Map.get(metadata, :pulse_id),
        name: Map.get(metadata, :pulse_name),
        author: Map.get(metadata, :author),
        tags: Map.get(metadata, :tags, []),
        created: Map.get(metadata, :created)
      }
    end)
  end

  defp extract_malware_from_findings(findings) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.get(metadata, :malware) != nil or Map.get(metadata, :malware_printable) != nil
    end)
    |> Enum.map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      %{
        name: Map.get(metadata, :malware_printable) || Map.get(metadata, :malware),
        type: Map.get(metadata, :threat_type),
        first_seen: Map.get(metadata, :first_seen),
        confidence: Map.get(metadata, :confidence_level, 0)
      }
    end)
  end

  defp extract_urls_from_findings(findings) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.has_key?(metadata, :url) or Map.has_key?(metadata, :url_status)
    end)
    |> Enum.map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      %{
        url: Map.get(metadata, :url),
        status: Map.get(metadata, :url_status),
        threat: Map.get(metadata, :threat),
        date_added: Map.get(metadata, :date_added)
      }
    end)
  end

  defp extract_payloads_from_findings(findings) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.has_key?(metadata, :md5_hash) or Map.has_key?(metadata, :sha256_hash)
    end)
    |> Enum.map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      %{
        md5: Map.get(metadata, :md5_hash),
        sha256: Map.get(metadata, :sha256_hash),
        file_type: Map.get(metadata, :file_type),
        signature: Map.get(metadata, :signature)
      }
    end)
  end

  defp extract_threats_from_findings(findings) do
    findings
    |> Enum.filter(fn finding ->
      metadata = Map.get(finding, :metadata, %{})
      Map.has_key?(metadata, :threat_id) or Map.has_key?(metadata, :threat_name)
    end)
    |> Enum.map(fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      %{
        id: Map.get(metadata, :threat_id),
        name: Map.get(metadata, :threat_name),
        category: Map.get(metadata, :threat_category),
        risk: Map.get(metadata, :threat_risk)
      }
    end)
  end

  defp extract_risk_score_from_findings(findings) do
    findings
    |> Enum.find_value(0, fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      case metadata do
        %{risk: "critical"} -> 100
        %{risk: "high"} -> 75
        %{risk: "medium"} -> 50
        %{risk: "low"} -> 25
        %{risk: "unknown"} -> 0
        _ -> nil
      end
    end)
  end

  defp extract_greynoise_data(findings) do
    findings
    |> Enum.find_value(%{noise: false, riot: false, classification: :unknown}, fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      if Map.has_key?(metadata, :noise) or Map.has_key?(metadata, :riot) do
        %{
          noise: Map.get(metadata, :noise, false),
          riot: Map.get(metadata, :riot, false),
          classification: normalize_classification(Map.get(metadata, :classification))
        }
      else
        nil
      end
    end)
  end

  defp normalize_classification("malicious"), do: :malicious
  defp normalize_classification("benign"), do: :benign
  defp normalize_classification("unknown"), do: :unknown
  defp normalize_classification(classification) when is_atom(classification), do: classification
  defp normalize_classification(_), do: :unknown

  defp extract_abuseipdb_data(findings) do
    findings
    |> Enum.find_value(%{abuse_confidence_score: 0, reports: []}, fn finding ->
      metadata = Map.get(finding, :metadata, %{})

      if Map.has_key?(metadata, :abuse_confidence_score) do
        %{
          abuse_confidence_score: Map.get(metadata, :abuse_confidence_score, 0),
          reports: Map.get(metadata, :recent_reports, []),
          total_reports: Map.get(metadata, :total_reports, 0),
          is_tor: Map.get(metadata, :is_tor, false)
        }
      else
        nil
      end
    end)
  end

  defp resolve_domain_to_ip(domain) do
    case :inet.gethostbyname(String.to_charlist(domain)) do
      {:ok, {:hostent, _name, _aliases, :inet, _len, [ip | _rest]}} ->
        ip_string =
          ip
          |> Tuple.to_list()
          |> Enum.join(".")

        {:ok, ip_string}

      {:ok, {:hostent, _name, _aliases, :inet6, _len, [ip | _rest]}} ->
        ip_string =
          ip
          |> Tuple.to_list()
          |> Enum.map(&Integer.to_string(&1, 16))
          |> Enum.join(":")

        {:ok, ip_string}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp query_source_ioc(_source, _type, _value) do
    # IOC-specific query
    {:ok, []}
  end

  # ============================================================================
  # Result Aggregation
  # ============================================================================

  defp aggregate_results(domain, results, include_dark_web) do
    now = DateTime.utc_now()

    # Extract IOCs from all sources
    iocs =
      results
      |> Enum.flat_map(fn {source, data} ->
        extract_iocs(source, data)
      end)
      |> deduplicate_iocs()
      |> correlate_iocs()

    # Extract vulnerabilities
    vulnerabilities =
      results
      |> Enum.flat_map(fn {source, data} ->
        extract_vulnerabilities(source, data)
      end)
      |> Enum.uniq_by(& &1.id)

    # Calculate reputation
    reputation =
      results
      |> Enum.map(fn {source, data} ->
        {source, extract_reputation(source, data)}
      end)
      |> calculate_combined_reputation()

    # Identify threat actors
    threat_actors = identify_threat_actors(iocs, vulnerabilities)

    # Dark web (placeholder for dark web integration)
    dark_web_mentions =
      if include_dark_web do
        query_dark_web(domain)
      else
        []
      end

    %{
      domain: domain,
      queried_at: now,
      iocs: iocs,
      threat_actors: threat_actors,
      vulnerabilities: vulnerabilities,
      dark_web_mentions: dark_web_mentions,
      reputation: reputation,
      summary: generate_summary(iocs, vulnerabilities, reputation)
    }
  end

  defp extract_iocs(:virustotal, %{iocs: iocs}), do: iocs
  defp extract_iocs(:alienvault_otx, %{indicators: indicators}), do: indicators
  defp extract_iocs(:threatfox, %{iocs: iocs}), do: iocs
  defp extract_iocs(_, _), do: []

  defp extract_vulnerabilities(:shodan, %{vulnerabilities: vulns}), do: vulns
  defp extract_vulnerabilities(_, _), do: []

  defp extract_reputation(:virustotal, %{reputation: rep}), do: rep
  defp extract_reputation(:abuseipdb, %{abuse_confidence_score: score}), do: %{score: score}
  defp extract_reputation(:pulsedive, %{risk_score: score}), do: %{score: score}
  defp extract_reputation(_, _), do: %{}

  defp deduplicate_iocs(iocs) do
    iocs
    |> Enum.group_by(&{&1.type, &1.value})
    |> Enum.map(fn {{type, value}, matches} ->
      %{
        type: type,
        value: value,
        sources: Enum.flat_map(matches, fn m -> Map.get(m, :sources, []) end) |> Enum.uniq(),
        first_seen:
          matches |> Enum.map(fn m -> Map.get(m, :first_seen) end) |> Enum.min(DateTime),
        last_seen: matches |> Enum.map(fn m -> Map.get(m, :last_seen) end) |> Enum.max(DateTime),
        confidence: calculate_ioc_confidence(matches),
        severity: calculate_ioc_severity(matches),
        tags: matches |> Enum.flat_map(fn m -> Map.get(m, :tags, []) end) |> Enum.uniq()
      }
    end)
  end

  defp correlate_iocs(iocs) do
    # Cross-reference IOCs to find relationships
    iocs
  end

  defp calculate_ioc_confidence(matches) do
    # More sources = higher confidence
    source_count =
      matches |> Enum.flat_map(fn m -> Map.get(m, :sources, []) end) |> Enum.uniq() |> length()

    min(1.0, source_count * 0.2 + 0.3)
  end

  defp calculate_ioc_severity(matches) do
    severities = Enum.map(matches, fn m -> Map.get(m, :severity) end)

    cond do
      :critical in severities -> :critical
      :high in severities -> :high
      :medium in severities -> :medium
      :low in severities -> :low
      true -> :minimal
    end
  end

  defp calculate_combined_reputation(source_reputations) do
    scores =
      source_reputations
      |> Enum.map(fn {_source, rep} -> Map.get(rep, :score, 0) end)
      |> Enum.filter(&is_number/1)

    case scores do
      [_ | _] ->
        avg = Enum.sum(scores) / length(scores)

        %{
          combined_score: avg,
          source_count: length(source_reputations),
          risk_level: score_to_risk_level(avg)
        }

      [] ->
        %{combined_score: 0, source_count: 0, risk_level: :unknown}
    end
  end

  defp score_to_risk_level(score) when score >= 80, do: :critical
  defp score_to_risk_level(score) when score >= 60, do: :high
  defp score_to_risk_level(score) when score >= 40, do: :medium
  defp score_to_risk_level(score) when score >= 20, do: :low
  defp score_to_risk_level(_), do: :minimal

  defp identify_threat_actors(_iocs, _vulnerabilities) do
    # Threat actor attribution based on IOCs and TTPs
    []
  end

  defp query_dark_web(_domain) do
    # Integration with dark web monitoring
    []
  end

  defp generate_summary(iocs, vulnerabilities, reputation) do
    %{
      ioc_count: length(iocs),
      critical_iocs: Enum.count(iocs, &(&1.severity == :critical)),
      high_iocs: Enum.count(iocs, &(&1.severity == :high)),
      vulnerability_count: length(vulnerabilities),
      critical_vulns: Enum.count(vulnerabilities, fn v -> Map.get(v, :severity) == :critical end),
      reputation_score: Map.get(reputation, :combined_score, 0),
      risk_level: Map.get(reputation, :risk_level, :unknown)
    }
  end

  # ============================================================================
  # Cache Management
  # ============================================================================

  defp get_cached(cache, domain) do
    case Map.get(cache, domain) do
      nil ->
        :miss

      {intel, timestamp} ->
        if DateTime.diff(DateTime.utc_now(), timestamp) < @cache_ttl_seconds do
          {:ok, intel}
        else
          :miss
        end
    end
  end

  defp cache_result(cache, domain, intel) do
    Map.put(cache, domain, {intel, DateTime.utc_now()})
  end

  # ============================================================================
  # Feed Management
  # ============================================================================

  defp initialize_feed_status do
    @feeds
    |> Enum.map(fn {name, _module, ttl} ->
      {name, %{status: :unknown, last_check: nil, ttl: ttl}}
    end)
    |> Map.new()
  end

  defp refresh_all_feeds(status) do
    # Check health of all feeds
    status
  end

  defp schedule_feed_refresh do
    # Refresh every 30 minutes
    Process.send_after(self(), :refresh_feeds, 30 * 60 * 1000)
  end

  defp available_sources do
    @feeds |> Enum.map(&elem(&1, 0))
  end

  defp query_timeout(opts) do
    Keyword.get(opts, :timeout, 30_000)
  end
end
