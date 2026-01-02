defmodule PrismaticOsintSources.Adapters.Global.BinaryEdge do
  @moduledoc """
  BinaryEdge OSINT adapter for internet-wide scanning data.

  BinaryEdge provides internet-wide scanning data including
  open ports, services, vulnerabilities, and threat intelligence.

  ## Features

  - **Host Intelligence**: Open ports, services, banners
  - **Vulnerability Data**: CVE exposure analysis
  - **Torrent Monitoring**: Peer discovery
  - **Dataleaks**: Breach and leak detection
  - **Domain Intel**: DNS, subdomains, certificates

  ## API Documentation

  - https://docs.binaryedge.io/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = BinaryEdge.init(api_key: "your-key")
      {:ok, findings} = BinaryEdge.run("8.8.8.8", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.binaryedge.io/v2"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :binaryedge

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("BINARYEDGE_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      {:ok,
       %{
         api_key: api_key,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("binaryedge"),
           {:ok, query_type, query} <- parse_subject(subject),
           {:ok, data} <- lookup(query_type, query, state) do
        findings = build_findings(query_type, query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Get host data for an IP.
  """
  @spec query_host(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes query host.

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.query_host(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.query_host(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.query_host(arg_3, %{})
    result
  """
  def query_host(ip, state) do
    get_request("query/ip/#{ip}", state)
  end

  @doc """
  Get historical host data.
  """
  @spec query_host_historical(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes query host historical.

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.query_host_historical(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.query_host_historical(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.query_host_historical(arg_3, %{})
    result
  """
  def query_host_historical(ip, state) do
    get_request("query/ip/historical/#{ip}", state)
  end

  @doc """
  Search BinaryEdge data.
  """
  @spec search(String.t(), keyword(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.search(arg_1, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.search(arg_2, [], %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.search(arg_3, [], %{})
    result
  """
  def search(query, opts, state) do
    page = Keyword.get(opts, :page, 1)
    encoded = URI.encode(query)
    get_request("query/search?query=#{encoded}&page=#{page}", state)
  end

  @doc """
  Get domain subdomains.
  """
  @spec subdomains(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes subdomains.

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.subdomains(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.subdomains(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.subdomains(arg_3, %{})
    result
  """
  def subdomains(domain, state) do
    get_request("query/domains/subdomain/#{domain}", state)
  end

  @doc """
  Get domain DNS records.
  """
  @spec domain_dns(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes domain dns.

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.domain_dns(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.domain_dns(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.domain_dns(arg_3, %{})
    result
  """
  def domain_dns(domain, state) do
    get_request("query/domains/dns/#{domain}", state)
  end

  @doc """
  Check for data leaks.
  """
  @spec dataleaks_email(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes dataleaks email.

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.dataleaks_email("user1@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.dataleaks_email("user2@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.dataleaks_email("user3@example.com", %{})
    result
  """
  def dataleaks_email(email, state) do
    get_request("query/dataleaks/email/#{URI.encode(email)}", state)
  end

  @doc """
  Get torrent peers for an IP.
  """
  @spec torrents_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes torrents ip.

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.torrents_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.torrents_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BinaryEdge.torrents_ip(arg_3, %{})
    result
  """
  def torrents_ip(ip, state) do
    get_request("query/torrent/ip/#{ip}", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:ip, ip, state) do
    query_host(ip, state)
  end

  defp lookup(:domain, domain, state) do
    # Get both subdomains and DNS
    with {:ok, subs} <- subdomains(domain, state),
         {:ok, dns} <- domain_dns(domain, state) do
      {:ok, %{subdomains: subs, dns: dns}}
    end
  end

  defp lookup(:email, email, state) do
    dataleaks_email(email, state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(endpoint, state) do
    url = "#{state.base_url}/#{endpoint}"

    headers = [
      {"Accept", "application/json"},
      {"X-Key", state.api_key},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("BinaryEdge API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("BinaryEdge HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_ip?(subject) -> {:ok, :ip, subject}
      valid_email?(subject) -> {:ok, :email, subject}
      valid_domain?(subject) -> {:ok, :domain, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(%{email: email}), do: {:ok, :email, email}
  defp parse_subject(_), do: {:error, :invalid_subject}

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9\-\.]+\.[a-zA-Z]{2,}$/)
  end

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:ip, ip, data) do
    build_ip_findings(ip, data)
  end

  defp build_findings(:domain, domain, data) do
    build_domain_findings(domain, data)
  end

  defp build_findings(:email, email, data) do
    build_email_findings(email, data)
  end

  @spec build_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_findings(ip, data) do
    events = Map.get(data, "events", [])
    total = Map.get(data, "total", length(events))

    # Extract unique ports
    ports =
      events
      |> Enum.flat_map(fn e -> List.wrap(Map.get(e, "port")) end)
      |> Enum.uniq()
      |> Enum.sort()

    # Extract services
    services =
      events
      |> Enum.flat_map(fn e ->
        results = Map.get(e, "results", [])
        Enum.flat_map(results, fn r -> List.wrap(Map.get(r, "service")) end)
      end)
      |> Enum.uniq()

    # Extract CVEs
    cves =
      events
      |> Enum.flat_map(fn e ->
        results = Map.get(e, "results", [])

        Enum.flat_map(results, fn r ->
          cve_data = Map.get(r, "cves", [])
          Enum.map(cve_data, & &1["cve"])
        end)
      end)
      |> Enum.uniq()

    [
      Finding.new(
        title: "BinaryEdge: #{ip} - #{length(ports)} ports, #{length(cves)} CVEs",
        snippet: build_ip_snippet(ip, ports, services, cves),
        category: :technical,
        risk_level: assess_risk(cves),
        confidence: 0.88,
        source_type: :tech_analysis,
        source_ref: "https://app.binaryedge.io/services/query/search/#{ip}",
        metadata: %{
          provider: "binaryedge",
          ip: ip,
          total_events: total,
          port_count: length(ports),
          ports: ports,
          services: services,
          cve_count: length(cves),
          cves: Enum.take(cves, 50)
        }
      )
    ]
  end

  @spec build_domain_findings(String.t(), map()) :: [Finding.t()]
  defp build_domain_findings(domain, data) do
    subdomain_data = Map.get(data, :subdomains, %{})
    dns_data = Map.get(data, :dns, %{})

    subdomains = Map.get(subdomain_data, "events", [])
    dns_events = Map.get(dns_data, "events", [])

    [
      Finding.new(
        title: "BinaryEdge: #{domain} - #{length(subdomains)} subdomains",
        snippet: build_domain_snippet(domain, subdomains, dns_events),
        category: :technical,
        risk_level: :low,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://app.binaryedge.io/",
        metadata: %{
          provider: "binaryedge",
          domain: domain,
          subdomain_count: length(subdomains),
          subdomains: Enum.take(subdomains, 100),
          dns_events: length(dns_events)
        }
      )
    ]
  end

  @spec build_email_findings(String.t(), map()) :: [Finding.t()]
  defp build_email_findings(email, data) do
    events = Map.get(data, "events", [])
    total = Map.get(data, "total", length(events))

    sources =
      events
      |> Enum.flat_map(fn e -> List.wrap(Map.get(e, "leak")) end)
      |> Enum.uniq()

    [
      Finding.new(
        title: "BinaryEdge: #{email} - #{total} leak(s) found",
        snippet: build_email_snippet(email, events),
        category: :identity,
        risk_level: if(total > 0, do: :high, else: :low),
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://app.binaryedge.io/",
        metadata: %{
          provider: "binaryedge",
          email: email,
          leak_count: total,
          sources: sources,
          events: Enum.take(events, 20)
        }
      )
    ]
  end

  @spec build_ip_snippet(String.t(), [integer()], [String.t()], [String.t()]) :: String.t()
  defp build_ip_snippet(_ip, ports, services, cves) do
    ports_str =
      if Enum.empty?(ports) do
        "None"
      else
        ports |> Enum.take(10) |> Enum.join(", ")
      end

    services_str =
      if Enum.empty?(services) do
        "None"
      else
        services |> Enum.take(5) |> Enum.join(", ")
      end

    cve_str =
      if Enum.empty?(cves) do
        ""
      else
        "\nCVEs: #{length(cves)} (#{cves |> Enum.take(3) |> Enum.join(", ")}...)"
      end

    """
    Open Ports: #{ports_str}
    Services: #{services_str}#{cve_str}
    """
    |> String.trim()
  end

  @spec build_domain_snippet(String.t(), [String.t()], [map()]) :: String.t()
  defp build_domain_snippet(_domain, subdomains, dns_events) do
    subs_str =
      if Enum.empty?(subdomains) do
        "None found"
      else
        subdomains |> Enum.take(5) |> Enum.join(", ")
      end

    """
    Subdomains: #{length(subdomains)} found
    Sample: #{subs_str}
    DNS Events: #{length(dns_events)}
    """
    |> String.trim()
  end

  @spec build_email_snippet(String.t(), [map()]) :: String.t()
  defp build_email_snippet(_email, events) do
    if Enum.empty?(events) do
      "No data leaks found for this email."
    else
      leaks = events |> Enum.take(5) |> Enum.map(& &1["leak"]) |> Enum.join(", ")
      "Found in #{length(events)} leak(s): #{leaks}"
    end
  end

  @spec assess_risk([String.t()]) :: atom()
  defp assess_risk(cves) do
    cve_count = length(cves)

    cond do
      cve_count > 20 -> :critical
      cve_count > 10 -> :high
      cve_count > 0 -> :medium
      true -> :low
    end
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      %{provider: :binaryedge, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
