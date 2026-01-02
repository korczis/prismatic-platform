defmodule PrismaticOsintSources.Adapters.Global.SSLMate do
  @moduledoc """
  SSLMate OSINT adapter for Certificate Transparency intelligence.

  SSLMate provides comprehensive Certificate Transparency log
  monitoring and certificate search capabilities.

  ## Features

  - **CT Log Search**: Search all CT logs
  - **Certificate Monitoring**: Real-time alerts
  - **Subdomain Discovery**: Via certificate SANs
  - **Issuer Analysis**: CA statistics
  - **Expiration Tracking**: Certificate lifecycle

  ## API Documentation

  - https://sslmate.com/certspotter/api/
  - Rate Limits: 100 requests/hour (free)

  ## Usage

      {:ok, state} = SSLMate.init(api_key: "your-key")
      {:ok, findings} = SSLMate.run("example.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t() | nil,
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.certspotter.com/v1"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :sslmate

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.SSLMate.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.SSLMate.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.SSLMate.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       api_key: Keyword.get(opts, :api_key) || System.get_env("SSLMATE_API_KEY"),
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.SSLMate.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SSLMate.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.SSLMate.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("sslmate"),
           {:ok, domain} <- parse_subject(subject),
           {:ok, data} <- get_issuances(domain, state) do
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
  Get certificate issuances for a domain.
  """
  @spec get_issuances(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets issuances given domain and given state.

    iex> PrismaticOsintSources.Adapters.Global.SSLMate.get_issuances(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.SSLMate.get_issuances(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.SSLMate.get_issuances(arg_3, %{})
    {:ok, result}
  """
  def get_issuances(domain, state) do
    url =
      "#{state.base_url}/issuances?domain=#{URI.encode(domain)}&include_subdomains=true&expand=dns_names&expand=issuer"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, [map()] | map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    headers =
      if state.api_key do
        [{~c"Authorization", String.to_charlist("Bearer #{state.api_key}")} | headers]
      else
        headers
      end

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("SSLMate API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("SSLMate HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    # Extract domain from URL if needed
    domain =
      subject
      |> String.trim()
      |> String.replace(~r/^https?:\/\//, "")
      |> String.replace(~r/\/.*$/, "")
      |> String.replace(~r/:.*$/, "")

    {:ok, domain}
  end

  defp parse_subject(%{domain: domain}), do: parse_subject(domain)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), [map()]) :: [Finding.t()]
  defp build_findings(domain, issuances) do
    count = length(issuances)

    # Extract unique subdomains
    all_dns_names =
      issuances
      |> Enum.flat_map(fn i -> Map.get(i, "dns_names") || [] end)
      |> Enum.uniq()
      |> Enum.sort()

    subdomains =
      all_dns_names
      |> Enum.filter(&String.ends_with?(&1, ".#{domain}"))
      |> Enum.map(&String.replace_suffix(&1, ".#{domain}", ""))
      |> Enum.filter(&(&1 != ""))
      |> Enum.uniq()

    # Analyze issuers
    issuers =
      issuances
      |> Enum.map(&get_in(&1, ["issuer", "friendly_name"]))
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    # Get date range
    dates =
      issuances
      |> Enum.map(&Map.get(&1, "not_before"))
      |> Enum.filter(& &1)
      |> Enum.sort()

    first_cert = List.first(dates)
    last_cert = List.last(dates)

    [
      Finding.new(
        title: "SSLMate: #{domain} - #{count} certificates",
        snippet: build_snippet(domain, count, subdomains, issuers),
        category: :technical,
        risk_level: :low,
        confidence: 0.93,
        source_type: :tech_analysis,
        source_ref: "https://sslmate.com/certspotter/api/",
        metadata: %{
          provider: "sslmate",
          domain: domain,
          certificate_count: count,
          subdomain_count: length(subdomains),
          subdomains: Enum.take(subdomains, 100),
          all_dns_names: Enum.take(all_dns_names, 100),
          issuers: issuers,
          first_certificate: first_cert,
          last_certificate: last_cert,
          certificates:
            issuances
            |> Enum.take(20)
            |> Enum.map(fn i ->
              %{
                id: Map.get(i, "id"),
                dns_names: Map.get(i, "dns_names"),
                issuer: get_in(i, ["issuer", "friendly_name"]),
                not_before: Map.get(i, "not_before"),
                not_after: Map.get(i, "not_after"),
                revoked: Map.get(i, "revoked", false)
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet(String.t(), integer(), [String.t()], map()) :: String.t()
  defp build_snippet(_domain, 0, _subdomains, _issuers) do
    "No certificates found in CT logs."
  end

  defp build_snippet(_domain, count, subdomains, issuers) do
    subdomain_str =
      subdomains
      |> Enum.take(5)
      |> Enum.join(", ")

    more = if length(subdomains) > 5, do: " (+#{length(subdomains) - 5} more)", else: ""

    top_issuer =
      issuers
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(1)
      |> Enum.map(fn {name, c} -> "#{name}: #{c}" end)
      |> Enum.join()

    """
    Certificates: #{count}
    Subdomains found: #{length(subdomains)} - #{subdomain_str}#{more}
    Top issuer: #{top_issuer}
    """
    |> String.trim()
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
      %{provider: :sslmate, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
