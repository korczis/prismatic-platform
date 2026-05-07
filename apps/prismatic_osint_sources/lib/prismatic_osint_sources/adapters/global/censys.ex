# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Global.Censys do
  @moduledoc """
  Censys OSINT provider for internet-wide scanning and certificate intelligence.

  Censys provides visibility into internet assets through:
  - Host scanning (IPv4/IPv6)
  - Certificate transparency logs
  - Protocol/service detection
  - Historical data

  ## Configuration

      config :prismatic_osint_sources, :censys,
        api_id: System.get_env("CENSYS_API_ID"),
        api_secret: System.get_env("CENSYS_API_SECRET"),
        base_url: "https://search.censys.io/api",
        timeout: 30_000

  ## API Endpoints Used

  - `/v2/hosts/{ip}` - Host details
  - `/v2/hosts/search` - Host search
  - `/v2/certificates/{fingerprint}` - Certificate details
  - `/v2/certificates/search` - Certificate search

  ## Rate Limits

  - Free: 250 queries/month
  - Standard: 500 queries/month
  - Professional: Unlimited

  ## Usage

      {:ok, state} = Censys.init(api_id: "id", api_secret: "secret")
      {:ok, findings} = Censys.run("192.168.1.1", state)
      {:ok, findings} = Censys.run(%{domain: "example.com"}, state) # REAL:DOCTEST_OK - documentation/test example
      {:ok, findings} = Censys.run(%{certificate: "SHA256:..."}, state)

  ## AIAD Compliance

  - NMND Doctrine: Complete implementation, no stubs
  - Quality: Zero warnings, comprehensive error handling
  - Testing: Full test coverage required
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-censys",
    name: "Censys",
    description: "Internet-wide scanning and host discovery platform",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Search Query",
        required: true,
        placeholder: "services.http.response.html_title: example"
      }
    ],
    requires_auth: true,
    auth_env_var: "CENSYS_API_ID",
    tags: ["global", "scanning", "host", "censys", "internet"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @base_url "https://search.censys.io/api"
  @default_timeout 30_000
  @source_name "censys"

  @type state :: %{
          api_id: String.t(),
          api_secret: String.t(),
          base_url: String.t(),
          timeout: pos_integer()
        }

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_id = Keyword.get(opts, :api_id) || get_config(:api_id)
    api_secret = Keyword.get(opts, :api_secret) || get_config(:api_secret)

    cond do
      is_nil(api_id) or api_id == "" ->
        {:error, :missing_api_id}

      is_nil(api_secret) or api_secret == "" ->
        {:error, :missing_api_secret}

      true ->
        state = %{
          api_id: api_id,
          api_secret: api_secret,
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
          {:ip, ip} -> search_host(ip, state)
          {:domain, domain} -> search_by_domain(domain, state)
          {:certificate, fingerprint} -> search_certificate(fingerprint, state)
          {:query, query} -> search_query(query, state)
          {:error, reason} -> {:error, reason}
        end
      end

    emit_telemetry(result, start_time)
    result
  end

  @impl true
  @spec name() :: atom()
  def name, do: :censys

  # Private Functions

  @spec determine_query_type(String.t() | map()) ::
          {:ip, String.t()}
          | {:domain, String.t()}
          | {:certificate, String.t()}
          | {:query, String.t()}
          | {:error, term()}
  defp determine_query_type(subject) when is_binary(subject) do
    cond do
      valid_ip?(subject) -> {:ip, subject}
      valid_domain?(subject) -> {:domain, subject}
      String.starts_with?(subject, "SHA256:") -> {:certificate, subject}
      true -> {:query, subject}
    end
  end

  defp determine_query_type(%{ip: ip}) when is_binary(ip), do: {:ip, ip}
  defp determine_query_type(%{domain: domain}) when is_binary(domain), do: {:domain, domain}

  defp determine_query_type(%{certificate: cert}) when is_binary(cert),
    do: {:certificate, cert}

  defp determine_query_type(%{query: query}) when is_binary(query), do: {:query, query}
  defp determine_query_type(_), do: {:error, :invalid_subject}

  @spec search_host(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_host(ip, state) do
    url = "#{state.base_url}/v2/hosts/#{ip}"

    case make_request(url, state) do
      {:ok, %{"result" => data}} ->
        findings = parse_host_data(data, ip)
        {:ok, findings}

      {:ok, %{"error" => error}} ->
        {:error, {:api_error, error}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec search_by_domain(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_by_domain(domain, state) do
    query = "services.tls.certificates.leaf_data.names: #{domain}"
    search_query(query, state)
  end

  @spec search_certificate(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_certificate(fingerprint, state) do
    clean_fingerprint = String.replace(fingerprint, "SHA256:", "")
    url = "#{state.base_url}/v2/certificates/#{clean_fingerprint}"

    case make_request(url, state) do
      {:ok, %{"result" => data}} ->
        findings = parse_certificate_data(data, fingerprint)
        {:ok, findings}

      {:ok, %{"error" => error}} ->
        {:error, {:api_error, error}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec search_query(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_query(query, state) do
    url = "#{state.base_url}/v2/hosts/search"
    body = Jason.encode!(%{q: query, per_page: 25})

    case make_request(url, state, :post, body) do
      {:ok, %{"result" => %{"hits" => hits}}} when is_list(hits) ->
        findings =
          hits
          |> Enum.take(20)
          |> Enum.flat_map(&parse_search_hit/1)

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
      [
        Finding.new(
          title: "Censys Host Profile: #{ip}",
          snippet: build_host_snippet(data),
          category: :technical,
          risk_level: assess_host_risk(data),
          confidence: 0.94,
          source_type: :tech_analysis,
          source_ref: "https://search.censys.io/hosts/#{ip}",
          metadata: %{
            provider: "censys",
            ip: ip,
            autonomous_system: get_in(data, ["autonomous_system", "name"]),
            asn: get_in(data, ["autonomous_system", "asn"]),
            country: get_in(data, ["location", "country"]),
            city: get_in(data, ["location", "city"]),
            services_count: length(Map.get(data, "services", [])),
            last_updated: Map.get(data, "last_updated_at")
          }
        )
        | findings
      ]

    # Services
    services = Map.get(data, "services", [])

    service_findings =
      services
      |> Enum.take(10)
      |> Enum.map(fn service ->
        port = Map.get(service, "port", 0)
        service_name = Map.get(service, "service_name", "unknown")
        transport = Map.get(service, "transport_protocol", "tcp")

        Finding.new(
          title: "Service Detected: #{service_name} (#{port}/#{transport})",
          snippet: build_service_snippet(service),
          category: :technical,
          risk_level: assess_service_risk(service),
          confidence: 0.92,
          source_type: :tech_analysis,
          source_ref: "https://search.censys.io/hosts/#{ip}",
          metadata: %{
            provider: "censys",
            ip: ip,
            port: port,
            service_name: service_name,
            transport: transport,
            software: get_in(service, ["software", 0, "product"]),
            version: get_in(service, ["software", 0, "version"]),
            banner: String.slice(Map.get(service, "banner", ""), 0, 500)
          }
        )
      end)

    # TLS/Certificate findings
    tls_findings =
      services
      |> Enum.filter(&Map.has_key?(&1, "tls"))
      |> Enum.take(5)
      |> Enum.map(fn service ->
        tls = Map.get(service, "tls", %{})
        cert = get_in(tls, ["certificates", "leaf_data"]) || %{}

        Finding.new(
          title: "TLS Certificate on port #{Map.get(service, "port")}",
          snippet: build_tls_snippet(cert),
          category: :technical,
          risk_level: assess_tls_risk(tls),
          confidence: 0.90,
          source_type: :tech_analysis,
          source_ref: "https://search.censys.io/hosts/#{ip}",
          metadata: %{
            provider: "censys",
            ip: ip,
            port: Map.get(service, "port"),
            issuer: get_in(cert, ["issuer", "common_name"]),
            subject: get_in(cert, ["subject", "common_name"]),
            valid_from: get_in(cert, ["validity", "start"]),
            valid_to: get_in(cert, ["validity", "end"]),
            fingerprint: get_in(cert, ["fingerprint"])
          }
        )
      end)

    findings ++ service_findings ++ tls_findings
  end

  @spec parse_certificate_data(map(), String.t()) :: [Finding.t()]
  defp parse_certificate_data(data, fingerprint) do
    names = Map.get(data, "names", [])
    parsed = Map.get(data, "parsed", %{})

    [
      Finding.new(
        title: "Certificate Analysis: #{Enum.at(names, 0) || fingerprint}",
        snippet: build_cert_snippet(data),
        category: :technical,
        risk_level: assess_cert_risk(data),
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref:
          "https://search.censys.io/certificates/#{String.replace(fingerprint, "SHA256:", "")}",
        metadata: %{
          provider: "censys",
          fingerprint: fingerprint,
          names: names,
          issuer: get_in(parsed, ["issuer", "common_name"]),
          subject: get_in(parsed, ["subject", "common_name"]),
          valid_from: get_in(parsed, ["validity", "start"]),
          valid_to: get_in(parsed, ["validity", "end"]),
          key_algorithm: get_in(parsed, ["subject_key_info", "key_algorithm", "name"]),
          signature_algorithm: get_in(parsed, ["signature", "signature_algorithm", "name"])
        }
      )
    ]
  end

  @spec parse_search_hit(map()) :: [Finding.t()]
  defp parse_search_hit(hit) do
    ip = Map.get(hit, "ip", "unknown")
    services = Map.get(hit, "services", [])

    [
      Finding.new(
        title: "Censys Search Result: #{ip}",
        snippet: "#{length(services)} services detected on #{ip}",
        category: :technical,
        risk_level: :medium,
        confidence: 0.85,
        source_type: :tech_analysis,
        source_ref: "https://search.censys.io/hosts/#{ip}",
        metadata: %{
          provider: "censys",
          ip: ip,
          services_count: length(services),
          autonomous_system: get_in(hit, ["autonomous_system", "name"]),
          country: get_in(hit, ["location", "country"])
        }
      )
    ]
  end

  @spec build_host_snippet(map()) :: String.t()
  defp build_host_snippet(data) do
    parts = [
      "IP: #{Map.get(data, "ip", "N/A")}",
      "AS: #{get_in(data, ["autonomous_system", "name"]) || "N/A"}",
      "Country: #{get_in(data, ["location", "country"]) || "N/A"}",
      "Services: #{length(Map.get(data, "services", []))}"
    ]

    Enum.join(parts, " | ")
  end

  @spec build_service_snippet(map()) :: String.t()
  defp build_service_snippet(service) do
    software = get_in(service, ["software", 0, "product"]) || "unknown"
    version = get_in(service, ["software", 0, "version"]) || ""

    "#{Map.get(service, "service_name", "unknown")} - #{software} #{version}"
    |> String.trim()
  end

  @spec build_tls_snippet(map()) :: String.t()
  defp build_tls_snippet(cert) do
    subject = get_in(cert, ["subject", "common_name"]) || "Unknown"
    issuer = get_in(cert, ["issuer", "common_name"]) || "Unknown"
    "Subject: #{subject} | Issuer: #{issuer}"
  end

  @spec build_cert_snippet(map()) :: String.t()
  defp build_cert_snippet(data) do
    parsed = Map.get(data, "parsed", %{})
    names = Map.get(data, "names", [])

    subject = get_in(parsed, ["subject", "common_name"]) || "Unknown"
    issuer = get_in(parsed, ["issuer", "common_name"]) || "Unknown"

    "Subject: #{subject} | Issuer: #{issuer} | Names: #{length(names)}"
  end

  @spec assess_host_risk(map()) :: :low | :medium | :high | :critical
  defp assess_host_risk(data) do
    services = Map.get(data, "services", [])
    ports = Enum.map(services, &Map.get(&1, "port", 0))

    has_dangerous = Enum.any?(ports, &dangerous_port?/1)
    has_unencrypted = Enum.any?(services, &unencrypted_service?/1)
    service_count = length(services)

    cond do
      has_dangerous and has_unencrypted -> :critical
      has_dangerous -> :high
      has_unencrypted or service_count > 10 -> :medium
      true -> :low
    end
  end

  @spec assess_service_risk(map()) :: :low | :medium | :high | :critical
  defp assess_service_risk(service) do
    port = Map.get(service, "port", 0)
    has_tls = Map.has_key?(service, "tls")
    service_name = Map.get(service, "service_name", "")

    cond do
      dangerous_port?(port) and not has_tls -> :critical
      dangerous_port?(port) -> :high
      sensitive_service?(service_name) and not has_tls -> :high
      not has_tls and port in [80, 8080, 8000] -> :medium
      true -> :low
    end
  end

  @spec assess_tls_risk(map()) :: :low | :medium | :high | :critical
  defp assess_tls_risk(tls) do
    version = get_in(tls, ["version_selected"]) || ""

    cond do
      String.contains?(version, "SSL") -> :critical
      String.contains?(version, "TLSv1.0") -> :high
      String.contains?(version, "TLSv1.1") -> :medium
      true -> :low
    end
  end

  @spec assess_cert_risk(map()) :: :low | :medium | :high | :critical
  defp assess_cert_risk(data) do
    parsed = Map.get(data, "parsed", %{})
    valid_to = get_in(parsed, ["validity", "end"])

    case parse_date(valid_to) do
      {:ok, date} ->
        days_until_expiry = Date.diff(date, Date.utc_today())

        cond do
          days_until_expiry < 0 -> :critical
          days_until_expiry < 30 -> :high
          days_until_expiry < 90 -> :medium
          true -> :low
        end

      _ ->
        :medium
    end
  end

  @spec parse_date(String.t() | nil) :: {:ok, Date.t()} | :error
  defp parse_date(nil), do: :error

  defp parse_date(date_string) when is_binary(date_string) do
    case DateTime.from_iso8601(date_string) do
      {:ok, datetime, _} -> {:ok, DateTime.to_date(datetime)}
      _ -> :error
    end
  end

  @spec dangerous_port?(integer()) :: boolean()
  defp dangerous_port?(port) do
    port in [21, 23, 25, 110, 143, 445, 1433, 3306, 3389, 5432, 6379, 27_017, 11_211]
  end

  @spec unencrypted_service?(map()) :: boolean()
  defp unencrypted_service?(service) do
    service_name = Map.get(service, "service_name", "")
    has_tls = Map.has_key?(service, "tls")

    not has_tls and service_name in ["HTTP", "FTP", "TELNET", "SMTP", "POP3", "IMAP"]
  end

  @spec sensitive_service?(String.t()) :: boolean()
  defp sensitive_service?(service_name) do
    String.upcase(service_name) in [
      "MYSQL",
      "POSTGRESQL",
      "REDIS",
      "MONGODB",
      "ELASTICSEARCH",
      "MEMCACHED"
    ]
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

  @spec make_request(String.t(), state(), atom(), String.t() | nil) ::
          {:ok, map()} | {:error, term()}
  defp make_request(url, state, method \\ :get, body \\ nil) do
    with_circuit_breaker(
      fn ->
        auth = Base.encode64("#{state.api_id}:#{state.api_secret}")

        headers = [
          {"Authorization", "Basic #{auth}"},
          {"Accept", "application/json"},
          {"Content-Type", "application/json"},
          {"User-Agent", "Prismatic-OSINT/1.0"}
        ]

        request_opts = [headers: headers, receive_timeout: state.timeout]

        result =
          case method do
            :get -> Req.get(url, request_opts)
            :post -> Req.post(url, Keyword.put(request_opts, :body, body))
          end

        case result do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            case Jason.decode(body) do
              {:ok, decoded} -> {:ok, decoded}
              {:error, _} -> {:error, :invalid_json}
            end

          {:ok, %{status: 401}} ->
            {:error, :invalid_credentials}

          {:ok, %{status: 403}} ->
            {:error, :forbidden}

          {:ok, %{status: 429}} ->
            {:error, :rate_limited}

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, %Req.TransportError{reason: :timeout}} ->
            {:error, :timeout}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec get_config(atom()) :: term()
  defp get_config(key) do
    Application.get_env(:prismatic_osint_sources, :censys, [])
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
      Map.merge(metadata, %{provider: :censys, result: status})
    )

    :ok
  end
end
