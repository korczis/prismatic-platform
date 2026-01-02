defmodule PrismaticOsintSources.Adapters.Global.Onyphe do
  @moduledoc """
  Onyphe OSINT adapter for cyber threat intelligence.

  Onyphe provides comprehensive internet asset discovery including
  exposed services, vulnerabilities, and threat intelligence.

  ## Features

  - **IP Reconnaissance**: Open ports, services, banners
  - **Domain Intelligence**: DNS, subdomains, WHOIS
  - **Vulnerability Detection**: CVE exposure
  - **Threat Intelligence**: Malware, C2, reputation
  - **Data Leak Detection**: Exposed credentials, data

  ## API Documentation

  - https://www.onyphe.io/documentation/api
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = Onyphe.init(api_key: "your-key")
      {:ok, findings} = Onyphe.run("8.8.8.8", state)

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

  @default_base_url "https://www.onyphe.io/api/v2"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :onyphe

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("ONYPHE_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("onyphe"),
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
  Simple IP lookup.
  """
  @spec simple_ip_lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes simple ip lookup.

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.simple_ip_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.simple_ip_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.simple_ip_lookup(arg_3, %{})
    result
  """
  def simple_ip_lookup(ip, state) do
    get_request("simple/ip/#{ip}", state)
  end

  @doc """
  Simple domain lookup.
  """
  @spec simple_domain_lookup(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes simple domain lookup.

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.simple_domain_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.simple_domain_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.simple_domain_lookup(arg_3, %{})
    result
  """
  def simple_domain_lookup(domain, state) do
    get_request("simple/domain/#{domain}", state)
  end

  @doc """
  Get summary for an IP.
  """
  @spec summary_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes summary ip.

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.summary_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.summary_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.summary_ip(arg_3, %{})
    result
  """
  def summary_ip(ip, state) do
    get_request("summary/ip/#{ip}", state)
  end

  @doc """
  Get summary for a domain.
  """
  @spec summary_domain(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes summary domain.

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.summary_domain(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.summary_domain(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.summary_domain(arg_3, %{})
    result
  """
  def summary_domain(domain, state) do
    get_request("summary/domain/#{domain}", state)
  end

  @doc """
  Search with OSDL query.
  """
  @spec search(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.search(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.search(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.search(arg_3, %{})
    result
  """
  def search(query, state) do
    encoded = URI.encode(query)
    get_request("search/#{encoded}", state)
  end

  @doc """
  Get geolocation for an IP.
  """
  @spec geoloc_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes geoloc ip.

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.geoloc_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.geoloc_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.geoloc_ip(arg_3, %{})
    result
  """
  def geoloc_ip(ip, state) do
    get_request("simple/geoloc/#{ip}", state)
  end

  @doc """
  Get threat list for an IP.
  """
  @spec threatlist_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes threatlist ip.

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.threatlist_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.threatlist_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.threatlist_ip(arg_3, %{})
    result
  """
  def threatlist_ip(ip, state) do
    get_request("simple/threatlist/#{ip}", state)
  end

  @doc """
  Get vulnerabilities for an IP.
  """
  @spec vulnscan_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes vulnscan ip.

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.vulnscan_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.vulnscan_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Onyphe.vulnscan_ip(arg_3, %{})
    result
  """
  def vulnscan_ip(ip, state) do
    get_request("simple/vulnscan/#{ip}", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:ip, ip, state) do
    summary_ip(ip, state)
  end

  defp lookup(:domain, domain, state) do
    summary_domain(domain, state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(endpoint, state) do
    url = "#{state.base_url}/#{endpoint}"

    headers = [
      {"Accept", "application/json"},
      {"Authorization", "apikey #{state.api_key}"},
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
        Logger.warning("Onyphe API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Onyphe HTTP error: #{inspect(reason)}")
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
      valid_domain?(subject) -> {:ok, :domain, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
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

  @spec build_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_findings(ip, data) do
    results = Map.get(data, "results", [])
    count = Map.get(data, "count", 0)
    total = Map.get(data, "total", 0)

    # Extract unique data categories
    categories = results |> Enum.map(& &1["@category"]) |> Enum.uniq()

    # Get key stats
    open_ports = extract_ports(results)
    protocols = extract_protocols(results)
    cves = extract_cves(results)

    asn_info = results |> Enum.find_value(fn r -> r["asn"] end)
    org = results |> Enum.find_value(fn r -> r["organization"] end)
    country = results |> Enum.find_value(fn r -> r["country"] end)

    [
      Finding.new(
        title: "Onyphe: #{ip} - #{org || "Unknown"} (#{country || "??"})",
        snippet: build_ip_snippet(ip, results, open_ports, cves),
        category: :technical,
        risk_level: assess_ip_risk(cves, results),
        confidence: 0.88,
        source_type: :tech_analysis,
        source_ref: "https://www.onyphe.io/",
        metadata: %{
          provider: "onyphe",
          ip: ip,
          total_results: total,
          result_count: count,
          categories: categories,
          asn: asn_info,
          organization: org,
          country: country,
          open_ports: open_ports,
          protocols: protocols,
          cve_count: length(cves),
          cves: Enum.take(cves, 20)
        }
      )
    ]
  end

  @spec build_domain_findings(String.t(), map()) :: [Finding.t()]
  defp build_domain_findings(domain, data) do
    results = Map.get(data, "results", [])
    count = Map.get(data, "count", 0)
    total = Map.get(data, "total", 0)

    categories = results |> Enum.map(& &1["@category"]) |> Enum.uniq()

    # Extract subdomains
    subdomains =
      results
      |> Enum.flat_map(fn r -> List.wrap(Map.get(r, "subdomain")) end)
      |> Enum.uniq()

    # Extract IPs associated
    ips =
      results
      |> Enum.flat_map(fn r -> List.wrap(Map.get(r, "ip")) end)
      |> Enum.uniq()

    [
      Finding.new(
        title: "Onyphe: #{domain} - #{length(subdomains)} subdomains, #{length(ips)} IPs",
        snippet: build_domain_snippet(domain, subdomains, ips),
        category: :technical,
        risk_level: :low,
        confidence: 0.88,
        source_type: :tech_analysis,
        source_ref: "https://www.onyphe.io/",
        metadata: %{
          provider: "onyphe",
          domain: domain,
          total_results: total,
          result_count: count,
          categories: categories,
          subdomain_count: length(subdomains),
          subdomains: Enum.take(subdomains, 50),
          ip_count: length(ips),
          ips: Enum.take(ips, 20)
        }
      )
    ]
  end

  @spec extract_ports([map()]) :: [integer()]
  defp extract_ports(results) do
    results
    |> Enum.flat_map(fn r -> List.wrap(Map.get(r, "port")) end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @spec extract_protocols([map()]) :: [String.t()]
  defp extract_protocols(results) do
    results
    |> Enum.flat_map(fn r -> List.wrap(Map.get(r, "protocol")) end)
    |> Enum.uniq()
  end

  @spec extract_cves([map()]) :: [String.t()]
  defp extract_cves(results) do
    results
    |> Enum.filter(fn r -> Map.get(r, "@category") == "vulnscan" end)
    |> Enum.flat_map(fn r -> List.wrap(Map.get(r, "cve")) end)
    |> Enum.uniq()
  end

  @spec build_ip_snippet(String.t(), [map()], [integer()], [String.t()]) :: String.t()
  defp build_ip_snippet(_ip, results, open_ports, cves) do
    org = results |> Enum.find_value(fn r -> r["organization"] end) || "Unknown"
    country = results |> Enum.find_value(fn r -> r["country"] end) || "Unknown"
    asn = results |> Enum.find_value(fn r -> r["asn"] end) || "Unknown"

    ports_str =
      if Enum.empty?(open_ports) do
        "None detected"
      else
        open_ports |> Enum.take(10) |> Enum.join(", ")
      end

    cve_str =
      if Enum.empty?(cves) do
        ""
      else
        "\nCVEs: #{length(cves)} found (#{cves |> Enum.take(3) |> Enum.join(", ")}...)"
      end

    """
    Organization: #{org}
    Country: #{country}
    ASN: #{asn}
    Open Ports: #{ports_str}#{cve_str}
    """
    |> String.trim()
  end

  @spec build_domain_snippet(String.t(), [String.t()], [String.t()]) :: String.t()
  defp build_domain_snippet(_domain, subdomains, ips) do
    subdomain_str =
      if Enum.empty?(subdomains) do
        "None found"
      else
        subdomains |> Enum.take(5) |> Enum.join(", ")
      end

    ip_str =
      if Enum.empty?(ips) do
        "None found"
      else
        ips |> Enum.take(5) |> Enum.join(", ")
      end

    """
    Subdomains: #{length(subdomains)} found
    Sample: #{subdomain_str}
    Associated IPs: #{ip_str}
    """
    |> String.trim()
  end

  @spec assess_ip_risk([String.t()], [map()]) :: atom()
  defp assess_ip_risk(cves, results) do
    threatlist = results |> Enum.any?(fn r -> Map.get(r, "@category") == "threatlist" end)

    cond do
      threatlist -> :critical
      length(cves) > 10 -> :high
      match?([_ | _], cves) -> :medium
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
      %{provider: :onyphe, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
