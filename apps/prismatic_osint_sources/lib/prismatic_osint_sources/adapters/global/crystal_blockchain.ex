defmodule PrismaticOsintSources.Adapters.Global.CrystalBlockchain do
  @moduledoc """
  Crystal Blockchain OSINT adapter for cryptocurrency compliance.

  Crystal Blockchain provides comprehensive cryptocurrency risk
  assessment and compliance tools for AML/KYC requirements.

  ## Features

  - **Risk Scoring**: Address and transaction risk assessment
  - **Entity Attribution**: Known entity identification
  - **Sanctions Screening**: OFAC and global sanctions
  - **Multi-Chain**: Bitcoin, Ethereum, and others
  - **Flow Analysis**: Fund flow visualization

  ## API Documentation

  - https://crystalblockchain.com/api-documentation/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = CrystalBlockchain.init(api_key: "your-key")
      {:ok, findings} = CrystalBlockchain.run("bc1q...", state)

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

  @default_base_url "https://apiexpert.crystalblockchain.com/monitor/v2"
  @default_timeout 30_000

  # Risk levels mapping
  @risk_levels %{
    "low" => :low,
    "medium" => :medium,
    "high" => :high,
    "critical" => :critical,
    "severe" => :critical
  }

  # High-risk categories
  @high_risk_categories [
    "darknet_market",
    "ransomware",
    "sanctions",
    "stolen_funds",
    "terrorist_financing",
    "fraud"
  ]

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :crystal_blockchain

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("CRYSTAL_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("crystal_blockchain"),
           {:ok, asset, address} <- parse_subject(subject),
           {:ok, data} <- analyze_address(asset, address, state) do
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
  Analyze a cryptocurrency address for risk.
  """
  @spec analyze_address(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes analyze address.

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.analyze_address(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.analyze_address(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.analyze_address(arg_3, arg_3, %{})
    result
  """
  def analyze_address(asset, address, state) do
    url = "#{state.base_url}/addresses/#{String.downcase(asset)}/#{address}/risk-assessment"

    case post_request(url, %{}, state) do
      {:ok, data} -> {:ok, data}
      {:error, :not_found} -> {:ok, %{"risk_score" => 0, "signals" => []}}
      error -> error
    end
  end

  @doc """
  Get address entity information.
  """
  @spec get_entity(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets entity given asset and given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.get_entity(arg_1, arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.get_entity(arg_2, arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CrystalBlockchain.get_entity(arg_3, arg_3, %{})
    {:ok, result}
  """
  def get_entity(asset, address, state) do
    url = "#{state.base_url}/addresses/#{String.downcase(asset)}/#{address}/entity"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"X-Auth-Apikey", String.to_charlist(state.api_key)},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Crystal Blockchain API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Crystal Blockchain HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @spec post_request(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp post_request(url, body, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Content-Type", ~c"application/json"},
      {~c"X-Auth-Apikey", String.to_charlist(state.api_key)},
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
        Logger.warning("Crystal Blockchain API error: #{status} - #{resp_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Crystal Blockchain HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      # Bitcoin address
      String.match?(subject, ~r/^(1|3|bc1)[a-zA-Z0-9]{25,62}$/) ->
        {:ok, "btc", subject}

      # Ethereum address
      String.match?(subject, ~r/^0x[a-fA-F0-9]{40}$/) ->
        {:ok, "eth", subject}

      true ->
        {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{btc: address}), do: {:ok, "btc", address}
  defp parse_subject(%{eth: address}), do: {:ok, "eth", address}
  defp parse_subject(%{address: address, asset: asset}), do: {:ok, asset, address}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(address, data) do
    risk_score = Map.get(data, "risk_score", 0)
    risk_level_str = Map.get(data, "risk_level", "low") |> String.downcase()
    signals = Map.get(data, "signals") || []
    entity = Map.get(data, "entity") || %{}

    entity_name = Map.get(entity, "name")
    entity_category = Map.get(entity, "category")

    # Extract signal categories
    signal_categories =
      signals
      |> Enum.map(&Map.get(&1, "category"))
      |> Enum.filter(& &1)
      |> Enum.uniq()

    has_high_risk =
      Enum.any?(signal_categories, fn cat ->
        String.downcase(cat) in @high_risk_categories
      end)

    risk_level =
      cond do
        has_high_risk -> :critical
        risk_score >= 80 -> :critical
        risk_score >= 60 -> :high
        risk_score >= 40 -> :medium
        true -> Map.get(@risk_levels, risk_level_str, :low)
      end

    [
      Finding.new(
        title: "Crystal: #{truncate(address, 15)}... - Risk Score #{risk_score}",
        snippet: build_snippet(risk_score, entity_name, entity_category, signal_categories),
        category: :financial,
        risk_level: risk_level,
        confidence: 0.94,
        source_type: :tech_analysis,
        source_ref: "https://crystalblockchain.com/",
        metadata: %{
          provider: "crystal_blockchain",
          address: address,
          risk_score: risk_score,
          risk_level: risk_level_str,
          entity_name: entity_name,
          entity_category: entity_category,
          signal_categories: signal_categories,
          signals:
            signals
            |> Enum.take(20)
            |> Enum.map(fn s ->
              %{
                category: Map.get(s, "category"),
                name: Map.get(s, "name"),
                risk_contribution: Map.get(s, "risk_contribution"),
                description: Map.get(s, "description")
              }
            end),
          sanctions_match: Enum.any?(signal_categories, &(&1 == "sanctions")),
          darknet_exposure: Enum.any?(signal_categories, &(&1 == "darknet_market")),
          ransomware_exposure: Enum.any?(signal_categories, &(&1 == "ransomware"))
        }
      )
    ]
  end

  @spec build_snippet(integer(), String.t() | nil, String.t() | nil, [String.t()]) :: String.t()
  defp build_snippet(risk_score, entity_name, category, signals) do
    entity_str =
      if entity_name, do: "#{entity_name} (#{category || "Unknown"})", else: "Unknown entity"

    signals_str =
      if Enum.empty?(signals) do
        "None detected"
      else
        signals |> Enum.take(3) |> Enum.join(", ")
      end

    risk_indicator =
      cond do
        risk_score >= 80 -> "🔴 CRITICAL"
        risk_score >= 60 -> "🟠 HIGH"
        risk_score >= 40 -> "🟡 MEDIUM"
        true -> "🟢 LOW"
      end

    """
    Risk Score: #{risk_score}/100 #{risk_indicator}
    Entity: #{entity_str}
    Signals: #{signals_str}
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
      %{provider: :crystal_blockchain, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
