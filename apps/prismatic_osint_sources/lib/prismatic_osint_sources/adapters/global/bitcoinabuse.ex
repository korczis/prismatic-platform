defmodule PrismaticOsintSources.Adapters.Global.BitcoinAbuse do
  @moduledoc """
  BitcoinAbuse OSINT adapter for cryptocurrency scam reporting.

  BitcoinAbuse is a community-driven database of Bitcoin addresses
  used in scams, ransomware, blackmail, and other abuse.

  ## Features

  - **Address Lookup**: Check if address is reported
  - **Abuse Reports**: Detailed reports with categories
  - **Report Types**: Ransomware, sextortion, blackmail, etc.
  - **Community Data**: User-submitted reports
  - **Historical Data**: Timeline of reports

  ## API Documentation

  - https://www.bitcoinabuse.com/api-docs
  - Rate Limits: 30 requests/minute (free tier)

  ## Usage

      {:ok, state} = BitcoinAbuse.init(api_token: "***REMOVED***")
      {:ok, findings} = BitcoinAbuse.run("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_token: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://www.bitcoinabuse.com/api"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :bitcoinabuse

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.init([])
    result
  """
  def init(opts) do
    api_token = Keyword.get(opts, :api_token) || System.get_env("BITCOINABUSE_API_TOKEN")

    if is_nil(api_token) or api_token == "" do
      {:error, :missing_api_token}
    else
      {:ok,
       %{
         api_token: api_token,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("bitcoinabuse"),
           {:ok, address} <- parse_subject(subject),
           {:ok, data} <- check_address(address, state) do
        findings = build_findings(address, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Check if address has abuse reports.
  """
  @spec check_address(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Checks address given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.check_address(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.check_address(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.check_address(arg_3, %{})
    result
  """
  def check_address(address, state) do
    url = "#{state.base_url}/reports/check?address=#{address}&api_token=#{state.api_token}"
    get_request(url, state)
  end

  @doc """
  Get detailed reports for an address.
  """
  @spec get_reports(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets reports given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.get_reports(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.get_reports(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BitcoinAbuse.get_reports(arg_3, %{})
    {:ok, result}
  """
  def get_reports(address, state) do
    url = "#{state.base_url}/reports/distinct?address=#{address}&api_token=#{state.api_token}"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("BitcoinAbuse API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("BitcoinAbuse HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    # Validate Bitcoin address format
    if String.match?(subject, ~r/^(1|3|bc1)[a-zA-Z0-9]{25,62}$/) do
      {:ok, subject}
    else
      {:error, :invalid_bitcoin_address}
    end
  end

  defp parse_subject(%{address: addr}), do: parse_subject(addr)
  defp parse_subject(%{btc: addr}), do: parse_subject(addr)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(address, data) do
    count = Map.get(data, "count", 0)
    reports = Map.get(data, "reports") || []

    # Aggregate by abuse type
    abuse_types =
      reports
      |> Enum.map(&(Map.get(&1, "abuse_type_other") || Map.get(&1, "abuse_type")))
      |> Enum.filter(& &1)
      |> Enum.frequencies()

    # Get first and last report dates
    report_dates =
      reports
      |> Enum.map(&Map.get(&1, "created_at"))
      |> Enum.filter(& &1)
      |> Enum.sort()

    first_report = List.first(report_dates)
    last_report = List.last(report_dates)

    risk_level = determine_risk(count, abuse_types)

    [
      Finding.new(
        title: "BitcoinAbuse: #{truncate(address, 15)}... - #{count} reports",
        snippet: build_snippet(count, abuse_types, first_report, last_report),
        category: :financial,
        risk_level: risk_level,
        confidence: calculate_confidence(count),
        source_type: :user_report,
        source_ref: "https://www.bitcoinabuse.com/reports/#{address}",
        metadata: %{
          provider: "bitcoinabuse",
          address: address,
          report_count: count,
          abuse_types: abuse_types,
          first_report: first_report,
          last_report: last_report,
          is_reported: count > 0,
          reports:
            reports
            |> Enum.take(20)
            |> Enum.map(fn r ->
              %{
                id: Map.get(r, "id"),
                abuse_type: Map.get(r, "abuse_type_other") || Map.get(r, "abuse_type"),
                description: truncate(Map.get(r, "description"), 200),
                created_at: Map.get(r, "created_at")
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet(integer(), map(), String.t() | nil, String.t() | nil) :: String.t()
  defp build_snippet(0, _types, _first, _last) do
    "No abuse reports found for this address."
  end

  defp build_snippet(count, types, first, last) do
    top_types =
      types
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(3)
      |> Enum.map(fn {type, c} -> "#{type}: #{c}" end)
      |> Enum.join(", ")

    date_range = if first && last, do: "#{first} to #{last}", else: "Unknown"

    """
    ⚠️ ABUSE REPORTED: #{count} reports
    Types: #{top_types}
    Date range: #{date_range}
    """
    |> String.trim()
  end

  @spec determine_risk(integer(), map()) :: atom()
  defp determine_risk(0, _types), do: :low

  defp determine_risk(count, types) do
    # Check for critical abuse types
    critical_types = ["ransomware", "darknet market"]
    high_types = ["blackmail scam", "sextortion", "bitcoin tumbler"]

    has_critical =
      Enum.any?(Map.keys(types), fn t ->
        Enum.any?(critical_types, &String.contains?(String.downcase(t), &1))
      end)

    has_high =
      Enum.any?(Map.keys(types), fn t ->
        Enum.any?(high_types, &String.contains?(String.downcase(t), &1))
      end)

    cond do
      has_critical -> :critical
      count >= 10 -> :critical
      has_high -> :high
      count >= 5 -> :high
      count >= 2 -> :medium
      true -> :medium
    end
  end

  @spec calculate_confidence(integer()) :: float()
  defp calculate_confidence(0), do: 0.5
  defp calculate_confidence(count) when count >= 10, do: 0.95
  defp calculate_confidence(count) when count >= 5, do: 0.90
  defp calculate_confidence(count) when count >= 2, do: 0.80
  defp calculate_confidence(_), do: 0.70

  @spec truncate(String.t() | nil, integer()) :: String.t() | nil
  defp truncate(nil, _length), do: nil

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
      %{provider: :bitcoinabuse, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
