defmodule PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing do
  @moduledoc """
  Google Safe Browsing OSINT adapter for URL safety checking.

  Google Safe Browsing provides real-time protection against
  phishing, malware, and unwanted software.

  ## Features

  - **URL Check**: Check if URL is malicious
  - **Threat Types**: Malware, phishing, unwanted software
  - **Platform Types**: Any, Windows, Linux, macOS, etc.
  - **Batch Check**: Multiple URLs at once
  - **Real-time**: Current threat data

  ## API Documentation

  - https://developers.google.com/safe-browsing/v4
  - Rate Limits: 10,000 requests/day (free)

  ## Usage

      {:ok, state} = GoogleSafeBrowsing.init(api_key: "your-key")
      {:ok, findings} = GoogleSafeBrowsing.run("http://malware.example.com", state)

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

  @default_base_url "https://safebrowsing.googleapis.com/v4"
  @default_timeout 30_000

  # Threat types
  @threat_types [
    "MALWARE",
    "SOCIAL_ENGINEERING",
    "UNWANTED_SOFTWARE",
    "POTENTIALLY_HARMFUL_APPLICATION"
  ]

  # Platform types
  @platform_types ["ANY_PLATFORM", "WINDOWS", "LINUX", "OSX", "ANDROID", "IOS"]

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :google_safebrowsing

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("GOOGLE_SAFEBROWSING_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("google_safebrowsing"),
           {:ok, url} <- parse_subject(subject),
           {:ok, data} <- lookup_url(url, state) do
        findings = build_findings(url, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Look up a single URL.
  """
  @spec lookup_url(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup url.

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.lookup_url("https://example.com/1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.lookup_url("https://example.com/2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.lookup_url("https://example.com/3", %{})
    result
  """
  def lookup_url(url, state) do
    lookup_urls([url], state)
  end

  @doc """
  Look up multiple URLs.
  """
  @spec lookup_urls([String.t()], state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup urls.

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.lookup_urls("https://example.com/1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.lookup_urls("https://example.com/2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleSafeBrowsing.lookup_urls("https://example.com/3", %{})
    result
  """
  def lookup_urls(urls, state) do
    api_url = "#{state.base_url}/threatMatches:find?key=#{state.api_key}"

    body = %{
      "client" => %{
        "clientId" => "prismatic-osint",
        "clientVersion" => "1.0.0"
      },
      "threatInfo" => %{
        "threatTypes" => @threat_types,
        "platformTypes" => @platform_types,
        "threatEntryTypes" => ["URL"],
        "threatEntries" =>
          urls
          |> Enum.map(fn url -> %{"url" => url} end)
      }
    }

    post_request(api_url, body, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec post_request(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp post_request(url, body, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Content-Type", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    body_json = Jason.encode!(body)

    case :httpc.request(
           :post,
           {String.to_charlist(url), headers, ~c"application/json", body_json},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, resp_body}} ->
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, 400, _}, _, resp_body}} ->
        Logger.warning("Google Safe Browsing bad request: #{resp_body}")
        {:error, :bad_request}

      {:ok, {{_, 403, _}, _, _}} ->
        {:error, :forbidden}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, resp_body}} ->
        Logger.warning("Google Safe Browsing API error: #{status} - #{resp_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Google Safe Browsing HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    # Ensure URL has protocol
    url =
      if String.starts_with?(subject, "http://") or String.starts_with?(subject, "https://") do
        subject
      else
        "http://#{subject}"
      end

    {:ok, url}
  end

  defp parse_subject(%{url: url}), do: parse_subject(url)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(url, data) do
    matches = Map.get(data, "matches") || []

    is_safe = Enum.empty?(matches)

    # Extract threat info
    threat_types =
      matches
      |> Enum.map(&Map.get(&1, "threatType"))
      |> Enum.filter(& &1)
      |> Enum.uniq()

    platforms =
      matches
      |> Enum.map(&Map.get(&1, "platformType"))
      |> Enum.filter(& &1)
      |> Enum.uniq()

    risk_level = determine_risk(threat_types)

    [
      Finding.new(
        title:
          "Safe Browsing: #{truncate(url, 40)} - #{if is_safe, do: "SAFE", else: "THREAT DETECTED"}",
        snippet: build_snippet(url, is_safe, threat_types, platforms),
        category: :threat_intelligence,
        risk_level: risk_level,
        confidence: 0.98,
        source_type: :tech_analysis,
        source_ref:
          "https://transparencyreport.google.com/safe-browsing/search?url=#{URI.encode(url)}",
        metadata: %{
          provider: "google_safebrowsing",
          url: url,
          is_safe: is_safe,
          threat_count: length(matches),
          threat_types: threat_types,
          platforms_affected: platforms,
          matches:
            matches
            |> Enum.map(fn m ->
              %{
                threat_type: Map.get(m, "threatType"),
                platform_type: Map.get(m, "platformType"),
                threat_entry_type: Map.get(m, "threatEntryType"),
                cache_duration: Map.get(m, "cacheDuration")
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet(String.t(), boolean(), [String.t()], [String.t()]) :: String.t()
  defp build_snippet(_url, true, _threats, _platforms) do
    "✅ No threats detected - URL appears safe"
  end

  defp build_snippet(_url, false, threats, platforms) do
    threat_str = Enum.join(threats, ", ")
    platform_str = Enum.join(platforms, ", ")

    """
    ⚠️ THREAT DETECTED
    Types: #{threat_str}
    Platforms: #{platform_str}
    """
    |> String.trim()
  end

  @spec determine_risk([String.t()]) :: atom()
  defp determine_risk([]), do: :low

  defp determine_risk(threats) do
    cond do
      "MALWARE" in threats -> :critical
      "SOCIAL_ENGINEERING" in threats -> :high
      "POTENTIALLY_HARMFUL_APPLICATION" in threats -> :high
      "UNWANTED_SOFTWARE" in threats -> :medium
      true -> :medium
    end
  end

  @spec truncate(String.t(), integer()) :: String.t()
  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length) <> "..."
    else
      string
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
      %{provider: :google_safebrowsing, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
