defmodule PrismaticOsintSources.Adapters.Global.Elliptic do
  @moduledoc """
  Elliptic OSINT adapter for cryptocurrency compliance intelligence.

  Elliptic provides blockchain analytics for crypto compliance,
  risk assessment, and investigation.

  ## Features

  - **Risk Assessment**: Address and transaction risk scoring
  - **Entity Resolution**: Known entity identification
  - **Sanctions Screening**: Real-time sanctions checking
  - **Multi-Blockchain**: 100+ blockchains supported
  - **Investigation**: Transaction tracing and flow analysis

  ## API Documentation

  - https://developer.elliptic.co/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = Elliptic.init(api_key: "your-key")
      {:ok, findings} = Elliptic.run("bc1q...", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          api_secret: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://aml-api.elliptic.co/v2"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :elliptic

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("ELLIPTIC_API_KEY")
    api_secret = Keyword.get(opts, :api_secret) || System.get_env("ELLIPTIC_API_SECRET")

    cond do
      is_nil(api_key) or api_key == "" ->
        {:error, :missing_api_key}

      is_nil(api_secret) or api_secret == "" ->
        {:error, :missing_api_secret}

      true ->
        {:ok,
         %{
           api_key: api_key,
           api_secret: api_secret,
           base_url: Keyword.get(opts, :base_url, @default_base_url),
           timeout: Keyword.get(opts, :timeout, @default_timeout)
         }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("elliptic"),
           {:ok, subject_type, subject_value} <- parse_subject(subject),
           {:ok, data} <- analyze_subject(subject_type, subject_value, state) do
        findings = build_findings(subject_value, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Analyze a wallet address.
  """
  @spec analyze_wallet(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes analyze wallet.

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.analyze_wallet(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.analyze_wallet(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.analyze_wallet(arg_3, arg_3, %{})
    result
  """
  def analyze_wallet(blockchain, address, state) do
    url = "#{state.base_url}/wallet/synchronous"

    body = %{
      "subject" => %{
        "asset" => blockchain,
        "type" => "address",
        "hash" => address
      },
      "type" => "wallet_exposure"
    }

    post_request(url, body, state)
  end

  @doc """
  Screen a transaction.
  """
  @spec screen_transaction(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes screen transaction.

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.screen_transaction(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.screen_transaction(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Elliptic.screen_transaction(arg_3, arg_3, %{})
    result
  """
  def screen_transaction(blockchain, tx_hash, state) do
    url = "#{state.base_url}/transaction/synchronous"

    body = %{
      "subject" => %{
        "asset" => blockchain,
        "type" => "transaction",
        "hash" => tx_hash
      },
      "type" => "source_of_funds"
    }

    post_request(url, body, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec analyze_subject(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp analyze_subject(:btc_address, address, state) do
    analyze_wallet("holistic", address, state)
  end

  defp analyze_subject(:eth_address, address, state) do
    analyze_wallet("holistic", address, state)
  end

  defp analyze_subject(:tx_hash, hash, state) do
    screen_transaction("holistic", hash, state)
  end

  @spec post_request(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp post_request(url, body, state) do
    # Generate signature (simplified - in production use proper HMAC)
    timestamp = System.system_time(:second)

    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Content-Type", ~c"application/json"},
      {~c"x-access-key", String.to_charlist(state.api_key)},
      {~c"x-access-sign", String.to_charlist(generate_signature(body, timestamp, state))},
      {~c"x-access-timestamp", String.to_charlist(Integer.to_string(timestamp))},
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

      {:ok, {{_, 201, _}, _headers, resp_body}} ->
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, resp_body}} ->
        Logger.warning("Elliptic API error: #{status} - #{resp_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Elliptic HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec generate_signature(map(), integer(), state()) :: String.t()
  defp generate_signature(body, timestamp, state) do
    # HMAC-SHA256 signature
    data = Integer.to_string(timestamp) <> Jason.encode!(body)
    :crypto.mac(:hmac, :sha256, state.api_secret, data) |> Base.encode16(case: :lower)
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      # Bitcoin address
      String.match?(subject, ~r/^(1|3|bc1)[a-zA-Z0-9]{25,62}$/) ->
        {:ok, :btc_address, subject}

      # Ethereum address
      String.match?(subject, ~r/^0x[a-fA-F0-9]{40}$/) ->
        {:ok, :eth_address, subject}

      # Transaction hash (64 hex chars)
      String.match?(subject, ~r/^[a-fA-F0-9]{64}$/) ->
        {:ok, :tx_hash, subject}

      true ->
        {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{btc: address}), do: {:ok, :btc_address, address}
  defp parse_subject(%{eth: address}), do: {:ok, :eth_address, address}
  defp parse_subject(%{tx: hash}), do: {:ok, :tx_hash, hash}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(subject, data) do
    risk_score = get_in(data, ["risk_score"]) || Map.get(data, "risk_score") || 0
    cluster = Map.get(data, "cluster") || %{}
    exposures = Map.get(data, "cluster_exposures") || Map.get(data, "exposures") || []

    entity_name = Map.get(cluster, "name")
    entity_category = Map.get(cluster, "category")

    # Extract high-risk exposures
    high_risk_exposures =
      exposures
      |> Enum.filter(fn e ->
        category = Map.get(e, "category", "") |> String.downcase()
        category in ["sanctions", "darknet", "ransomware", "stolen_funds", "terrorism"]
      end)

    risk_level =
      cond do
        Enum.any?(exposures, &(Map.get(&1, "category") == "sanctions")) -> :critical
        risk_score >= 0.8 -> :critical
        match?([_ | _], high_risk_exposures) -> :high
        risk_score >= 0.6 -> :high
        risk_score >= 0.4 -> :medium
        true -> :low
      end

    [
      Finding.new(
        title: "Elliptic: #{truncate(subject, 15)}... - Risk #{round(risk_score * 100)}%",
        snippet: build_snippet(risk_score, entity_name, entity_category, exposures),
        category: :financial,
        risk_level: risk_level,
        confidence: 0.93,
        source_type: :tech_analysis,
        source_ref: "https://www.elliptic.co/",
        metadata: %{
          provider: "elliptic",
          subject: subject,
          risk_score: risk_score,
          entity_name: entity_name,
          entity_category: entity_category,
          total_received: get_in(cluster, ["total_received"]),
          total_sent: get_in(cluster, ["total_sent"]),
          first_seen: get_in(cluster, ["first_seen"]),
          last_seen: get_in(cluster, ["last_seen"]),
          exposures:
            exposures
            |> Enum.take(20)
            |> Enum.map(fn e ->
              %{
                category: Map.get(e, "category"),
                value: Map.get(e, "value"),
                direction: Map.get(e, "direction")
              }
            end),
          high_risk_exposure_count: length(high_risk_exposures),
          sanctions_exposure: Enum.any?(exposures, &(Map.get(&1, "category") == "sanctions"))
        }
      )
    ]
  end

  @spec build_snippet(float(), String.t() | nil, String.t() | nil, [map()]) :: String.t()
  defp build_snippet(risk_score, entity_name, category, exposures) do
    entity_str =
      if entity_name, do: "#{entity_name} (#{category || "Unknown"})", else: "Unknown entity"

    risk_pct = round(risk_score * 100)

    exposure_summary =
      exposures
      |> Enum.group_by(&Map.get(&1, "category"))
      |> Enum.take(3)
      |> Enum.map(fn {cat, list} -> "#{cat}: #{length(list)}" end)
      |> Enum.join(", ")

    exposure_str = if exposure_summary == "", do: "None", else: exposure_summary

    risk_indicator =
      cond do
        risk_pct >= 80 -> "🔴 CRITICAL"
        risk_pct >= 60 -> "🟠 HIGH"
        risk_pct >= 40 -> "🟡 MEDIUM"
        true -> "🟢 LOW"
      end

    """
    Risk Score: #{risk_pct}% #{risk_indicator}
    Entity: #{entity_str}
    Exposures: #{exposure_str}
    """
    |> String.trim()
  end

  @spec truncate(String.t(), integer()) :: String.t()
  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length)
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
      %{provider: :elliptic, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
