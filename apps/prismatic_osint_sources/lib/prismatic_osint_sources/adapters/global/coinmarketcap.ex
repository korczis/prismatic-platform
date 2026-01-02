defmodule PrismaticOsintSources.Adapters.Global.CoinMarketCap do
  @moduledoc """
  CoinMarketCap OSINT adapter for cryptocurrency market intelligence.

  CoinMarketCap provides comprehensive cryptocurrency market data
  including prices, market caps, trading volumes, and historical data.

  ## Features

  - **Price Data**: Real-time and historical prices
  - **Market Cap**: Rankings and market capitalization
  - **Exchange Data**: Trading pairs and volumes
  - **Metadata**: Project info, tags, platforms
  - **Global Metrics**: Total market cap, dominance

  ## API Documentation

  - https://coinmarketcap.com/api/documentation/v1/
  - Rate Limits: Based on subscription tier

  ## Usage

      {:ok, state} = CoinMarketCap.init(api_key: "your-key")
      {:ok, findings} = CoinMarketCap.run("bitcoin", state)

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

  @default_base_url "https://pro-api.coinmarketcap.com/v1"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :coinmarketcap

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("COINMARKETCAP_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("coinmarketcap"),
           {:ok, query} <- parse_subject(subject),
           {:ok, data} <- get_cryptocurrency_info(query, state) do
        findings = build_findings(query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Get cryptocurrency quotes (latest prices).
  """
  @spec get_quotes(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets quotes given symbol and given state.

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_quotes(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_quotes(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_quotes(arg_3, %{})
    {:ok, result}
  """
  def get_quotes(symbol, state) do
    url = "#{state.base_url}/cryptocurrency/quotes/latest?symbol=#{URI.encode(symbol)}"
    get_request(url, state)
  end

  @doc """
  Get cryptocurrency info/metadata.
  """
  @spec get_info(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets info given symbol and given state.

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_info(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_info(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_info(arg_3, %{})
    {:ok, result}
  """
  def get_info(symbol, state) do
    url = "#{state.base_url}/cryptocurrency/info?symbol=#{URI.encode(symbol)}"
    get_request(url, state)
  end

  @doc """
  Get cryptocurrency listings (top by market cap).
  """
  @spec get_listings(integer(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets listings given state.

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_listings(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_listings(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_listings(arg_3, %{})
    {:ok, result}
  """
  def get_listings(limit \\ 100, state) do
    url = "#{state.base_url}/cryptocurrency/listings/latest?limit=#{limit}"
    get_request(url, state)
  end

  @doc """
  Get global market metrics.
  """
  @spec get_global_metrics(state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets global metrics given state.

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_global_metrics(%{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_global_metrics(%{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinMarketCap.get_global_metrics(%{})
    {:ok, result}
  """
  def get_global_metrics(state) do
    url = "#{state.base_url}/global-metrics/quotes/latest"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_cryptocurrency_info(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_cryptocurrency_info(query, state) do
    # Try to get both quotes and info
    symbol = String.upcase(query)

    with {:ok, quotes_data} <- get_quotes(symbol, state),
         {:ok, info_data} <- get_info(symbol, state) do
      {:ok, %{quotes: quotes_data, info: info_data}}
    end
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"X-CMC_PRO_API_KEY", String.to_charlist(state.api_key)},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        parsed = Jason.decode!(List.to_string(body))
        {:ok, parsed}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("CoinMarketCap API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("CoinMarketCap HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject}
  end

  defp parse_subject(%{symbol: symbol}), do: {:ok, symbol}
  defp parse_subject(%{name: name}), do: {:ok, name}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, %{quotes: quotes_data, info: info_data}) do
    symbol = String.upcase(query)

    quotes = get_in(quotes_data, ["data", symbol]) || %{}
    info = get_in(info_data, ["data", symbol]) || %{}

    # Handle case where data is a list
    quote_data = if is_list(quotes), do: List.first(quotes) || %{}, else: quotes
    info_item = if is_list(info), do: List.first(info) || %{}, else: info

    usd_quote = get_in(quote_data, ["quote", "USD"]) || %{}

    name = Map.get(quote_data, "name") || Map.get(info_item, "name") || symbol
    price = Map.get(usd_quote, "price") || 0
    market_cap = Map.get(usd_quote, "market_cap") || 0
    volume_24h = Map.get(usd_quote, "volume_24h") || 0
    percent_change_24h = Map.get(usd_quote, "percent_change_24h") || 0
    cmc_rank = Map.get(quote_data, "cmc_rank")

    description = Map.get(info_item, "description")
    logo = Map.get(info_item, "logo")
    website = get_in(info_item, ["urls", "website"]) |> List.wrap() |> List.first()
    tags = Map.get(info_item, "tags") || []

    [
      Finding.new(
        title: "CoinMarketCap: #{name} (#{symbol}) - $#{format_price(price)}",
        snippet: build_snippet(price, market_cap, volume_24h, percent_change_24h, cmc_rank),
        category: :financial,
        risk_level: assess_risk(percent_change_24h, market_cap),
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref:
          "https://coinmarketcap.com/currencies/#{String.downcase(name |> String.replace(" ", "-"))}/",
        metadata: %{
          provider: "coinmarketcap",
          symbol: symbol,
          name: name,
          price_usd: price,
          market_cap_usd: market_cap,
          volume_24h_usd: volume_24h,
          percent_change_1h: Map.get(usd_quote, "percent_change_1h"),
          percent_change_24h: percent_change_24h,
          percent_change_7d: Map.get(usd_quote, "percent_change_7d"),
          percent_change_30d: Map.get(usd_quote, "percent_change_30d"),
          cmc_rank: cmc_rank,
          circulating_supply: Map.get(quote_data, "circulating_supply"),
          total_supply: Map.get(quote_data, "total_supply"),
          max_supply: Map.get(quote_data, "max_supply"),
          description: truncate(description, 500),
          logo: logo,
          website: website,
          tags: Enum.take(tags, 10),
          platform: Map.get(info_item, "platform"),
          date_added: Map.get(quote_data, "date_added")
        }
      )
    ]
  end

  @spec build_snippet(float(), float(), float(), float(), integer() | nil) :: String.t()
  defp build_snippet(price, market_cap, volume, change, rank) do
    rank_str = if rank, do: "##{rank}", else: "N/A"

    change_str =
      if change >= 0, do: "+#{Float.round(change, 2)}%", else: "#{Float.round(change, 2)}%"

    """
    Price: $#{format_price(price)} (#{change_str} 24h)
    Market Cap: $#{format_large_number(market_cap)} | Volume: $#{format_large_number(volume)}
    Rank: #{rank_str}
    """
    |> String.trim()
  end

  @spec format_price(float()) :: String.t()
  defp format_price(price) when price >= 1, do: :erlang.float_to_binary(price * 1.0, decimals: 2)

  defp format_price(price) when price >= 0.01,
    do: :erlang.float_to_binary(price * 1.0, decimals: 4)

  defp format_price(price), do: :erlang.float_to_binary(price * 1.0, decimals: 8)

  @spec format_large_number(float() | integer()) :: String.t()
  defp format_large_number(num) when num >= 1_000_000_000_000 do
    "#{Float.round(num / 1_000_000_000_000, 2)}T"
  end

  defp format_large_number(num) when num >= 1_000_000_000 do
    "#{Float.round(num / 1_000_000_000, 2)}B"
  end

  defp format_large_number(num) when num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 2)}M"
  end

  defp format_large_number(num), do: "#{round(num)}"

  @spec assess_risk(float(), float()) :: atom()
  defp assess_risk(percent_change, market_cap) do
    cond do
      abs(percent_change) > 50 -> :critical
      abs(percent_change) > 20 -> :high
      market_cap < 1_000_000 -> :high
      abs(percent_change) > 10 -> :medium
      market_cap < 100_000_000 -> :medium
      true -> :low
    end
  end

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
      %{provider: :coinmarketcap, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
