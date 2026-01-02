defmodule PrismaticOsintSources.Adapters.Global.Robtex do
  @moduledoc """
  Robtex OSINT adapter for DNS and network intelligence.

  Robtex provides free DNS lookup services including
  passive DNS, IP information, ASN data, and domain relationships.

  ## Features

  - **IP Lookup**: Get passive DNS data for an IP
  - **ASN Lookup**: Get ASN information
  - **Passive DNS**: Historical DNS records
  - **Domain Analysis**: DNS and network analysis

  ## API Documentation

  - https://www.robtex.com/api/
  - Rate Limits: Fair use (free API)

  ## Usage

      {:ok, state} = Robtex.init([])
      {:ok, findings} = Robtex.run("8.8.8.8", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://freeapi.robtex.com"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :robtex

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Robtex.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.Robtex.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("robtex"),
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
  Get passive DNS data for an IP.
  """
  @spec ip_query(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes ip query.

    iex> PrismaticOsintSources.Adapters.Global.Robtex.ip_query(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.ip_query(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.ip_query(arg_3, %{})
    result
  """
  def ip_query(ip, state) do
    lookup(:ip, ip, state)
  end

  @doc """
  Get passive DNS data for a domain.
  """
  @spec pdns_forward(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes pdns forward.

    iex> PrismaticOsintSources.Adapters.Global.Robtex.pdns_forward(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.pdns_forward(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.pdns_forward(arg_3, %{})
    result
  """
  def pdns_forward(domain, state) do
    lookup(:domain, domain, state)
  end

  @doc """
  Get ASN information.
  """
  @spec asn_query(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes asn query.

    iex> PrismaticOsintSources.Adapters.Global.Robtex.asn_query(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.asn_query(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Robtex.asn_query(arg_3, %{})
    result
  """
  def asn_query(asn, state) do
    lookup(:asn, asn, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:ip, ip, state) do
    url = "#{state.base_url}/ipquery/#{ip}"
    get_request(url, state)
  end

  defp lookup(:domain, domain, state) do
    url = "#{state.base_url}/pdns/forward/#{domain}"
    get_request(url, state)
  end

  defp lookup(:asn, asn, state) do
    asn_clean = String.replace(asn, ~r/^AS/i, "")
    url = "#{state.base_url}/asquery/#{asn_clean}"
    get_request(url, state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        body_str = List.to_string(body)

        # Robtex returns NDJSON (newline delimited JSON)
        data = parse_ndjson(body_str)
        {:ok, data}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Robtex API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Robtex HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec parse_ndjson(String.t()) :: map()
  defp parse_ndjson(body) do
    body
    |> String.split("\n")
    |> Enum.filter(&(String.trim(&1) != ""))
    |> Enum.map(fn line ->
      case Jason.decode(line) do
        {:ok, data} -> data
        _ -> nil
      end
    end)
    |> Enum.filter(&(&1 != nil))
    |> merge_ndjson_records()
  end

  @spec merge_ndjson_records(list()) :: map()
  defp merge_ndjson_records(records) do
    records
    |> Enum.reduce(%{records: []}, fn record, acc ->
      # Extract common fields to top level
      acc =
        case Map.get(record, "status") do
          "ok" -> Map.put(acc, :status, :ok)
          _ -> acc
        end

      # Add record to list
      Map.update(acc, :records, [record], &[record | &1])
    end)
    |> Map.update(:records, [], &Enum.reverse/1)
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      valid_ip?(subject) -> {:ok, :ip, subject}
      valid_asn?(subject) -> {:ok, :asn, subject}
      valid_domain?(subject) -> {:ok, :domain, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{ip: ip}), do: {:ok, :ip, ip}
  defp parse_subject(%{domain: domain}), do: {:ok, :domain, domain}
  defp parse_subject(%{asn: asn}), do: {:ok, :asn, to_string(asn)}
  defp parse_subject(_), do: {:error, :invalid_subject}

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

  defp build_findings(:asn, asn, data) do
    build_asn_findings(asn, data)
  end

  @spec build_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_findings(ip, data) do
    records = Map.get(data, :records, [])

    # Extract passive DNS data
    pas_records = Enum.filter(records, &(Map.get(&1, "rrtype") == "pas"))
    a_records = Enum.filter(records, &(Map.get(&1, "rrtype") == "a"))

    # Get unique domains
    domains =
      (pas_records ++ a_records)
      |> Enum.map(&Map.get(&1, "rrdata"))
      |> Enum.filter(&is_binary/1)
      |> Enum.uniq()

    # Get ASN info
    asn_record = Enum.find(records, &(Map.get(&1, "as") != nil))
    asn = asn_record && Map.get(asn_record, "as")
    asn_name = asn_record && Map.get(asn_record, "asname")
    bgproute = asn_record && Map.get(asn_record, "bgproute")
    city = asn_record && Map.get(asn_record, "city")
    country = asn_record && Map.get(asn_record, "country")

    [
      Finding.new(
        title: "Robtex: #{ip} - #{length(domains)} Domain(s)",
        snippet: build_ip_snippet(ip, domains, asn, asn_name, country),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://www.robtex.com/ip/#{ip}.html",
        metadata: %{
          provider: "robtex",
          ip: ip,
          domain_count: length(domains),
          domains: Enum.take(domains, 100),
          asn: asn,
          asn_name: asn_name,
          bgp_route: bgproute,
          city: city,
          country: country,
          passive_dns_count: length(pas_records),
          a_record_count: length(a_records)
        }
      )
    ]
  end

  @spec build_domain_findings(String.t(), map()) :: [Finding.t()]
  defp build_domain_findings(domain, data) do
    records = Map.get(data, :records, [])

    # Extract different record types
    a_records = extract_records(records, "a")
    aaaa_records = extract_records(records, "aaaa")
    mx_records = extract_records(records, "mx")
    ns_records = extract_records(records, "ns")

    ips =
      (a_records ++ aaaa_records)
      |> Enum.map(&Map.get(&1, "rrdata"))
      |> Enum.filter(&is_binary/1)
      |> Enum.uniq()

    [
      Finding.new(
        title: "Robtex: #{domain} - #{length(ips)} IP(s)",
        snippet: build_domain_snippet(domain, ips, mx_records, ns_records),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://www.robtex.com/dns/#{domain}.html",
        metadata: %{
          provider: "robtex",
          domain: domain,
          ip_count: length(ips),
          ips: ips,
          a_records: a_records,
          aaaa_records: aaaa_records,
          mx_records: mx_records,
          ns_records: ns_records,
          total_records: length(records)
        }
      )
    ]
  end

  @spec build_asn_findings(String.t(), map()) :: [Finding.t()]
  defp build_asn_findings(asn, data) do
    records = Map.get(data, :records, [])

    # Extract network info
    networks =
      records
      |> Enum.filter(&Map.has_key?(&1, "bgproute"))
      |> Enum.map(fn r ->
        %{
          route: Map.get(r, "bgproute"),
          country: Map.get(r, "country")
        }
      end)
      |> Enum.uniq_by(& &1.route)

    asn_record = List.first(records) || %{}
    asn_name = Map.get(asn_record, "asname", "Unknown")

    [
      Finding.new(
        title: "Robtex: AS#{asn} - #{asn_name}",
        snippet: build_asn_snippet(asn, asn_name, networks),
        category: :technical,
        risk_level: :low,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://www.robtex.com/as/as#{asn}.html",
        metadata: %{
          provider: "robtex",
          asn: asn,
          asn_name: asn_name,
          network_count: length(networks),
          networks: Enum.take(networks, 50)
        }
      )
    ]
  end

  @spec extract_records(list(), String.t()) :: list()
  defp extract_records(records, record_type) do
    Enum.filter(records, &(Map.get(&1, "rrtype") == record_type))
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_ip_snippet(String.t(), list(), term(), term(), term()) :: String.t()
  defp build_ip_snippet(ip, domains, asn, asn_name, country) do
    domain_sample = Enum.take(domains, 3) |> Enum.join(", ")

    asn_str =
      if asn do
        "AS#{asn} (#{asn_name || "Unknown"})"
      else
        "Unknown ASN"
      end

    """
    IP: #{ip} (#{country || "Unknown"})
    ASN: #{asn_str}
    Domains: #{length(domains)} (#{domain_sample}#{if length(domains) > 3, do: "...", else: ""})
    """
    |> String.trim()
  end

  @spec build_domain_snippet(String.t(), list(), list(), list()) :: String.t()
  defp build_domain_snippet(_domain, ips, mx_records, ns_records) do
    ip_sample = Enum.take(ips, 2) |> Enum.join(", ")
    mx_sample = mx_records |> Enum.take(2) |> Enum.map(&Map.get(&1, "rrdata")) |> Enum.join(", ")

    """
    IPs: #{length(ips)} (#{ip_sample})
    MX: #{length(mx_records)} (#{mx_sample})
    NS: #{length(ns_records)}
    """
    |> String.trim()
  end

  @spec build_asn_snippet(String.t(), String.t(), list()) :: String.t()
  defp build_asn_snippet(asn, asn_name, networks) do
    route_sample = networks |> Enum.take(3) |> Enum.map(& &1.route) |> Enum.join(", ")

    """
    AS#{asn} - #{asn_name}
    Networks: #{length(networks)} (#{route_sample})
    """
    |> String.trim()
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec valid_asn?(String.t()) :: boolean()
  defp valid_asn?(string) do
    String.match?(string, ~r/^(AS)?\d+$/i)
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
      %{provider: :robtex, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
