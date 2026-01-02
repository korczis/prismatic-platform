defmodule PrismaticOsintSources.Adapters.Global.AbuseIPDB do
  @moduledoc """
  AbuseIPDB OSINT adapter for IP address reputation and abuse reporting.

  AbuseIPDB is a project dedicated to helping combat the spread of hackers, spammers,
  and abusive activity on the internet by providing a central repository for webmasters,
  system administrators, and other interested parties to report and identify IP addresses
  that have been associated with malicious activity online.

  ## Features

  - **IP Check**: Check IP reputation and abuse reports
  - **IP Report**: Report abusive IP addresses
  - **Blacklist**: Access blacklisted IP addresses
  - **CIDR Check**: Check entire IP ranges

  ## API Documentation

  - https://docs.abuseipdb.com/
  - Rate Limits: 1000-3000 checks/day depending on plan

  ## Usage

      {:ok, state} = AbuseIPDB.init(api_key: "***REMOVED***")
      {:ok, findings} = AbuseIPDB.run("185.220.101.1", state)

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

  @default_base_url "https://api.abuseipdb.com/api/v2"
  @default_timeout 30_000
  @default_max_age_in_days 90

  # Abuse categories from AbuseIPDB
  @abuse_categories %{
    1 => "DNS Compromise",
    2 => "DNS Poisoning",
    3 => "Fraud Orders",
    4 => "DDoS Attack",
    5 => "FTP Brute-Force",
    6 => "Ping of Death",
    7 => "Phishing",
    8 => "Fraud VoIP",
    9 => "Open Proxy",
    10 => "Web Spam",
    11 => "Email Spam",
    12 => "Blog Spam",
    13 => "VPN IP",
    14 => "Port Scan",
    15 => "Hacking",
    16 => "SQL Injection",
    17 => "Spoofing",
    18 => "Brute-Force",
    19 => "Bad Web Bot",
    20 => "Exploited Host",
    21 => "Web App Attack",
    22 => "SSH",
    23 => "IoT Targeted"
  }

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :abuseipdb

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("ABUSEIPDB_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("abuseipdb"),
           {:ok, ip} <- extract_ip(subject),
           {:ok, data} <- check_ip(ip, state) do
        findings = build_findings(ip, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Check the reputation of an IP address.
  """
  @spec check(String.t(), state(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes check.

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.check(arg_1, %{}, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.check(arg_2, %{}, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.check(arg_3, %{}, arg_3)
    result
  """
  def check(ip, state, opts \\ []) do
    check_ip(ip, state, opts)
  end

  @doc """
  Check a CIDR range for abuse reports.
  """
  @spec check_cidr(String.t(), state(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Checks cidr given cidr and given state.

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.check_cidr("id_1", %{}, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.check_cidr("id_2", %{}, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.check_cidr("id_3", %{}, arg_3)
    result
  """
  def check_cidr(cidr, state, opts \\ []) do
    max_age = Keyword.get(opts, :max_age_in_days, @default_max_age_in_days)

    url = "#{state.base_url}/check-block?network=#{URI.encode(cidr)}&maxAgeInDays=#{max_age}"

    headers = [
      {"Key", state.api_key},
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("AbuseIPDB API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("AbuseIPDB HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @doc """
  Get the blacklist of abusive IP addresses.
  """
  @spec get_blacklist(state(), keyword()) :: {:ok, list()} | {:error, term()}
  @doc """
  Gets blacklist given state.

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.get_blacklist(%{}, arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.get_blacklist(%{}, arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.AbuseIPDB.get_blacklist(%{}, arg_3)
    {:ok, result}
  """
  def get_blacklist(state, opts \\ []) do
    confidence_minimum = Keyword.get(opts, :confidence_minimum, 90)
    limit = Keyword.get(opts, :limit, 10000)

    url =
      "#{state.base_url}/blacklist?confidenceMinimum=#{confidence_minimum}&limit=#{limit}"

    headers = [
      {"Key", state.api_key},
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))
        {:ok, Map.get(data, "data", [])}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("AbuseIPDB API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("AbuseIPDB HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # IP Check
  # ============================================================================

  @spec check_ip(String.t(), state(), keyword()) :: {:ok, map()} | {:error, term()}
  defp check_ip(ip, state, opts \\ []) do
    max_age = Keyword.get(opts, :max_age_in_days, @default_max_age_in_days)
    verbose = Keyword.get(opts, :verbose, true)

    url = "#{state.base_url}/check?ipAddress=#{ip}&maxAgeInDays=#{max_age}&verbose=#{verbose}"

    headers = [
      {"Key", state.api_key},
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))
        {:ok, Map.get(data, "data", %{})}

      {:ok, {{_, 422, _}, _, body}} ->
        error = Jason.decode!(List.to_string(body))
        {:error, {:validation_error, Map.get(error, "errors", [])}}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("AbuseIPDB API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("AbuseIPDB HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_ip(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_ip(subject) when is_binary(subject) do
    if valid_ip?(subject) do
      {:ok, subject}
    else
      {:error, :invalid_ip}
    end
  end

  defp extract_ip(%{ip: ip}), do: {:ok, ip}
  defp extract_ip(%{ipv4: ip}), do: {:ok, ip}
  defp extract_ip(%{ipv6: ip}), do: {:ok, ip}
  defp extract_ip(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(ip, data) do
    findings = []

    findings = findings ++ build_main_finding(ip, data)
    findings = findings ++ build_report_findings(ip, data)

    findings
  end

  @spec build_main_finding(String.t(), map()) :: [Finding.t()]
  defp build_main_finding(ip, data) do
    abuse_score = Map.get(data, "abuseConfidenceScore", 0)
    total_reports = Map.get(data, "totalReports", 0)
    country = Map.get(data, "countryCode", "Unknown")
    isp = Map.get(data, "isp", "Unknown")
    domain = Map.get(data, "domain", "Unknown")
    is_tor = Map.get(data, "isTor", false)
    is_public = Map.get(data, "isPublic", true)
    is_whitelisted = Map.get(data, "isWhitelisted", false)
    usage_type = Map.get(data, "usageType", "Unknown")

    risk_level = calculate_risk_level(abuse_score, total_reports, is_tor)

    [
      Finding.new(
        title: "AbuseIPDB: #{ip} - Abuse Score #{abuse_score}%",
        snippet: build_main_snippet(data),
        category: :reputation,
        risk_level: risk_level,
        confidence: calculate_confidence(total_reports, abuse_score),
        source_type: :tech_analysis,
        source_ref: "https://www.abuseipdb.com/check/#{ip}",
        metadata: %{
          provider: "abuseipdb",
          ip: ip,
          abuse_confidence_score: abuse_score,
          total_reports: total_reports,
          num_distinct_users: Map.get(data, "numDistinctUsers", 0),
          country_code: country,
          isp: isp,
          domain: domain,
          is_tor: is_tor,
          is_public: is_public,
          is_whitelisted: is_whitelisted,
          usage_type: usage_type,
          last_reported_at: Map.get(data, "lastReportedAt"),
          hostnames: Map.get(data, "hostnames", [])
        }
      )
    ]
  end

  @spec build_report_findings(String.t(), map()) :: [Finding.t()]
  defp build_report_findings(ip, data) do
    reports = Map.get(data, "reports", [])

    case reports do
      [_ | _] ->
        # Group reports by category
        category_counts =
          reports
          |> Enum.flat_map(fn r -> Map.get(r, "categories", []) end)
          |> Enum.frequencies()

        top_categories =
          category_counts
          |> Enum.sort_by(fn {_k, v} -> -v end)
          |> Enum.take(5)
          |> Enum.map(fn {cat_id, count} ->
            {Map.get(@abuse_categories, cat_id, "Unknown (#{cat_id})"), count}
          end)

        recent_reports = Enum.take(reports, 10)

        [
          Finding.new(
            title: "AbuseIPDB: #{length(reports)} Report(s) - Top Categories",
            snippet: build_reports_snippet(top_categories, recent_reports),
            category: :technical,
            risk_level: if(length(reports) > 10, do: :high, else: :medium),
            confidence: 0.90,
            source_type: :tech_analysis,
            source_ref: "https://www.abuseipdb.com/check/#{ip}",
            metadata: %{
              provider: "abuseipdb",
              ip: ip,
              total_reports: length(reports),
              top_categories: top_categories,
              recent_reports:
                Enum.map(recent_reports, fn r ->
                  %{
                    reported_at: Map.get(r, "reportedAt"),
                    categories:
                      Map.get(r, "categories", [])
                      |> Enum.map(&Map.get(@abuse_categories, &1, "Unknown")),
                    reporter_country: Map.get(r, "reporterCountryCode"),
                    comment: truncate_string(Map.get(r, "comment", ""), 100)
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

  @spec build_main_snippet(map()) :: String.t()
  defp build_main_snippet(data) do
    abuse_score = Map.get(data, "abuseConfidenceScore", 0)
    total_reports = Map.get(data, "totalReports", 0)
    distinct_users = Map.get(data, "numDistinctUsers", 0)
    country = Map.get(data, "countryCode", "Unknown")
    isp = Map.get(data, "isp", "Unknown")
    is_tor = Map.get(data, "isTor", false)
    usage_type = Map.get(data, "usageType", "Unknown")

    tor_status = if is_tor, do: " [TOR EXIT NODE]", else: ""

    """
    Abuse Confidence: #{abuse_score}%#{tor_status}
    Total Reports: #{total_reports} from #{distinct_users} users
    Location: #{country} | ISP: #{isp}
    Usage Type: #{usage_type}
    """
    |> String.trim()
  end

  @spec build_reports_snippet(list(), list()) :: String.t()
  defp build_reports_snippet(top_categories, recent_reports) do
    categories_str =
      top_categories
      |> Enum.map(fn {cat, count} -> "#{cat} (#{count})" end)
      |> Enum.join(", ")

    recent_str =
      recent_reports
      |> Enum.take(3)
      |> Enum.map(fn r ->
        date = Map.get(r, "reportedAt", "Unknown") |> String.slice(0, 10)
        country = Map.get(r, "reporterCountryCode", "??")
        "#{date} (#{country})"
      end)
      |> Enum.join(", ")

    """
    Top Categories: #{categories_str}
    Recent Reports: #{recent_str}
    """
    |> String.trim()
  end

  # ============================================================================
  # Risk & Confidence Calculations
  # ============================================================================

  @spec calculate_risk_level(integer(), integer(), boolean()) :: atom()
  defp calculate_risk_level(abuse_score, total_reports, is_tor) do
    cond do
      abuse_score >= 80 or is_tor -> :critical
      abuse_score >= 50 or total_reports > 100 -> :high
      abuse_score >= 20 or total_reports > 10 -> :medium
      true -> :low
    end
  end

  @spec calculate_confidence(integer(), integer()) :: float()
  defp calculate_confidence(total_reports, abuse_score) do
    report_factor =
      cond do
        total_reports > 100 -> 0.20
        total_reports > 50 -> 0.15
        total_reports > 10 -> 0.10
        total_reports > 0 -> 0.05
        true -> 0.0
      end

    score_factor =
      cond do
        abuse_score >= 80 -> 0.30
        abuse_score >= 50 -> 0.20
        abuse_score >= 20 -> 0.10
        true -> 0.0
      end

    min(0.50 + report_factor + score_factor, 0.99)
  end

  # ============================================================================
  # Validation Helpers
  # ============================================================================

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec truncate_string(String.t() | nil, integer()) :: String.t()
  defp truncate_string(nil, _), do: ""

  defp truncate_string(string, max_length) do
    if String.length(string) > max_length do
      String.slice(string, 0, max_length) <> "..."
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
      %{provider: :abuseipdb, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
