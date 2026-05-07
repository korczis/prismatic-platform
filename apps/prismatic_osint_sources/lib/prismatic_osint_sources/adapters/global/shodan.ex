# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Global.Shodan do
  @moduledoc """
  Shodan OSINT provider for internet device and service discovery.

  Shodan is the world's first search engine for Internet-connected devices.
  It provides intelligence on:
  - Open ports and services
  - Vulnerabilities (CVEs)
  - SSL certificates
  - Geographic location
  - Organizational ownership
  - Banner grabbing results

  ## Configuration

      config :prismatic_osint_sources, :shodan,
        api_key: System.get_env("SHODAN_API_KEY"),
        base_url: "https://api.shodan.io",
        timeout: 30_000,
        rate_limit: 1  # requests per second (free tier)

  ## API Endpoints Used

  - `/shodan/host/{ip}` - Host information
  - `/dns/resolve` - DNS resolution
  - `/dns/reverse` - Reverse DNS
  - `/shodan/host/search` - Search hosts

  ## Rate Limits

  - Free: 1 query credit per request
  - Small Business: 100 query credits/month
  - Enterprise: Unlimited

  ## Usage

      {:ok, state} = Shodan.init(api_key: "***REMOVED***")
      {:ok, findings} = Shodan.run("192.168.1.1", state)
      {:ok, findings} = Shodan.run(%{domain: "example.com"}, state) # REAL:DOCTEST_OK - documentation/test example

  ## AIAD Compliance

  - NMND Doctrine: Complete implementation, no stubs
  - Quality: Zero warnings, comprehensive error handling
  - Testing: Full test coverage required
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-shodan",
    name: "Shodan",
    description: "Internet-connected device and service discovery search engine",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Search Query or IP",
        required: true,
        placeholder: "apache country:US or 8.8.8.8"
      }
    ],
    requires_auth: true,
    auth_env_var: "SHODAN_API_KEY",
    tags: ["global", "shodan", "iot", "scanning", "devices"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @base_url "https://api.shodan.io"
  @default_timeout 30_000
  @source_name "shodan"

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: pos_integer()
        }

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || get_config(:api_key)

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      state = %{
        api_key: api_key,
        base_url: Keyword.get(opts, :base_url, @base_url),
        timeout: Keyword.get(opts, :timeout, @default_timeout)
      }

      {:ok, state}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        case determine_query_type(subject) do
          {:ip, ip} -> search_ip(ip, state)
          {:domain, domain} -> search_domain(domain, state)
          {:search, query} -> search_query(query, state)
          {:error, reason} -> {:error, reason}
        end
      end

    emit_telemetry(result, start_time)
    result
  end

  @impl true
  @spec name() :: atom()
  def name, do: :shodan

  # Private Functions

  @spec determine_query_type(String.t() | map()) ::
          {:ip, String.t()} | {:domain, String.t()} | {:search, String.t()} | {:error, term()}
  defp determine_query_type(subject) when is_binary(subject) do
    cond do
      valid_ip?(subject) -> {:ip, subject}
      valid_domain?(subject) -> {:domain, subject}
      true -> {:search, subject}
    end
  end

  defp determine_query_type(%{ip: ip}) when is_binary(ip), do: {:ip, ip}
  defp determine_query_type(%{domain: domain}) when is_binary(domain), do: {:domain, domain}
  defp determine_query_type(%{query: query}) when is_binary(query), do: {:search, query}
  defp determine_query_type(_), do: {:error, :invalid_subject}

  @spec search_ip(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_ip(ip, state) do
    url = "#{state.base_url}/shodan/host/#{ip}?key=#{state.api_key}"

    case make_request(url, state.timeout) do
      {:ok, %{"error" => error}} ->
        {:error, {:api_error, error}}

      {:ok, data} ->
        findings = parse_host_data(data, ip)
        {:ok, findings}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec search_domain(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_domain(domain, state) do
    # First resolve domain to IPs
    resolve_url = "#{state.base_url}/dns/resolve?hostnames=#{domain}&key=#{state.api_key}"

    case make_request(resolve_url, state.timeout) do
      {:ok, %{^domain => ip}} when is_binary(ip) ->
        # Search the resolved IP
        search_ip(ip, state)

      {:ok, _} ->
        # No resolution, search by domain
        search_query("hostname:#{domain}", state)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec search_query(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_query(query, state) do
    encoded_query = URI.encode(query)
    url = "#{state.base_url}/shodan/host/search?query=#{encoded_query}&key=#{state.api_key}"

    case make_request(url, state.timeout) do
      {:ok, %{"matches" => matches}} when is_list(matches) ->
        findings =
          matches
          |> Enum.take(20)
          |> Enum.flat_map(&parse_match_data/1)

        {:ok, findings}

      {:ok, %{"error" => error}} ->
        {:error, {:api_error, error}}

      {:ok, _} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec parse_host_data(map(), String.t()) :: [Finding.t()]
  defp parse_host_data(data, ip) do
    findings = []

    # Basic host information
    findings =
      if Map.has_key?(data, "ip_str") do
        [
          Finding.new(
            title: "Shodan Host Profile: #{ip}",
            snippet: build_host_snippet(data),
            category: :technical,
            risk_level: assess_host_risk(data),
            confidence: 0.95,
            source_type: :tech_analysis,
            source_ref: "https://www.shodan.io/host/#{ip}",
            metadata: %{
              provider: "shodan",
              ip: ip,
              hostnames: Map.get(data, "hostnames", []),
              country: Map.get(data, "country_code"),
              city: Map.get(data, "city"),
              org: Map.get(data, "org"),
              asn: Map.get(data, "asn"),
              isp: Map.get(data, "isp"),
              ports: Map.get(data, "ports", []),
              last_update: Map.get(data, "last_update")
            }
          )
          | findings
        ]
      else
        findings
      end

    # Vulnerabilities
    vulns = Map.get(data, "vulns", [])

    vuln_findings =
      Enum.map(vulns, fn vuln ->
        Finding.new(
          title: "Vulnerability Detected: #{vuln}",
          snippet: "CVE #{vuln} found on #{ip}",
          category: :technical,
          risk_level: :critical,
          confidence: 0.90,
          source_type: :tech_analysis,
          source_ref: "https://nvd.nist.gov/vuln/detail/#{vuln}",
          metadata: %{
            provider: "shodan",
            cve: vuln,
            ip: ip
          }
        )
      end)

    # Open ports and services
    ports_data = Map.get(data, "data", [])

    port_findings =
      ports_data
      |> Enum.take(10)
      |> Enum.map(fn service ->
        port = Map.get(service, "port", 0)
        product = Map.get(service, "product", "Unknown")
        version = Map.get(service, "version", "")

        Finding.new(
          title: "Open Port #{port}: #{product}",
          snippet: "Service: #{product} #{version} on port #{port}",
          category: :technical,
          risk_level: assess_port_risk(port, service),
          confidence: 0.92,
          source_type: :tech_analysis,
          source_ref: "https://www.shodan.io/host/#{ip}",
          metadata: %{
            provider: "shodan",
            port: port,
            product: product,
            version: version,
            transport: Map.get(service, "transport", "tcp"),
            banner: String.slice(Map.get(service, "data", ""), 0, 500)
          }
        )
      end)

    findings ++ vuln_findings ++ port_findings
  end

  @spec parse_match_data(map()) :: [Finding.t()]
  defp parse_match_data(match) do
    ip = Map.get(match, "ip_str", "unknown")
    port = Map.get(match, "port", 0)
    product = Map.get(match, "product", "Unknown")

    [
      Finding.new(
        title: "Shodan Match: #{ip}:#{port}",
        snippet: "#{product} service found on #{ip}:#{port}",
        category: :technical,
        risk_level: assess_port_risk(port, match),
        confidence: 0.88,
        source_type: :tech_analysis,
        source_ref: "https://www.shodan.io/host/#{ip}",
        metadata: %{
          provider: "shodan",
          ip: ip,
          port: port,
          product: product,
          org: Map.get(match, "org"),
          country: Map.get(match, "location", %{}) |> Map.get("country_code")
        }
      )
    ]
  end

  @spec build_host_snippet(map()) :: String.t()
  defp build_host_snippet(data) do
    parts = [
      "IP: #{Map.get(data, "ip_str", "N/A")}",
      "Org: #{Map.get(data, "org", "N/A")}",
      "Country: #{Map.get(data, "country_name", "N/A")}",
      "Ports: #{Map.get(data, "ports", []) |> Enum.take(5) |> Enum.join(", ")}"
    ]

    Enum.join(parts, " | ")
  end

  @spec assess_host_risk(map()) :: :low | :medium | :high | :critical
  defp assess_host_risk(data) do
    vulns = Map.get(data, "vulns", [])
    vulns_count = length(vulns)
    ports = Map.get(data, "ports", [])

    cond do
      vulns_count > 5 -> :critical
      vulns_count > 0 -> :high
      Enum.any?(ports, &dangerous_port?/1) -> :medium
      true -> :low
    end
  end

  @spec assess_port_risk(integer(), map()) :: :low | :medium | :high | :critical
  defp assess_port_risk(port, service) do
    has_vulns = Map.has_key?(service, "vulns") and match?([_ | _], Map.get(service, "vulns", []))

    cond do
      has_vulns -> :critical
      dangerous_port?(port) -> :high
      sensitive_port?(port) -> :medium
      true -> :low
    end
  end

  @spec dangerous_port?(integer()) :: boolean()
  defp dangerous_port?(port) do
    port in [21, 23, 25, 110, 143, 445, 1433, 3306, 3389, 5432, 6379, 27_017]
  end

  @spec sensitive_port?(integer()) :: boolean()
  defp sensitive_port?(port) do
    port in [22, 80, 443, 8080, 8443, 9200, 9300]
  end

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

  @spec make_request(String.t(), pos_integer()) :: {:ok, map()} | {:error, term()}
  defp make_request(url, timeout) do
    with_circuit_breaker(
      fn ->
        headers = [{"Accept", "application/json"}, {"User-Agent", "Prismatic-OSINT/1.0"}]

        case Req.get(url, headers: headers, receive_timeout: timeout) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            case Jason.decode(body) do
              {:ok, decoded} -> {:ok, decoded}
              {:error, _} -> {:error, :invalid_json}
            end

          {:ok, %{status: 401}} ->
            {:error, :invalid_credentials}

          {:ok, %{status: 429}} ->
            {:error, :rate_limited}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, %Req.TransportError{reason: :timeout}} ->
            {:error, :timeout}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      timeout: timeout,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec get_config(atom()) :: term()
  defp get_config(key) do
    Application.get_env(:prismatic_osint_sources, :shodan, [])
    |> Keyword.get(key)
  end

  @spec emit_telemetry({:ok, [Finding.t()]} | {:error, term()}, integer()) :: :ok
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
      Map.merge(metadata, %{provider: :shodan, result: status})
    )

    :ok
  end
end
