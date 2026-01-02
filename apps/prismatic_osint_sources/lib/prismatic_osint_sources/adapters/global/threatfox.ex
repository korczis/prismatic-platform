defmodule PrismaticOsintSources.Adapters.Global.ThreatFox do
  @moduledoc """
  ThreatFox OSINT adapter for IoC (Indicators of Compromise) intelligence.

  ThreatFox is a platform from abuse.ch where security researchers
  share IoCs associated with malware. It provides a database of IoCs
  including domains, IPs, URLs, and file hashes.

  ## Features

  - **IoC Lookup**: Query IoCs by value (IP, domain, URL, hash)
  - **Malware Search**: Search IoCs by malware family
  - **Tag Search**: Search IoCs by tag
  - **Recent IoCs**: Get recently submitted IoCs

  ## API Documentation

  - https://threatfox.abuse.ch/api/
  - Rate Limits: No authentication required, fair use expected

  ## Usage

      {:ok, state} = ThreatFox.init([])
      {:ok, findings} = ThreatFox.run("evil-domain.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://threatfox-api.abuse.ch/api/v1"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :threatfox

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.init([])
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

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("threatfox"),
           {:ok, ioc} <- extract_ioc(subject),
           {:ok, data} <- search_ioc(ioc, state) do
        findings = build_findings(ioc, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Search for an IoC by value.
  """
  @spec search(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.search(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.search(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.search(arg_3, %{})
    result
  """
  def search(ioc, state) do
    search_ioc(ioc, state)
  end

  @doc """
  Get IoC details by ID.
  """
  @spec get_ioc(integer(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets ioc given ioc id and given state.

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.get_ioc("id_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.get_ioc("id_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.get_ioc("id_3", %{})
    {:ok, result}
  """
  def get_ioc(ioc_id, state) do
    post_query(state, %{query: "ioc", id: ioc_id})
  end

  @doc """
  Search IoCs by malware family.
  """
  @spec search_malware(String.t(), state(), keyword()) :: {:ok, list()} | {:error, term()}
  @doc """
  Executes search malware.

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.search_malware(arg_1, %{}, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.search_malware(arg_2, %{}, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.search_malware(arg_3, %{}, arg_3)
    result
  """
  def search_malware(malware, state, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    post_query(state, %{query: "malwareinfo", malware: malware, limit: limit})
  end

  @doc """
  Search IoCs by tag.
  """
  @spec search_tag(String.t(), state(), keyword()) :: {:ok, list()} | {:error, term()}
  @doc """
  Executes search tag.

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.search_tag(arg_1, %{}, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.search_tag(arg_2, %{}, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.search_tag(arg_3, %{}, arg_3)
    result
  """
  def search_tag(tag, state, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    post_query(state, %{query: "taginfo", tag: tag, limit: limit})
  end

  @doc """
  Get recent IoCs.
  """
  @spec get_recent(state(), keyword()) :: {:ok, list()} | {:error, term()}
  @doc """
  Gets recent given state.

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.get_recent(%{}, arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.get_recent(%{}, arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.get_recent(%{}, arg_3)
    {:ok, result}
  """
  def get_recent(state, opts \\ []) do
    days = Keyword.get(opts, :days, 3)
    post_query(state, %{query: "get_iocs", days: days})
  end

  @doc """
  Get IoC types list.
  """
  @spec get_types(state()) :: {:ok, list()} | {:error, term()}
  @doc """
  Gets types given state.

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.get_types(%{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.get_types(%{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.ThreatFox.get_types(%{})
    {:ok, result}
  """
  def get_types(state) do
    post_query(state, %{query: "types"})
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec search_ioc(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp search_ioc(ioc, state) do
    post_query(state, %{query: "search_ioc", search_term: ioc})
  end

  @spec post_query(state(), map()) :: {:ok, map() | list()} | {:error, term()}
  defp post_query(state, params) do
    body = Jason.encode!(params)

    headers = [
      {"Content-Type", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(
           :post,
           {String.to_charlist(state.base_url), headers, ~c"application/json",
            String.to_charlist(body)},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, response_body}} ->
        data = Jason.decode!(List.to_string(response_body))
        query_status = Map.get(data, "query_status")

        case query_status do
          "ok" -> {:ok, Map.get(data, "data", data)}
          "no_result" -> {:ok, []}
          "illegal_search_term" -> {:error, :invalid_search_term}
          _ -> {:error, {:api_error, query_status}}
        end

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("ThreatFox API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("ThreatFox HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_ioc(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_ioc(subject) when is_binary(subject), do: {:ok, subject}
  defp extract_ioc(%{ioc: ioc}), do: {:ok, ioc}
  defp extract_ioc(%{ip: ip}), do: {:ok, ip}
  defp extract_ioc(%{domain: domain}), do: {:ok, domain}
  defp extract_ioc(%{url: url}), do: {:ok, url}
  defp extract_ioc(%{hash: hash}), do: {:ok, hash}
  defp extract_ioc(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), list() | map()) :: [Finding.t()]
  defp build_findings(_ioc, []), do: []

  defp build_findings(ioc, data) when is_list(data) do
    Enum.flat_map(data, fn item -> build_ioc_finding(ioc, item) end)
  end

  defp build_findings(ioc, data) when is_map(data) do
    build_ioc_finding(ioc, data)
  end

  @spec build_ioc_finding(String.t(), map()) :: [Finding.t()]
  defp build_ioc_finding(ioc, data) do
    ioc_value = Map.get(data, "ioc", ioc)
    ioc_type = Map.get(data, "ioc_type", "unknown")
    threat_type = Map.get(data, "threat_type", "unknown")
    malware = Map.get(data, "malware", "Unknown")
    malware_printable = Map.get(data, "malware_printable", malware)
    confidence_level = Map.get(data, "confidence_level", 50)
    tags = Map.get(data, "tags", [])

    risk_level = calculate_risk_level(confidence_level, threat_type)

    [
      Finding.new(
        title: "ThreatFox: #{malware_printable} IoC - #{ioc_type}",
        snippet: build_ioc_snippet(data),
        category: :technical,
        risk_level: risk_level,
        confidence: confidence_level / 100,
        source_type: :tech_analysis,
        source_ref: Map.get(data, "reference") || "https://threatfox.abuse.ch",
        metadata: %{
          provider: "threatfox",
          ioc: ioc_value,
          ioc_id: Map.get(data, "id"),
          ioc_type: ioc_type,
          ioc_type_desc: Map.get(data, "ioc_type_desc"),
          threat_type: threat_type,
          threat_type_desc: Map.get(data, "threat_type_desc"),
          malware: malware,
          malware_printable: malware_printable,
          malware_alias: Map.get(data, "malware_alias"),
          malware_malpedia: Map.get(data, "malware_malpedia"),
          confidence_level: confidence_level,
          first_seen: Map.get(data, "first_seen"),
          last_seen: Map.get(data, "last_seen"),
          reporter: Map.get(data, "reporter"),
          tags: tags,
          reference: Map.get(data, "reference"),
          credits: Map.get(data, "credits", [])
        }
      )
    ]
  end

  # ============================================================================
  # Snippet Builder
  # ============================================================================

  @spec build_ioc_snippet(map()) :: String.t()
  defp build_ioc_snippet(data) do
    ioc_type = Map.get(data, "ioc_type", "unknown")
    malware = Map.get(data, "malware_printable", "Unknown")
    threat_type = Map.get(data, "threat_type", "unknown")
    confidence = Map.get(data, "confidence_level", 0)
    first_seen = Map.get(data, "first_seen", "Unknown")
    tags = Map.get(data, "tags", []) |> Enum.take(5) |> Enum.join(", ")

    """
    Type: #{ioc_type} | Threat: #{threat_type}
    Malware: #{malware} | Confidence: #{confidence}%
    First Seen: #{first_seen}
    Tags: #{if tags == "", do: "None", else: tags}
    """
    |> String.trim()
  end

  # ============================================================================
  # Risk Calculation
  # ============================================================================

  @spec calculate_risk_level(integer(), String.t()) :: atom()
  defp calculate_risk_level(confidence, threat_type) do
    base_risk =
      case threat_type do
        "botnet_cc" -> :critical
        "payload_delivery" -> :critical
        "payload" -> :high
        "c2" -> :critical
        _ -> :high
      end

    cond do
      confidence >= 80 -> base_risk
      confidence >= 50 -> lower_risk(base_risk)
      true -> :medium
    end
  end

  @spec lower_risk(atom()) :: atom()
  defp lower_risk(:critical), do: :high
  defp lower_risk(:high), do: :medium
  defp lower_risk(_other), do: :low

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
      %{provider: :threatfox, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
