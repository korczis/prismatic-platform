defmodule PrismaticOsintSources.Adapters.Global.WaybackMachine do
  @moduledoc """
  Wayback Machine OSINT adapter for web archive intelligence.

  The Wayback Machine (Internet Archive) provides historical
  snapshots of websites for research and investigation.

  ## Features

  - **URL Search**: Find archived versions of URLs
  - **Calendar View**: Browse by date
  - **Snapshot Access**: View historical pages
  - **CDX API**: Programmatic access to index
  - **Save Page**: Request new captures

  ## API Documentation

  - https://archive.org/help/wayback_api.php
  - Rate Limits: Be respectful, public service

  ## Usage

      {:ok, state} = WaybackMachine.init([])
      {:ok, findings} = WaybackMachine.run("example.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          cdx_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://archive.org/wayback"
  @default_cdx_url "https://web.archive.org/cdx/search/cdx"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :wayback_machine

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       cdx_url: Keyword.get(opts, :cdx_url, @default_cdx_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("wayback_machine"),
           {:ok, url} <- parse_subject(subject),
           {:ok, data} <- search_snapshots(url, state) do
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
  Search for archived snapshots of a URL.
  """
  @spec search_snapshots(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search snapshots.

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.search_snapshots("https://example.com/1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.search_snapshots("https://example.com/2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.search_snapshots("https://example.com/3", %{})
    result
  """
  def search_snapshots(url, state) do
    params = "url=#{URI.encode(url)}&output=json&limit=100&collapse=timestamp:8"
    api_url = "#{state.cdx_url}?#{params}"
    get_request(api_url, state)
  end

  @doc """
  Get the most recent snapshot.
  """
  @spec get_latest(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets latest given url and given state.

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.get_latest("https://example.com/1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.get_latest("https://example.com/2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.get_latest("https://example.com/3", %{})
    {:ok, result}
  """
  def get_latest(url, state) do
    api_url = "#{state.base_url}/available?url=#{URI.encode(url)}"
    get_request(api_url, state)
  end

  @doc """
  Get calendar data (count by year/month).
  """
  @spec get_calendar(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets calendar given url and given state.

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.get_calendar("https://example.com/1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.get_calendar("https://example.com/2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.WaybackMachine.get_calendar("https://example.com/3", %{})
    {:ok, result}
  """
  def get_calendar(url, state) do
    api_url = "#{state.base_url}/__wb/calendarcaptures/2?url=#{URI.encode(url)}"
    get_request(api_url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map() | list()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0 (Research)"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        body_str = List.to_string(body)

        if String.starts_with?(body_str, "[") or String.starts_with?(body_str, "{") do
          {:ok, Jason.decode!(body_str)}
        else
          # CDX returns newline-separated data
          {:ok, parse_cdx_response(body_str)}
        end

      {:ok, {{_, 404, _}, _, _}} ->
        {:ok, %{"snapshots" => [], "count" => 0}}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Wayback Machine API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Wayback Machine HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec parse_cdx_response(String.t()) :: map()
  defp parse_cdx_response(body) do
    lines = String.split(body, "\n", trim: true)

    case lines do
      [header | data_lines] ->
        fields = String.split(header, " ")

        snapshots =
          data_lines
          |> Enum.map(fn line ->
            values = String.split(line, " ")
            Enum.zip(fields, values) |> Enum.into(%{})
          end)

        %{"snapshots" => snapshots, "count" => length(snapshots)}

      _ ->
        %{"snapshots" => [], "count" => 0}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    # Normalize URL
    url =
      subject
      |> String.trim()
      |> String.replace(~r/^https?:\/\//, "")
      |> String.replace(~r/\/$/, "")

    {:ok, url}
  end

  defp parse_subject(%{url: url}), do: parse_subject(url)
  defp parse_subject(%{domain: domain}), do: parse_subject(domain)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(url, data) do
    snapshots = Map.get(data, "snapshots") || Map.get(data, []) || []
    count = Map.get(data, "count") || length(snapshots)

    # Get date range
    timestamps =
      snapshots
      |> Enum.map(&Map.get(&1, "timestamp"))
      |> Enum.filter(& &1)
      |> Enum.sort()

    first_capture = List.first(timestamps)
    last_capture = List.last(timestamps)

    # Parse years
    years =
      timestamps
      |> Enum.map(&String.slice(&1, 0, 4))
      |> Enum.uniq()
      |> Enum.sort()

    [
      Finding.new(
        title: "Wayback Machine: #{truncate(url, 40)} - #{count} snapshots",
        snippet: build_snippet(url, count, first_capture, last_capture, years),
        category: :technical,
        risk_level: :low,
        confidence: 0.90,
        source_type: :web_archive,
        source_ref: "https://web.archive.org/web/*/#{url}",
        metadata: %{
          provider: "wayback_machine",
          url: url,
          snapshot_count: count,
          first_capture: format_timestamp(first_capture),
          last_capture: format_timestamp(last_capture),
          years_archived: years,
          year_count: length(years),
          snapshots:
            snapshots
            |> Enum.take(20)
            |> Enum.map(fn s ->
              ts = Map.get(s, "timestamp")

              %{
                timestamp: ts,
                formatted_date: format_timestamp(ts),
                status_code: Map.get(s, "statuscode"),
                mimetype: Map.get(s, "mimetype"),
                archive_url: "https://web.archive.org/web/#{ts}/#{url}"
              }
            end)
        }
      )
    ]
  end

  @spec build_snippet(String.t(), integer(), String.t() | nil, String.t() | nil, [String.t()]) ::
          String.t()
  defp build_snippet(_url, 0, _first, _last, _years) do
    "No archived snapshots found."
  end

  defp build_snippet(_url, count, first, last, years) do
    first_str = format_timestamp(first) || "Unknown"
    last_str = format_timestamp(last) || "Unknown"

    year_range =
      case years do
        [_ | _] -> "#{List.first(years)}-#{List.last(years)}"
        [] -> "Unknown"
      end

    """
    Snapshots: #{count} (#{year_range})
    First capture: #{first_str}
    Last capture: #{last_str}
    """
    |> String.trim()
  end

  @spec format_timestamp(String.t() | nil) :: String.t() | nil
  defp format_timestamp(nil), do: nil

  defp format_timestamp(ts) when byte_size(ts) >= 8 do
    year = String.slice(ts, 0, 4)
    month = String.slice(ts, 4, 2)
    day = String.slice(ts, 6, 2)
    "#{year}-#{month}-#{day}"
  end

  defp format_timestamp(_), do: nil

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
      %{provider: :wayback_machine, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
