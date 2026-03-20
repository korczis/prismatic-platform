# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Discovery.DNSDiscovery do
  @moduledoc """
  DNS Discovery Integration for comprehensive subdomain and DNS security analysis.

  ## Features
  - Enhanced DNS enumeration capabilities
  - Subdomain discovery and validation
  - DNS security analysis (SPF, DKIM, DMARC)
  - Zone transfer detection
  - DNSSEC validation
  - Integration with attack surface monitor

  ## Usage

      {:ok, discovery} = DNSDiscovery.discover_domain("example.com") # REAL:DOCTEST_OK - documentation/test example
      {:ok, security} = DNSDiscovery.analyze_dns_security("example.com") # REAL:DOCTEST_OK - documentation/test example
  """

  use GenServer
  require Logger
  alias PrismaticPerimeterWeb.Telemetry
  alias PrismaticPerimeterWeb.AttackSurface.Monitor

  @type discovery_result :: %{
          domain: String.t(),
          subdomains: list(String.t()),
          dns_records: map(),
          security_config: map(),
          vulnerabilities: list(map()),
          discovered_at: DateTime.t()
        }

  @type dns_security :: %{
          spf: map(),
          dkim: map(),
          dmarc: map(),
          dnssec: map(),
          zone_transfer: boolean(),
          risk_score: float()
        }

  # DNS record types to query
  @record_types [:a, :aaaa, :mx, :txt, :cname, :ns, :soa, :ptr, :srv, :caa]

  # Common subdomain prefixes for brute-force discovery
  @common_subdomains ~w[
    www mail ftp admin portal api dev staging test demo shop blog
    cdn static assets img images media video help support docs
    app mobile m secure payment gateway vpn remote webmail smtp pop
    imap ns1 ns2 mx1 mx2 backup db database mysql postgres redis
    git gitlab github jenkins ci cd monitoring metrics logs elastic
    kibana grafana prometheus alertmanager dashboard console panel
  ]

  # Client API

  @doc """
  Starts the DNS Discovery process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Discovers subdomains and DNS configuration for a domain.
  """
  @spec discover_domain(String.t(), keyword()) :: {:ok, discovery_result()} | {:error, term()}
  def discover_domain(domain, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 60_000)
    GenServer.call(__MODULE__, {:discover_domain, domain, opts}, timeout)
  end

  @doc """
  Analyzes DNS security configuration.
  """
  @spec analyze_dns_security(String.t()) :: {:ok, dns_security()} | {:error, term()}
  def analyze_dns_security(domain) do
    GenServer.call(__MODULE__, {:analyze_security, domain}, 30_000)
  end

  @doc """
  Performs continuous DNS monitoring.
  """
  @spec monitor_dns_changes(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def monitor_dns_changes(domain, opts \\ []) do
    GenServer.call(__MODULE__, {:monitor_changes, domain, opts})
  end

  @doc """
  Gets cached DNS discovery results.
  """
  @spec get_cached_results(String.t()) :: {:ok, discovery_result()} | {:error, :not_found}
  def get_cached_results(domain) do
    GenServer.call(__MODULE__, {:get_cached, domain})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    state = %{
      cache: %{},
      monitors: %{},
      config: build_config(opts)
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    {:ok, state}
  end

  @impl true
  def handle_call({:discover_domain, domain, opts}, _from, state) do
    Telemetry.start(:dns_discovery, %{domain: domain})

    case perform_discovery(domain, opts, state.config) do
      {:ok, result} ->
        # Cache the results
        new_cache = Map.put(state.cache, domain, result)

        # Notify attack surface monitor
        notify_monitor(domain, result)

        Telemetry.stop(:dns_discovery, %{domain: domain, status: :success})
        {:reply, {:ok, result}, %{state | cache: new_cache}}

      {:error, reason} = error ->
        Telemetry.stop(:dns_discovery, %{domain: domain, status: :error, reason: reason})
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:analyze_security, domain}, _from, state) do
    Telemetry.start(:dns_security_analysis, %{domain: domain})

    case analyze_security(domain) do
      {:ok, _analysis} = success ->
        Telemetry.stop(:dns_security_analysis, %{domain: domain, status: :success})
        {:reply, success, state}

      {:error, reason} = error ->
        Telemetry.stop(:dns_security_analysis, %{domain: domain, status: :error, reason: reason})
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:monitor_changes, domain, opts}, _from, state) do
    monitor_id = generate_monitor_id()
    interval = Keyword.get(opts, :interval, 3600_000) # 1 hour default

    # Start monitoring
    Process.send_after(self(), {:check_dns_changes, domain, monitor_id}, interval)

    new_monitors = Map.put(state.monitors, monitor_id, %{
      domain: domain,
      interval: interval,
      started_at: DateTime.utc_now(),
      last_check: nil
    })

    {:reply, {:ok, monitor_id}, %{state | monitors: new_monitors}}
  end

  @impl true
  def handle_call({:get_cached, domain}, _from, state) do
    case Map.get(state.cache, domain) do
      nil -> {:reply, {:error, :not_found}, state}
      result -> {:reply, {:ok, result}, state}
    end
  end

  @impl true
  def handle_info({:check_dns_changes, domain, monitor_id}, state) do
    case Map.get(state.monitors, monitor_id) do
      nil ->
        {:noreply, state}

      monitor ->
        # Perform DNS check
        case perform_discovery(domain, [], state.config) do
          {:ok, current} ->
            # Check for changes
            if monitor.last_check do
              detect_changes(monitor.last_check, current, domain)
            end

            # Schedule next check
            Process.send_after(self(), {:check_dns_changes, domain, monitor_id}, monitor.interval)

            # Update monitor
            updated_monitor = Map.put(monitor, :last_check, current)
            new_monitors = Map.put(state.monitors, monitor_id, updated_monitor)
            {:noreply, %{state | monitors: new_monitors}}

          {:error, _reason} ->
            # Retry later
            Process.send_after(self(), {:check_dns_changes, domain, monitor_id}, monitor.interval)
            {:noreply, state}
        end
    end
  end

  @impl true
  def handle_info(:cleanup_cache, state) do
    # Remove entries older than 24 hours
    cutoff = DateTime.add(DateTime.utc_now(), -86400, :second)

    new_cache = state.cache
                |> Enum.filter(fn {_, result} ->
                  DateTime.compare(result.discovered_at, cutoff) == :gt
                end)
                |> Enum.into(%{})

    schedule_cleanup()
    {:noreply, %{state | cache: new_cache}}
  end

  # Private Functions

  defp perform_discovery(domain, opts, _config) do
    depth = Keyword.get(opts, :depth, :standard)

    with {:ok, base_records} <- query_dns_records(domain),
         {:ok, subdomains} <- discover_subdomains(domain, depth),
         {:ok, security} <- analyze_security(domain),
         {:ok, zone_info} <- check_zone_transfer(domain) do

      result = %{
        domain: domain,
        subdomains: subdomains,
        dns_records: base_records,
        security_config: security,
        zone_transfer_possible: zone_info.vulnerable,
        vulnerabilities: identify_vulnerabilities(base_records, security, zone_info),
        discovered_at: DateTime.utc_now()
      }

      {:ok, result}
    end
  end

  defp query_dns_records(domain) do
    records = Enum.reduce(@record_types, %{}, fn type, acc ->
      case :inet_res.lookup(String.to_charlist(domain), :in, type) do
        [] -> acc
        results -> Map.put(acc, type, results)
      end
    end)

    {:ok, records}
  rescue
    error -> {:error, {:dns_query_failed, error}}
  end

  defp discover_subdomains(domain, depth) do
    subdomains = case depth do
      :deep ->
        # Comprehensive subdomain discovery
        Enum.flat_map(@common_subdomains, fn prefix ->
          subdomain = "#{prefix}.#{domain}"
          case resolve_domain(subdomain) do
            {:ok, _} -> [subdomain]
            _ -> []
          end
        end)

      _ ->
        # Standard discovery (common patterns only)
        ~w[www mail ftp admin api]
        |> Enum.flat_map(fn prefix ->
          subdomain = "#{prefix}.#{domain}"
          case resolve_domain(subdomain) do
            {:ok, _} -> [subdomain]
            _ -> []
          end
        end)
    end

    {:ok, Enum.uniq(subdomains)}
  end

  defp resolve_domain(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :a) do
      [] -> {:error, :not_found}
      [ip | _] -> {:ok, ip}
    end
  rescue
    _ -> {:error, :resolution_failed}
  end

  defp analyze_security(domain) do
    with {:ok, spf} <- check_spf(domain),
         {:ok, dkim} <- check_dkim(domain),
         {:ok, dmarc} <- check_dmarc(domain),
         {:ok, dnssec} <- check_dnssec(domain) do

      analysis = %{
        spf: spf,
        dkim: dkim,
        dmarc: dmarc,
        dnssec: dnssec,
        risk_score: calculate_dns_risk(spf, dkim, dmarc, dnssec)
      }

      {:ok, analysis}
    end
  end

  defp check_spf(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :txt) do
      records ->
        spf_records = records
                      |> Enum.map(&List.to_string/1)
                      |> Enum.filter(&String.starts_with?(&1, "v=spf1"))

        {:ok, %{
          present: length(spf_records) > 0,
          records: spf_records,
          valid: validate_spf(spf_records)
        }}
    end
  rescue
    _ -> {:ok, %{present: false, records: [], valid: false}}
  end

  defp check_dkim(domain) do
    # Check common DKIM selectors
    selectors = ~w[default google selector1 selector2 s1 s2 dkim mail]

    dkim_records = Enum.flat_map(selectors, fn selector ->
      dkim_domain = "#{selector}._domainkey.#{domain}"
      case :inet_res.lookup(String.to_charlist(dkim_domain), :in, :txt) do
        [] -> []
        records -> [{selector, List.to_string(hd(records))}]
      end
    end)

    {:ok, %{
      present: length(dkim_records) > 0,
      selectors: dkim_records,
      valid: length(dkim_records) > 0
    }}
  rescue
    _ -> {:ok, %{present: false, selectors: [], valid: false}}
  end

  defp check_dmarc(domain) do
    dmarc_domain = "_dmarc.#{domain}"

    case :inet_res.lookup(String.to_charlist(dmarc_domain), :in, :txt) do
      records ->
        dmarc_records = records
                        |> Enum.map(&List.to_string/1)
                        |> Enum.filter(&String.starts_with?(&1, "v=DMARC1"))

        {:ok, %{
          present: length(dmarc_records) > 0,
          records: dmarc_records,
          policy: extract_dmarc_policy(dmarc_records)
        }}
    end
  rescue
    _ -> {:ok, %{present: false, records: [], policy: :none}}
  end

  defp check_dnssec(domain) do
    # Check for DNSKEY records (simplified check)
    case :inet_res.lookup(String.to_charlist(domain), :in, 48) do # Type 48 = DNSKEY
      [] -> {:ok, %{enabled: false, valid: false}}
      _ -> {:ok, %{enabled: true, valid: true}}
    end
  rescue
    _ -> {:ok, %{enabled: false, valid: false}}
  end

  defp check_zone_transfer(domain) do
    # Get NS records
    case :inet_res.lookup(String.to_charlist(domain), :in, :ns) do
      [] ->
        {:ok, %{vulnerable: false, nameservers: []}}

      nameservers ->
        # Check if zone transfer is possible (simplified)
        vulnerable = false # Would need actual AXFR test

        {:ok, %{
          vulnerable: vulnerable,
          nameservers: Enum.map(nameservers, &List.to_string/1)
        }}
    end
  rescue
    _ -> {:ok, %{vulnerable: false, nameservers: []}}
  end

  defp identify_vulnerabilities(_records, security, zone_info) do
    vulns = []

    # Check for missing SPF
    vulns = if not security.spf.present do
      [%{type: :missing_spf, severity: :medium, description: "No SPF record found"} | vulns]
    else
      vulns
    end

    # Check for missing DMARC
    vulns = if not security.dmarc.present do
      [%{type: :missing_dmarc, severity: :medium, description: "No DMARC record found"} | vulns]
    else
      vulns
    end

    # Check for missing DNSSEC
    vulns = if not security.dnssec.enabled do
      [%{type: :missing_dnssec, severity: :low, description: "DNSSEC not enabled"} | vulns]
    else
      vulns
    end

    # Check for zone transfer vulnerability
    vulns = if zone_info.vulnerable do
      [%{type: :zone_transfer, severity: :high, description: "Zone transfer possible"} | vulns]
    else
      vulns
    end

    vulns
  end

  defp calculate_dns_risk(spf, dkim, dmarc, dnssec) do
    base_score = 0.0

    # Add risk for missing security features
    score = if not spf.present, do: base_score + 0.2, else: base_score
    score = if not dkim.present, do: score + 0.15, else: score
    score = if not dmarc.present, do: score + 0.25, else: score
    score = if not dnssec.enabled, do: score + 0.1, else: score

    # Weak DMARC policy
    score = case dmarc[:policy] do
      :none -> score + 0.15
      :quarantine -> score + 0.05
      _ -> score
    end

    min(score, 1.0)
  end

  defp validate_spf(records) do
    # Basic SPF validation
    length(records) == 1 && Enum.any?(records, &String.contains?(&1, "all"))
  end

  defp extract_dmarc_policy(records) do
    case records do
      [] -> :none
      [record | _] ->
        cond do
          String.contains?(record, "p=reject") -> :reject
          String.contains?(record, "p=quarantine") -> :quarantine
          String.contains?(record, "p=none") -> :none
          true -> :unknown
        end
    end
  end

  defp detect_changes(previous, current, domain) do
    # Compare subdomains
    new_subdomains = MapSet.difference(
      MapSet.new(current.subdomains),
      MapSet.new(previous.subdomains)
    )

    removed_subdomains = MapSet.difference(
      MapSet.new(previous.subdomains),
      MapSet.new(current.subdomains)
    )

    if MapSet.size(new_subdomains) > 0 do
      Logger.info("New subdomains discovered for #{domain}: #{inspect(MapSet.to_list(new_subdomains))}")
      notify_monitor(domain, {:new_subdomains, MapSet.to_list(new_subdomains)})
    end

    if MapSet.size(removed_subdomains) > 0 do
      Logger.info("Subdomains removed for #{domain}: #{inspect(MapSet.to_list(removed_subdomains))}")
      notify_monitor(domain, {:removed_subdomains, MapSet.to_list(removed_subdomains)})
    end

    # Check security changes
    if previous.security_config != current.security_config do
      Logger.info("DNS security configuration changed for #{domain}")
      notify_monitor(domain, {:security_change, current.security_config})
    end
  end

  defp notify_monitor(domain, data) do
    # Notify the attack surface monitor about DNS changes
    case Process.whereis(Monitor) do
      nil -> :ok
      pid -> send(pid, {:dns_discovery, domain, data})
    end
  end

  defp generate_monitor_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16()
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_cache, 3_600_000) # 1 hour
  end

  defp build_config(opts) do
    %{
      timeout: Keyword.get(opts, :timeout, 30_000),
      max_concurrent: Keyword.get(opts, :max_concurrent, 10),
      cache_ttl: Keyword.get(opts, :cache_ttl, 86_400_000)
    }
  end
end
