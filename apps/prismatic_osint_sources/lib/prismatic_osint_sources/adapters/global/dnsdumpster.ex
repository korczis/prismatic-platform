defmodule PrismaticOsintSources.Adapters.Global.DNSDumpster do
  @moduledoc """
  DNSDumpster OSINT adapter for DNS reconnaissance.

  DNSDumpster is a domain research tool that can discover hosts related
  to a domain. It finds visible hosts from the attacker's perspective.

  ## Features

  - **DNS Records**: A, AAAA, MX, NS, TXT records
  - **Subdomain Discovery**: Find subdomains via various methods
  - **Host Information**: IP addresses and hosting info
  - **MX Records**: Mail server discovery
  - **Network Mapping**: Visual network topology

  ## API Documentation

  - https://dnsdumpster.com/
  - Rate Limits: Fair use (scraping-based)

  ## Usage

      {:ok, state} = DNSDumpster.init([])
      {:ok, findings} = DNSDumpster.run("example.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.hackertarget.com"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :dnsdumpster

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.init([])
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

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("dnsdumpster"),
           {:ok, domain} <- extract_domain(subject),
           {:ok, data} <- gather_dns_data(domain, state) do
        findings = build_findings(domain, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Get DNS lookup for a domain.
  """
  @spec dns_lookup(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes dns lookup.

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.dns_lookup(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.dns_lookup(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.dns_lookup(arg_3, %{})
    result
  """
  def dns_lookup(domain, state) do
    get_request("#{state.base_url}/dnslookup/?q=#{URI.encode(domain)}", state)
  end

  @doc """
  Find subdomains for a domain.
  """
  @spec find_subdomains(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Finds subdomains given domain and given state.

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.find_subdomains(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.find_subdomains(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.find_subdomains(arg_3, %{})
    {:ok, result}
  """
  def find_subdomains(domain, state) do
    get_request("#{state.base_url}/hostsearch/?q=#{URI.encode(domain)}", state)
  end

  @doc """
  Reverse DNS lookup for an IP.
  """
  @spec reverse_dns(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes reverse dns.

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.reverse_dns(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.reverse_dns(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.reverse_dns(arg_3, %{})
    result
  """
  def reverse_dns(ip, state) do
    get_request("#{state.base_url}/reversedns/?q=#{URI.encode(ip)}", state)
  end

  @doc """
  Get zone transfer information.
  """
  @spec zone_transfer(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes zone transfer.

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.zone_transfer(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.zone_transfer(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DNSDumpster.zone_transfer(arg_3, %{})
    result
  """
  def zone_transfer(domain, state) do
    get_request("#{state.base_url}/zonetransfer/?q=#{URI.encode(domain)}", state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec gather_dns_data(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp gather_dns_data(domain, state) do
    # Gather data from multiple endpoints
    dns_result = dns_lookup(domain, state)
    subdomain_result = find_subdomains(domain, state)

    case {dns_result, subdomain_result} do
      {{:ok, dns_data}, {:ok, subdomain_data}} ->
        {:ok,
         %{
           dns_records: parse_dns_records(dns_data),
           subdomains: parse_subdomains(subdomain_data, domain)
         }}

      {{:ok, dns_data}, _} ->
        {:ok,
         %{
           dns_records: parse_dns_records(dns_data),
           subdomains: []
         }}

      {_, {:ok, subdomain_data}} ->
        {:ok,
         %{
           dns_records: [],
           subdomains: parse_subdomains(subdomain_data, domain)
         }}

      {{:error, reason}, _} ->
        {:error, reason}
    end
  end

  @spec get_request(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "text/plain"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, List.to_string(body)}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("DNSDumpster API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("DNSDumpster HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Data Parsing
  # ============================================================================

  @spec parse_dns_records(String.t()) :: list()
  defp parse_dns_records(data) do
    data
    |> String.split("\n")
    |> Enum.filter(&(String.trim(&1) != ""))
    |> Enum.map(&parse_dns_line/1)
    |> Enum.filter(&(&1 != nil))
  end

  @spec parse_dns_line(String.t()) :: map() | nil
  defp parse_dns_line(line) do
    parts = String.split(line, ~r/\s+/)

    case parts do
      [name, _ttl, _class, type | rest] ->
        %{
          name: name,
          type: type,
          value: Enum.join(rest, " ")
        }

      _ ->
        nil
    end
  end

  @spec parse_subdomains(String.t(), String.t()) :: list()
  defp parse_subdomains(data, domain) do
    data
    |> String.split("\n")
    |> Enum.filter(&(String.trim(&1) != ""))
    |> Enum.map(&String.split(&1, ","))
    |> Enum.filter(fn
      [host, _ip] when is_binary(host) -> String.contains?(host, domain)
      _ -> false
    end)
    |> Enum.map(fn
      [host, ip] -> %{hostname: String.trim(host), ip: String.trim(ip)}
      _ -> nil
    end)
    |> Enum.filter(&(&1 != nil))
    |> Enum.uniq_by(& &1.hostname)
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_domain(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_domain(subject) when is_binary(subject) do
    domain =
      subject
      |> String.replace(~r/^https?:\/\//, "")
      |> String.replace(~r/\/.*$/, "")
      |> String.downcase()

    if valid_domain?(domain) do
      {:ok, domain}
    else
      {:error, :invalid_domain}
    end
  end

  defp extract_domain(%{domain: domain}), do: extract_domain(domain)
  defp extract_domain(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(domain, data) do
    dns_records = Map.get(data, :dns_records, [])
    subdomains = Map.get(data, :subdomains, [])

    main_finding =
      if Enum.empty?(dns_records) and Enum.empty?(subdomains) do
        []
      else
        [
          Finding.new(
            title:
              "DNSDumpster: #{domain} - #{length(dns_records)} Record(s), #{length(subdomains)} Subdomain(s)",
            snippet: build_main_snippet(dns_records, subdomains),
            category: :technical,
            risk_level: :low,
            confidence: 0.90,
            source_type: :tech_analysis,
            source_ref: "https://dnsdumpster.com/",
            metadata: %{
              provider: "dnsdumpster",
              domain: domain,
              dns_record_count: length(dns_records),
              subdomain_count: length(subdomains),
              dns_records: Enum.take(dns_records, 50),
              subdomains: Enum.take(subdomains, 100),
              mx_records: Enum.filter(dns_records, &(&1.type == "MX")),
              ns_records: Enum.filter(dns_records, &(&1.type == "NS")),
              a_records: Enum.filter(dns_records, &(&1.type == "A"))
            }
          )
        ]
      end

    subdomain_finding =
      case subdomains do
        [_ | _] ->
          [
            Finding.new(
              title: "DNSDumpster: #{length(subdomains)} Subdomain(s) for #{domain}",
              snippet: build_subdomain_snippet(subdomains),
              category: :technical,
              risk_level: :low,
              confidence: 0.85,
              source_type: :tech_analysis,
              source_ref: "https://dnsdumpster.com/",
              metadata: %{
                provider: "dnsdumpster",
                domain: domain,
                subdomains: subdomains,
                unique_ips: subdomains |> Enum.map(& &1.ip) |> Enum.uniq()
              }
            )
          ]

        [] ->
          []
      end

    main_finding ++ subdomain_finding
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_main_snippet(list(), list()) :: String.t()
  defp build_main_snippet(dns_records, subdomains) do
    mx_count = Enum.count(dns_records, &(&1.type == "MX"))
    ns_count = Enum.count(dns_records, &(&1.type == "NS"))
    a_count = Enum.count(dns_records, &(&1.type == "A"))

    """
    DNS Records: #{length(dns_records)} (A: #{a_count}, MX: #{mx_count}, NS: #{ns_count})
    Subdomains: #{length(subdomains)}
    Unique IPs: #{subdomains |> Enum.map(& &1.ip) |> Enum.uniq() |> length()}
    """
    |> String.trim()
  end

  @spec build_subdomain_snippet(list()) :: String.t()
  defp build_subdomain_snippet(subdomains) do
    sample =
      subdomains
      |> Enum.take(5)
      |> Enum.map(fn s -> "#{s.hostname} (#{s.ip})" end)
      |> Enum.join(", ")

    remaining = length(subdomains) - 5

    if remaining > 0 do
      "#{sample} ... and #{remaining} more"
    else
      sample
    end
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}/)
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
      %{provider: :dnsdumpster, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
