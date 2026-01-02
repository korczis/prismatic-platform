defmodule PrismaticOsintSources.Adapters.Global.Chainalysis do
  @moduledoc """
  Chainalysis OSINT adapter for blockchain compliance intelligence.

  Chainalysis provides cryptocurrency risk assessment including
  sanctions screening, entity identification, and transaction analysis.

  ## Features

  - **Address Screening**: Risk assessment and sanctions check
  - **Entity Identification**: Identify known entities
  - **Transaction Monitoring**: Real-time transaction analysis
  - **Risk Categories**: Darknet, ransomware, sanctions, etc.
  - **Multi-Chain**: BTC, ETH, and other blockchains

  ## API Documentation

  - https://docs.chainalysis.com/
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = Chainalysis.init(api_key: "your-key")
      {:ok, findings} = Chainalysis.run("bc1q...", state)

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

  @default_base_url "https://api.chainalysis.com/api"
  @default_timeout 30_000

  # Risk categories
  @high_risk_categories [
    "darknet market",
    "ransomware",
    "sanctions",
    "stolen funds",
    "terrorism financing",
    "child abuse material"
  ]

  @medium_risk_categories [
    "mixer",
    "high risk exchange",
    "gambling",
    "scam"
  ]

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :chainalysis

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("CHAINALYSIS_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("chainalysis"),
           {:ok, asset, address} <- parse_subject(subject),
           {:ok, data} <- screen_address(asset, address, state) do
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
  Screen an address for risk.
  """
  @spec screen_address(String.t(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes screen address.

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.screen_address(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.screen_address(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.screen_address(arg_3, arg_3, %{})
    result
  """
  def screen_address(asset, address, state) do
    url = "#{state.base_url}/kyt/v2/users/#{address}/summary?asset=#{asset}"

    headers = [
      {"Accept", "application/json"},
      {"Token", state.api_key},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 404, _}, _, _}} ->
        # Address not found - return empty result
        {:ok, %{"risk" => "unknown", "cluster" => nil}}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Chainalysis API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Chainalysis HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  @doc """
  Register a transfer for monitoring.
  """
  @spec register_transfer(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes register transfer.

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.register_transfer(arg_1, arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.register_transfer(arg_2, arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Chainalysis.register_transfer(arg_3, arg_3, %{})
    result
  """
  def register_transfer(asset, transfer, state) do
    url = "#{state.base_url}/kyt/v2/transfers"

    headers = [
      {"Accept", "application/json"},
      {"Content-Type", "application/json"},
      {"Token", state.api_key}
    ]

    body = Jason.encode!(Map.put(transfer, "asset", asset))

    case :httpc.request(
           :post,
           {String.to_charlist(url), headers, ~c"application/json", body},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, resp_body}} ->
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, status, _}, _, resp_body}} ->
        {:error, {:api_error, status, resp_body}}

      {:error, reason} ->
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
        {:ok, "BTC", subject}

      # Ethereum address
      String.match?(subject, ~r/^0x[a-fA-F0-9]{40}$/) ->
        {:ok, "ETH", subject}

      true ->
        {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{btc: address}), do: {:ok, "BTC", address}
  defp parse_subject(%{eth: address}), do: {:ok, "ETH", address}
  defp parse_subject(%{address: address, asset: asset}), do: {:ok, asset, address}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(address, data) do
    risk = Map.get(data, "risk", "unknown")
    cluster = Map.get(data, "cluster", %{})
    exposures = Map.get(data, "exposures", [])

    cluster_name = Map.get(cluster, "name")
    cluster_category = Map.get(cluster, "category")

    # Calculate exposure summary
    exposure_summary = summarize_exposures(exposures)

    [
      Finding.new(
        title: "Chainalysis: #{truncate(address, 15)}... - Risk: #{String.upcase(risk)}",
        snippet: build_snippet(risk, cluster_name, cluster_category, exposure_summary),
        category: :financial,
        risk_level: assess_risk(risk, cluster_category, exposures),
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://www.chainalysis.com/",
        metadata: %{
          provider: "chainalysis",
          address: address,
          risk: risk,
          cluster_name: cluster_name,
          cluster_category: cluster_category,
          exposure_summary: exposure_summary,
          exposures:
            exposures
            |> Enum.take(20)
            |> Enum.map(fn e ->
              %{
                category: Map.get(e, "category"),
                direction: Map.get(e, "direction"),
                value: Map.get(e, "value")
              }
            end)
        }
      )
    ]
  end

  @spec summarize_exposures([map()]) :: map()
  defp summarize_exposures(exposures) do
    exposures
    |> Enum.group_by(& &1["category"])
    |> Enum.map(fn {category, exps} ->
      {category,
       %{
         count: length(exps),
         total_value: Enum.sum(Enum.map(exps, &(Map.get(&1, "value") || 0)))
       }}
    end)
    |> Enum.into(%{})
  end

  @spec build_snippet(String.t(), String.t() | nil, String.t() | nil, map()) :: String.t()
  defp build_snippet(risk, cluster_name, category, exposure_summary) do
    cluster_str =
      if cluster_name do
        "Entity: #{cluster_name} (#{category || "Unknown"})"
      else
        "Entity: Unknown"
      end

    exposure_str =
      if map_size(exposure_summary) > 0 do
        exposure_summary
        |> Enum.take(3)
        |> Enum.map(fn {cat, data} -> "#{cat}: #{data.count}" end)
        |> Enum.join(", ")
      else
        "None detected"
      end

    """
    Risk Level: #{String.upcase(risk)}
    #{cluster_str}
    Exposures: #{exposure_str}
    """
    |> String.trim()
  end

  @spec assess_risk(String.t(), String.t() | nil, [map()]) :: atom()
  defp assess_risk(risk, category, exposures) do
    category_lower = if category, do: String.downcase(category), else: ""

    high_risk_exposure =
      Enum.any?(exposures, fn e ->
        cat = Map.get(e, "category", "") |> String.downcase()
        cat in @high_risk_categories
      end)

    medium_risk_exposure =
      Enum.any?(exposures, fn e ->
        cat = Map.get(e, "category", "") |> String.downcase()
        cat in @medium_risk_categories
      end)

    cond do
      risk == "severe" -> :critical
      risk == "high" -> :high
      category_lower in @high_risk_categories -> :critical
      high_risk_exposure -> :high
      risk == "medium" -> :medium
      category_lower in @medium_risk_categories -> :medium
      medium_risk_exposure -> :medium
      risk == "low" -> :low
      true -> :low
    end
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
      %{provider: :chainalysis, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
