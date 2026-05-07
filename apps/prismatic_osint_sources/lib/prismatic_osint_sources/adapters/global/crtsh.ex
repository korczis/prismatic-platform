# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Global.CrtSh do
  @moduledoc """
  crt.sh OSINT adapter for Certificate Transparency logs.

  crt.sh is a web interface to a distributed database called the
  certificate transparency logs. It can be used to discover subdomains
  and certificates issued for a domain.

  ## Features

  - **Certificate Search**: Find certificates by domain
  - **Subdomain Discovery**: Extract subdomains from certificate CN/SAN
  - **Certificate Details**: Get detailed certificate information
  - **Wildcard Detection**: Identify wildcard certificates

  ## API Documentation

  - https://crt.sh/
  - Rate Limits: Fair use, no authentication required

  ## Usage

      {:ok, state} = CrtSh.init([])
      {:ok, findings} = CrtSh.run("example.com", state) # REAL:DOCTEST_OK - documentation/test example

  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-crtsh",
    name: "crt.sh",
    description: "Certificate Transparency log search for subdomain discovery",
    category: :global,
    api_style: :provider,
    input_fields: [
      # REAL:DOCTEST_OK - documentation/test example
      %{name: :query, type: :domain, label: "Domain", required: true, placeholder: "example.com"}
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["global", "certificate", "transparency", "subdomain", "crtsh"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://crt.sh"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :crtsh

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    {:ok,
     %{
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("crtsh"),
           {:ok, domain} <- extract_domain(subject),
           {:ok, certs} <- search_certificates(domain, state) do
        findings = build_findings(domain, certs)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Search for certificates by domain.
  """
  @spec search(String.t(), state(), keyword()) :: {:ok, list()} | {:error, term()}
  def search(domain, state, opts \\ []) do
    include_expired = Keyword.get(opts, :include_expired, true)
    search_certificates(domain, state, include_expired: include_expired)
  end

  @doc """
  Get certificate details by ID.
  """
  @spec get_certificate(integer(), state()) :: {:ok, map()} | {:error, term()}
  def get_certificate(cert_id, state) do
    url = "#{state.base_url}/?d=#{cert_id}&output=json"

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("crt.sh API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec search_certificates(String.t(), state(), keyword()) :: {:ok, list()} | {:error, term()}
  defp search_certificates(domain, state, opts \\ []) do
    with_circuit_breaker(
      fn ->
        include_expired = Keyword.get(opts, :include_expired, true)

        # Use wildcard search to get all subdomains
        query = "%25.#{domain}"

        exclude_param = if include_expired, do: "", else: "&exclude=expired"
        url = "#{state.base_url}/?q=#{URI.encode(query)}#{exclude_param}&output=json"

        headers = [
          {"Accept", "application/json"},
          {"User-Agent", "PrismaticOSINT/1.0"}
        ]

        case :httpc.request(
               :get,
               {String.to_charlist(url), headers},
               [timeout: state.timeout],
               []
             ) do
          {:ok, {{_, 200, _}, _headers, body}} ->
            body_str = List.to_string(body)

            if body_str == "" or body_str == "null" do
              {:ok, []}
            else
              {:ok, Jason.decode!(body_str)}
            end

          {:ok, {{_, 429, _}, _, _}} ->
            {:error, :rate_limited}

          {:ok, {{_, status, _}, _, body}} ->
            Logger.warning("crt.sh API error: #{status} - #{body}")
            {:error, {:api_error, status}}

          {:error, reason} ->
            Logger.error("crt.sh HTTP error: #{inspect(reason)}")
            {:error, {:http_error, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_domain(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_domain(subject) when is_binary(subject) do
    if valid_domain?(subject) do
      {:ok, subject}
    else
      {:error, :invalid_domain}
    end
  end

  defp extract_domain(%{domain: domain}), do: {:ok, domain}
  defp extract_domain(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), list()) :: [Finding.t()]
  defp build_findings(_domain, []) do
    []
  end

  defp build_findings(domain, certs) when is_list(certs) do
    # Extract unique subdomains from certificates
    subdomains = extract_subdomains(certs, domain)

    # Get certificate statistics
    cert_count = length(certs)
    wildcard_count = count_wildcards(certs)
    issuer_stats = get_issuer_stats(certs)

    # Recent certificates (last 30 days)
    recent_certs = get_recent_certs(certs, 30)

    main_finding = [
      Finding.new(
        title:
          "crt.sh: #{domain} - #{cert_count} Certificate(s), #{length(subdomains)} Subdomain(s)",
        snippet: build_main_snippet(certs, subdomains, issuer_stats),
        category: :technical,
        risk_level: :low,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://crt.sh/?q=#{URI.encode(domain)}",
        metadata: %{
          provider: "crtsh",
          domain: domain,
          certificate_count: cert_count,
          subdomain_count: length(subdomains),
          wildcard_count: wildcard_count,
          subdomains: Enum.take(subdomains, 100),
          issuer_stats: issuer_stats,
          recent_certs_count: length(recent_certs)
        }
      )
    ]

    # Add subdomain finding if significant
    subdomain_finding =
      case subdomains do
        [_ | _] ->
          [
            Finding.new(
              title: "crt.sh: #{length(subdomains)} Subdomain(s) for #{domain}",
              snippet: build_subdomain_snippet(subdomains),
              category: :technical,
              risk_level: :low,
              confidence: 0.95,
              source_type: :tech_analysis,
              source_ref: "https://crt.sh/?q=#{URI.encode(domain)}",
              metadata: %{
                provider: "crtsh",
                domain: domain,
                subdomains: subdomains
              }
            )
          ]

        [] ->
          []
      end

    # Add recent certificate finding if any
    recent_finding =
      case recent_certs do
        [_ | _] ->
          [
            Finding.new(
              title: "crt.sh: #{length(recent_certs)} Recent Certificate(s) (Last 30 Days)",
              snippet: build_recent_snippet(recent_certs),
              category: :technical,
              risk_level: :low,
              confidence: 0.90,
              source_type: :tech_analysis,
              source_ref: "https://crt.sh/?q=#{URI.encode(domain)}",
              metadata: %{
                provider: "crtsh",
                domain: domain,
                recent_certificates:
                  Enum.take(recent_certs, 10)
                  |> Enum.map(fn c ->
                    %{
                      id: Map.get(c, "id"),
                      issuer_name: Map.get(c, "issuer_name"),
                      common_name: Map.get(c, "common_name"),
                      not_before: Map.get(c, "not_before"),
                      not_after: Map.get(c, "not_after")
                    }
                  end)
              }
            )
          ]

        [] ->
          []
      end

    main_finding ++ subdomain_finding ++ recent_finding
  end

  # ============================================================================
  # Data Extraction Helpers
  # ============================================================================

  @spec extract_subdomains(list(), String.t()) :: list()
  defp extract_subdomains(certs, domain) do
    certs
    |> Enum.flat_map(fn cert ->
      name_value = Map.get(cert, "name_value", "")
      # Split on newlines and commas (SAN entries)
      String.split(name_value, ~r/[\n,]/)
      |> Enum.map(&String.trim/1)
      |> Enum.filter(&String.contains?(&1, domain))
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @spec count_wildcards(list()) :: integer()
  defp count_wildcards(certs) do
    certs
    |> Enum.count(fn cert ->
      name = Map.get(cert, "name_value", "")
      String.contains?(name, "*")
    end)
  end

  @spec get_issuer_stats(list()) :: map()
  defp get_issuer_stats(certs) do
    certs
    |> Enum.map(fn cert -> Map.get(cert, "issuer_name", "Unknown") end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_issuer, count} -> -count end)
    |> Enum.take(5)
    |> Map.new()
  end

  @spec get_recent_certs(list(), integer()) :: list()
  defp get_recent_certs(certs, days) do
    cutoff = DateTime.utc_now() |> DateTime.add(-days * 24 * 60 * 60, :second)

    certs
    |> Enum.filter(fn cert ->
      case Map.get(cert, "not_before") do
        nil ->
          false

        date_str ->
          case parse_cert_date(date_str) do
            {:ok, date} -> DateTime.compare(date, cutoff) == :gt
            _ -> false
          end
      end
    end)
    |> Enum.sort_by(fn cert -> Map.get(cert, "not_before", "") end, :desc)
  end

  @spec parse_cert_date(String.t()) :: {:ok, DateTime.t()} | {:error, term()}
  defp parse_cert_date(date_str) do
    # crt.sh dates are in format "2024-01-15T10:30:00.000"
    case DateTime.from_iso8601(date_str <> "Z") do
      {:ok, dt, _} -> {:ok, dt}
      _ -> {:error, :invalid_date}
    end
  rescue
    e in [RuntimeError, ArgumentError, MatchError, FunctionClauseError] ->
      Logger.warning("parse_cert_date: #{Exception.message(e)}")
      {:error, :parse_error}
  end

  # ============================================================================
  # Snippet Builders
  # ============================================================================

  @spec build_main_snippet(list(), list(), map()) :: String.t()
  defp build_main_snippet(certs, subdomains, issuer_stats) do
    cert_count = length(certs)
    subdomain_count = length(subdomains)
    wildcard_count = count_wildcards(certs)

    top_issuers =
      issuer_stats
      |> Enum.take(3)
      |> Enum.map(fn {issuer, count} -> "#{truncate_issuer(issuer)} (#{count})" end)
      |> Enum.join(", ")

    """
    Certificates: #{cert_count} (#{wildcard_count} wildcard)
    Unique Subdomains: #{subdomain_count}
    Top Issuers: #{top_issuers}
    """
    |> String.trim()
  end

  @spec build_subdomain_snippet(list()) :: String.t()
  defp build_subdomain_snippet(subdomains) do
    sample = Enum.take(subdomains, 10)
    remaining = length(subdomains) - length(sample)

    snippet = Enum.join(sample, ", ")

    if remaining > 0 do
      "#{snippet} ... and #{remaining} more"
    else
      snippet
    end
  end

  @spec build_recent_snippet(list()) :: String.t()
  defp build_recent_snippet(certs) do
    certs
    |> Enum.take(3)
    |> Enum.map(fn c ->
      cn = Map.get(c, "common_name", "Unknown")
      date = Map.get(c, "not_before", "Unknown") |> String.slice(0, 10)
      "#{cn} (#{date})"
    end)
    |> Enum.join(", ")
  end

  @spec truncate_issuer(String.t()) :: String.t()
  defp truncate_issuer(issuer) do
    # Extract organization from issuer string
    case Regex.run(~r/O=([^,]+)/, issuer) do
      [_, org] -> org
      _ -> String.slice(issuer, 0, 30)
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
      %{provider: :crtsh, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
