defmodule PrismaticOsintSources.Adapters.Global.ViewDNS do
  @moduledoc """
  ViewDNS OSINT adapter for DNS and domain intelligence.

  ViewDNS provides various DNS and domain lookup tools including
  reverse IP, DNS records, WHOIS, and more.

  ## Features

  - **Reverse IP**: Find domains hosted on an IP
  - **DNS Records**: Look up DNS records
  - **WHOIS**: Domain registration information
  - **IP History**: Historical IP addresses for a domain
  - **DNS Propagation**: Check DNS propagation

  ## API Documentation

  - https://viewdns.info/api/
  - Rate Limits: Based on subscription plan

  ## Usage

      {:ok, state} = ViewDNS.init(api_key: "***REMOVED***")
      {:ok, findings} = ViewDNS.run("example.com", state)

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

  @default_base_url "https://api.viewdns.info"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :viewdns

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("VIEWDNS_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("viewdns"),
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
  Reverse IP lookup - find domains hosted on an IP.
  """
  @spec reverse_ip(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes reverse ip.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_ip(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_ip(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_ip(arg_3, %{})
    result
  """
  def reverse_ip(ip, state) do
    api_call("reverseip", %{host: ip}, state)
  end

  @doc """
  Get DNS records for a domain.
  """
  @spec dns_record(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes dns record.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.dns_record(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.dns_record(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.dns_record(arg_3, arg_3, %{})
    result
  """
  def dns_record(domain, record_type, state) do
    api_call("dnsrecord", %{domain: domain, recordtype: record_type}, state)
  end

  @doc """
  Get WHOIS information.
  """
  @spec whois(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes whois.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.whois(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.whois(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.whois(arg_3, %{})
    result
  """
  def whois(domain, state) do
    api_call("whois", %{domain: domain}, state)
  end

  @doc """
  Get IP history for a domain.
  """
  @spec ip_history(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes ip history.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.ip_history(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.ip_history(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.ip_history(arg_3, %{})
    result
  """
  def ip_history(domain, state) do
    api_call("iphistory", %{domain: domain}, state)
  end

  @doc """
  Reverse WHOIS lookup by email.
  """
  @spec reverse_whois(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes reverse whois.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_whois("user1@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_whois("user2@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_whois("user3@example.com", %{})
    result
  """
  def reverse_whois(email, state) do
    api_call("reversewhois", %{q: email}, state)
  end

  @doc """
  Find domains registered on the same name server.
  """
  @spec reverse_ns(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes reverse ns.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_ns("name_1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_ns("name_2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_ns("name_3", %{})
    result
  """
  def reverse_ns(nameserver, state) do
    api_call("reversens", %{ns: nameserver}, state)
  end

  @doc """
  Find domains hosted by the same mail server.
  """
  @spec reverse_mx(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes reverse mx.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_mx(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_mx(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.reverse_mx(arg_3, %{})
    result
  """
  def reverse_mx(mailserver, state) do
    api_call("reversemx", %{mx: mailserver}, state)
  end

  @doc """
  Get IP location information.
  """
  @spec ip_location(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes ip location.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.ip_location(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.ip_location(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.ip_location(arg_3, %{})
    result
  """
  def ip_location(ip, state) do
    api_call("iplocation", %{ip: ip}, state)
  end

  @doc """
  Check port status.
  """
  @spec port_scanner(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes port scanner.

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.port_scanner(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.port_scanner(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ViewDNS.port_scanner(arg_3, %{})
    result
  """
  def port_scanner(ip, state) do
    api_call("portscan", %{host: ip}, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec api_call(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp api_call(endpoint, params, state) do
    query = Map.merge(params, %{apikey: state.api_key, output: "json"})
    query_string = URI.encode_query(query)
    url = "#{state.base_url}/#{endpoint}/?#{query_string}"

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))
        response = Map.get(data, "response", %{})

        if Map.get(response, "error") do
          {:error, Map.get(response, "error")}
        else
          {:ok, response}
        end

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("ViewDNS API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("ViewDNS HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:ip, ip, state) do
    # For IP, do reverse IP lookup
    reverse_ip(ip, state)
  end

  defp lookup(:domain, domain, state) do
    # For domain, get IP history
    ip_history(domain, state)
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

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:ip, ip, data) do
    build_reverse_ip_findings(ip, data)
  end

  defp build_findings(:domain, domain, data) do
    build_ip_history_findings(domain, data)
  end

  @spec build_reverse_ip_findings(String.t(), map()) :: [Finding.t()]
  defp build_reverse_ip_findings(ip, data) do
    domains = Map.get(data, "domains", [])
    domain_count = Map.get(data, "domain_count", length(domains))

    if domain_count > 0 do
      [
        Finding.new(
          title: "ViewDNS: #{domain_count} Domain(s) on #{ip}",
          snippet: build_reverse_ip_snippet(domains),
          category: :technical,
          risk_level: :low,
          confidence: 0.90,
          source_type: :tech_analysis,
          source_ref: "https://viewdns.info/reverseip/?host=#{ip}",
          metadata: %{
            provider: "viewdns",
            ip: ip,
            domain_count: domain_count,
            domains: Enum.take(domains, 100),
            last_resolved: Map.get(data, "last_resolved")
          }
        )
      ]
    else
      []
    end
  end

  @spec build_ip_history_findings(String.t(), map()) :: [Finding.t()]
  defp build_ip_history_findings(domain, data) do
    records = Map.get(data, "records", [])

    case records do
      [_ | _] ->
        [
          Finding.new(
            title: "ViewDNS: #{length(records)} Historical IP(s) for #{domain}",
            snippet: build_ip_history_snippet(records),
            category: :technical,
            risk_level: :low,
            confidence: 0.90,
            source_type: :tech_analysis,
            source_ref: "https://viewdns.info/iphistory/?domain=#{domain}",
            metadata: %{
              provider: "viewdns",
              domain: domain,
              record_count: length(records),
              records:
                Enum.map(records, fn r ->
                  %{
                    ip: Map.get(r, "ip"),
                    location: Map.get(r, "location"),
                    owner: Map.get(r, "owner"),
                    last_seen: Map.get(r, "lastseen")
                  }
                end)
            }
          )
        ]

      [] ->
        []
    end
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_reverse_ip_snippet(list()) :: String.t()
  defp build_reverse_ip_snippet(domains) do
    sample =
      domains
      |> Enum.take(5)
      |> Enum.map(fn d ->
        if is_map(d), do: Map.get(d, "name", "Unknown"), else: d
      end)
      |> Enum.join(", ")

    remaining = length(domains) - 5

    if remaining > 0 do
      "#{sample} ... and #{remaining} more"
    else
      sample
    end
  end

  @spec build_ip_history_snippet(list()) :: String.t()
  defp build_ip_history_snippet(records) do
    records
    |> Enum.take(3)
    |> Enum.map(fn r ->
      ip = Map.get(r, "ip", "Unknown")
      date = Map.get(r, "lastseen", "Unknown")
      "#{ip} (#{date})"
    end)
    |> Enum.join(", ")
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
      %{provider: :viewdns, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
