# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Global.URLScan do
  @moduledoc """
  URLScan.io OSINT provider for website scanning and analysis.

  URLScan.io provides comprehensive website security analysis:
  - Screenshot capture
  - DOM inspection
  - Network request analysis
  - Certificate analysis
  - Technology detection
  - Malicious content detection

  ## Configuration

      config :prismatic_osint_sources, :urlscan,
        api_key: System.get_env("URLSCAN_API_KEY"),
        base_url: "https://urlscan.io/api/v1",
        timeout: 60_000

  ## API Endpoints Used

  - `/scan/` - Submit URL for scanning
  - `/result/{uuid}/` - Get scan result
  - `/search/` - Search historical scans
  - `/dom/{uuid}/` - Get DOM content

  ## Rate Limits

  - Free: 50 scans/day, 5,000 searches/day
  - Premium: Higher limits

  ## Usage

      {:ok, state} = URLScan.init(api_key: "***REMOVED***")
      {:ok, findings} = URLScan.run("https://example.com", state)
      {:ok, findings} = URLScan.run(%{url: "https://example.com"}, state)
      {:ok, findings} = URLScan.run(%{domain: "example.com"}, state) # REAL:DOCTEST_OK - documentation/test example
      {:ok, findings} = URLScan.run(%{uuid: "result-uuid"}, state)

  ## AIAD Compliance

  - NMND Doctrine: Complete implementation, no stubs
  - Quality: Zero warnings, comprehensive error handling
  - Testing: Full test coverage required
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-urlscan",
    name: "urlscan.io",
    description: "URL scanning and website analysis service",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :url,
        label: "URL",
        required: true,
        placeholder: "https://example.com"
      }
    ],
    requires_auth: true,
    auth_env_var: "URLSCAN_API_KEY",
    tags: ["global", "url", "scan", "website", "analysis"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @base_url "https://urlscan.io/api/v1"
  @default_timeout 60_000
  @source_name "urlscan"
  @poll_interval 5_000
  @max_poll_attempts 24

  @type state :: %{
          api_key: String.t() | nil,
          base_url: String.t(),
          timeout: pos_integer()
        }

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || get_config(:api_key)

    state = %{
      api_key: api_key,
      base_url: Keyword.get(opts, :base_url, @base_url),
      timeout: Keyword.get(opts, :timeout, @default_timeout)
    }

    {:ok, state}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        case determine_query_type(subject) do
          {:url, url} -> scan_url(url, state)
          {:domain, domain} -> search_domain(domain, state)
          {:uuid, uuid} -> get_result(uuid, state)
          {:search, query} -> search_scans(query, state)
          {:error, reason} -> {:error, reason}
        end
      end

    emit_telemetry(result, start_time)
    result
  end

  @impl true
  @spec name() :: atom()
  def name, do: :urlscan

  # Private Functions

  @spec determine_query_type(String.t() | map()) ::
          {:url, String.t()}
          | {:domain, String.t()}
          | {:uuid, String.t()}
          | {:search, String.t()}
          | {:error, term()}
  defp determine_query_type(subject) when is_binary(subject) do
    cond do
      valid_url?(subject) -> {:url, subject}
      valid_uuid?(subject) -> {:uuid, subject}
      valid_domain?(subject) -> {:domain, subject}
      true -> {:search, subject}
    end
  end

  defp determine_query_type(%{url: url}) when is_binary(url), do: {:url, url}
  defp determine_query_type(%{domain: domain}) when is_binary(domain), do: {:domain, domain}
  defp determine_query_type(%{uuid: uuid}) when is_binary(uuid), do: {:uuid, uuid}
  defp determine_query_type(%{search: query}) when is_binary(query), do: {:search, query}
  defp determine_query_type(_), do: {:error, :invalid_subject}

  @spec scan_url(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp scan_url(url, state) do
    if is_nil(state.api_key) or state.api_key == "" do
      search_domain(extract_domain(url), state)
    else
      case submit_scan(url, state) do
        {:ok, %{"uuid" => uuid}} ->
          case poll_for_result(uuid, state, 0) do
            {:ok, result} ->
              findings = parse_scan_result(result, url)
              {:ok, findings}

            {:error, reason} ->
              {:error, reason}
          end

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @spec submit_scan(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp submit_scan(url, state) do
    with_circuit_breaker(
      fn ->
        api_url = "#{state.base_url}/scan/"

        headers = [
          {"API-Key", state.api_key},
          {"Content-Type", "application/json"},
          {"User-Agent", "Prismatic-OSINT/1.0"}
        ]

        body = Jason.encode!(%{url: url, visibility: "public"})

        case Req.post(api_url, headers: headers, body: body, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec poll_for_result(String.t(), state(), integer()) :: {:ok, map()} | {:error, term()}
  defp poll_for_result(uuid, _state, attempts) when attempts >= @max_poll_attempts do
    {:error, {:timeout, "Scan #{uuid} did not complete in time"}}
  end

  defp poll_for_result(uuid, state, attempts) do
    case get_result_internal(uuid, state) do
      {:ok, result} ->
        {:ok, result}

      {:error, :not_ready} ->
        # Use receive/after pattern for non-blocking delay instead of blocking timer.sleep
        receive do
        after
          @poll_interval -> :ok
        end

        poll_for_result(uuid, state, attempts + 1)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_result(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp get_result(uuid, state) do
    case get_result_internal(uuid, state) do
      {:ok, result} ->
        url = get_in(result, ["page", "url"]) || "unknown"
        findings = parse_scan_result(result, url)
        {:ok, findings}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_result_internal(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_result_internal(uuid, state) do
    with_circuit_breaker(
      fn ->
        url = "#{state.base_url}/result/#{uuid}/"

        headers = [
          {"Accept", "application/json"},
          {"User-Agent", "Prismatic-OSINT/1.0"}
        ]

        case Req.get(url, headers: headers, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: 404}} ->
            {:error, :not_ready}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec search_domain(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_domain(domain, state) do
    search_scans("domain:#{domain}", state)
  end

  @spec search_scans(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_scans(query, state) do
    with_circuit_breaker(
      fn ->
        url = "#{state.base_url}/search/?q=#{URI.encode(query)}&size=20"

        headers = [
          {"Accept", "application/json"},
          {"User-Agent", "Prismatic-OSINT/1.0"}
        ]

        case Req.get(url, headers: headers, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: %{"results" => results}}} when is_list(results) ->
            findings =
              results
              |> Enum.take(15)
              |> Enum.flat_map(&parse_search_result/1)

            {:ok, findings}

          {:ok, %{status: 200, body: _}} ->
            {:ok, []}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec parse_scan_result(map(), String.t()) :: [Finding.t()]
  defp parse_scan_result(result, url) do
    task = Map.get(result, "task", %{})
    page = Map.get(result, "page", %{})
    lists = Map.get(result, "lists", %{})
    stats = Map.get(result, "stats", %{})
    verdicts = Map.get(result, "verdicts", %{})
    data = Map.get(result, "data", %{})

    # Main scan finding
    main_finding =
      Finding.new(
        title: "URLScan Analysis: #{truncate_url(url)}",
        snippet: build_scan_snippet(result),
        category: :technical,
        risk_level: assess_scan_risk(verdicts, lists),
        confidence: 0.94,
        source_type: :tech_analysis,
        source_ref: Map.get(task, "reportURL", "https://urlscan.io"),
        metadata: %{
          provider: "urlscan",
          url: url,
          uuid: Map.get(task, "uuid"),
          domain: Map.get(task, "domain"),
          time: Map.get(task, "time"),
          screenshot: Map.get(task, "screenshotURL"),
          status_code: Map.get(page, "status"),
          title: Map.get(page, "title"),
          server: Map.get(page, "server"),
          mime_type: Map.get(page, "mimeType"),
          ip: Map.get(page, "ip"),
          country: Map.get(page, "country"),
          city: Map.get(page, "city"),
          asn: Map.get(page, "asn"),
          asnname: Map.get(page, "asnname"),
          tls_issuer: get_in(page, ["tlsIssuer"]),
          tls_valid_days: get_in(page, ["tlsValidDays"]),
          requests_count: Map.get(stats, "requests"),
          ips_count: Map.get(stats, "ips"),
          countries_count: Map.get(stats, "countries"),
          data_length: Map.get(stats, "dataLength"),
          encoded_data_length: Map.get(stats, "encodedDataLength"),
          malicious: get_in(verdicts, ["overall", "malicious"]),
          score: get_in(verdicts, ["overall", "score"])
        }
      )

    # Technology detection
    tech_findings = parse_technologies(data, url, task)

    # IP/Domain findings from lists
    ip_findings = parse_ip_list(lists, url)

    # Certificate findings
    cert_findings = parse_certificates(data, url)

    # Verdict findings
    verdict_findings = parse_verdicts(verdicts, url)

    [main_finding | tech_findings ++ ip_findings ++ cert_findings ++ verdict_findings]
  end

  @spec parse_search_result(map()) :: [Finding.t()]
  defp parse_search_result(result) do
    task = Map.get(result, "task", %{})
    page = Map.get(result, "page", %{})
    stats = Map.get(result, "stats", %{})

    url = Map.get(task, "url", "unknown")

    [
      Finding.new(
        title: "URLScan Result: #{truncate_url(url)}",
        snippet: build_search_snippet(result),
        category: :technical,
        risk_level: :low,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: Map.get(task, "reportURL", "https://urlscan.io"),
        metadata: %{
          provider: "urlscan",
          url: url,
          uuid: Map.get(task, "uuid"),
          domain: Map.get(task, "domain"),
          time: Map.get(task, "time"),
          screenshot: Map.get(task, "screenshotURL"),
          status_code: Map.get(page, "status"),
          title: Map.get(page, "title"),
          server: Map.get(page, "server"),
          ip: Map.get(page, "ip"),
          country: Map.get(page, "country"),
          asn: Map.get(page, "asn"),
          requests_count: Map.get(stats, "requests")
        }
      )
    ]
  end

  @spec parse_technologies(map(), String.t(), map()) :: [Finding.t()]
  defp parse_technologies(data, url, task) do
    requests = Map.get(data, "requests", [])

    # Extract technologies from responses
    technologies =
      requests
      |> Enum.flat_map(fn req ->
        response = Map.get(req, "response", %{})
        headers = Map.get(response, "headers", %{})

        [
          Map.get(headers, "server"),
          Map.get(headers, "x-powered-by"),
          Map.get(headers, "x-aspnet-version"),
          Map.get(headers, "x-generator")
        ]
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()
      |> Enum.take(10)

    if Enum.empty?(technologies) do
      []
    else
      [
        Finding.new(
          title: "Technologies Detected",
          snippet: Enum.join(technologies, ", "),
          category: :technical,
          risk_level: :low,
          confidence: 0.90,
          source_type: :tech_analysis,
          source_ref: Map.get(task, "reportURL", "https://urlscan.io"),
          metadata: %{
            provider: "urlscan",
            url: url,
            technologies: technologies
          }
        )
      ]
    end
  end

  @spec parse_ip_list(map(), String.t()) :: [Finding.t()]
  defp parse_ip_list(lists, url) do
    ips = Map.get(lists, "ips", [])

    if length(ips) > 5 do
      [
        Finding.new(
          title: "IP Addresses Contacted",
          snippet:
            "#{length(ips)} unique IPs contacted: #{Enum.take(ips, 3) |> Enum.join(", ")}...",
          category: :technical,
          risk_level: :low,
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://urlscan.io",
          metadata: %{
            provider: "urlscan",
            url: url,
            ip_count: length(ips),
            ips: Enum.take(ips, 20)
          }
        )
      ]
    else
      []
    end
  end

  @spec parse_certificates(map(), String.t()) :: [Finding.t()]
  defp parse_certificates(data, url) do
    requests = Map.get(data, "requests", [])

    certs =
      requests
      |> Enum.map(&get_in(&1, ["response", "securityDetails"]))
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq_by(&Map.get(&1, "subjectName"))
      |> Enum.take(3)

    Enum.map(certs, fn cert ->
      Finding.new(
        title: "TLS Certificate: #{Map.get(cert, "subjectName", "Unknown")}",
        snippet: build_cert_snippet(cert),
        category: :technical,
        risk_level: assess_cert_risk(cert),
        confidence: 0.92,
        source_type: :tech_analysis,
        source_ref: "https://urlscan.io",
        metadata: %{
          provider: "urlscan",
          url: url,
          subject: Map.get(cert, "subjectName"),
          issuer: Map.get(cert, "issuer"),
          protocol: Map.get(cert, "protocol"),
          valid_from: Map.get(cert, "validFrom"),
          valid_to: Map.get(cert, "validTo"),
          key_exchange: Map.get(cert, "keyExchange"),
          cipher: Map.get(cert, "cipher")
        }
      )
    end)
  end

  @spec parse_verdicts(map(), String.t()) :: [Finding.t()]
  defp parse_verdicts(verdicts, url) do
    overall = Map.get(verdicts, "overall", %{})
    malicious = Map.get(overall, "malicious", false)
    score = Map.get(overall, "score", 0)
    categories = Map.get(overall, "categories", [])
    brands = Map.get(overall, "brands", [])

    if malicious or score > 0 do
      [
        Finding.new(
          title: "URLScan Verdict: #{if malicious, do: "MALICIOUS", else: "Suspicious"}",
          snippet: build_verdict_snippet(verdicts),
          category: :technical,
          risk_level: if(malicious, do: :critical, else: :medium),
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://urlscan.io",
          metadata: %{
            provider: "urlscan",
            url: url,
            malicious: malicious,
            score: score,
            categories: categories,
            brands: brands,
            urlscan_verdict: Map.get(verdicts, "urlscan", %{}),
            community_verdict: Map.get(verdicts, "community", %{})
          }
        )
      ]
    else
      []
    end
  end

  @spec build_scan_snippet(map()) :: String.t()
  defp build_scan_snippet(result) do
    page = Map.get(result, "page", %{})
    stats = Map.get(result, "stats", %{})
    verdicts = Map.get(result, "verdicts", %{})

    status = Map.get(page, "status", "Unknown")
    requests = Map.get(stats, "requests", 0)
    malicious = get_in(verdicts, ["overall", "malicious"])

    verdict_text = if malicious, do: " | ⚠ MALICIOUS", else: ""

    "Status: #{status} | #{requests} requests#{verdict_text}"
  end

  @spec build_search_snippet(map()) :: String.t()
  defp build_search_snippet(result) do
    task = Map.get(result, "task", %{})
    page = Map.get(result, "page", %{})

    domain = Map.get(task, "domain", "Unknown")
    title = Map.get(page, "title", "Untitled")
    time = Map.get(task, "time", "Unknown")

    "#{domain} - #{truncate_string(title, 30)} (#{time})"
  end

  @spec build_cert_snippet(map()) :: String.t()
  defp build_cert_snippet(cert) do
    issuer = Map.get(cert, "issuer", "Unknown")
    protocol = Map.get(cert, "protocol", "Unknown")

    "Issuer: #{issuer} | Protocol: #{protocol}"
  end

  @spec build_verdict_snippet(map()) :: String.t()
  defp build_verdict_snippet(verdicts) do
    overall = Map.get(verdicts, "overall", %{})
    score = Map.get(overall, "score", 0)
    categories = Map.get(overall, "categories", [])

    category_text =
      if Enum.empty?(categories), do: "", else: " | Categories: #{Enum.join(categories, ", ")}"

    "Score: #{score}#{category_text}"
  end

  @spec assess_scan_risk(map(), map()) :: :low | :medium | :high | :critical
  defp assess_scan_risk(verdicts, _lists) do
    overall = Map.get(verdicts, "overall", %{})
    malicious = Map.get(overall, "malicious", false)
    score = Map.get(overall, "score", 0)

    cond do
      malicious -> :critical
      score >= 50 -> :high
      score >= 20 -> :medium
      score > 0 -> :low
      true -> :low
    end
  end

  @spec assess_cert_risk(map()) :: :low | :medium | :high | :critical
  defp assess_cert_risk(cert) do
    protocol = Map.get(cert, "protocol", "")
    valid_to = Map.get(cert, "validTo")

    is_expired =
      case valid_to do
        nil -> false
        timestamp -> timestamp < System.system_time(:second)
      end

    cond do
      is_expired -> :critical
      String.contains?(protocol, "TLS 1.0") -> :high
      String.contains?(protocol, "TLS 1.1") -> :medium
      true -> :low
    end
  end

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(url) do
    uri = URI.parse(url)
    uri.host || url
  end

  @spec truncate_url(String.t()) :: String.t()
  defp truncate_url(url) when byte_size(url) > 50 do
    "#{String.slice(url, 0, 50)}..."
  end

  defp truncate_url(url), do: url

  @spec truncate_string(String.t() | nil, integer()) :: String.t()
  defp truncate_string(nil, _), do: ""

  defp truncate_string(string, max) when byte_size(string) > max do
    "#{String.slice(string, 0, max)}..."
  end

  defp truncate_string(string, _), do: string

  @spec valid_url?(String.t()) :: boolean()
  defp valid_url?(string) do
    String.starts_with?(string, "http://") or String.starts_with?(string, "https://")
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec valid_uuid?(String.t()) :: boolean()
  defp valid_uuid?(string) do
    String.match?(string, ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i)
  end

  @spec get_config(atom()) :: term()
  defp get_config(key) do
    Application.get_env(:prismatic_osint_sources, :urlscan, [])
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
      Map.merge(metadata, %{provider: :urlscan, result: status})
    )

    :ok
  end
end
