defmodule PrismaticOsintSources.Adapters.Global.CoinGecko do
  @moduledoc """
  CoinGecko OSINT adapter for cryptocurrency intelligence.

  CoinGecko provides comprehensive cryptocurrency data including
  prices, market data, exchanges, and developer activity.

  ## Features

  - **Price Data**: Real-time and historical prices
  - **Market Data**: Market cap, volume, supply
  - **Developer Activity**: GitHub commits, stars
  - **Community Data**: Social media metrics
  - **Exchange Data**: Trading pairs and volumes

  ## API Documentation

  - https://www.coingecko.com/en/api/documentation
  - Rate Limits: 10-50 calls/minute (free tier)

  ## Usage

      {:ok, state} = CoinGecko.init([])  # No API key required for basic
      {:ok, findings} = CoinGecko.run("bitcoin", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          api_key: String.t() | nil,
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.coingecko.com/api/v3"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :coingecko

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       api_key: Keyword.get(opts, :api_key) || System.get_env("COINGECKO_API_KEY"),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("coingecko"),
           {:ok, coin_id} <- parse_subject(subject),
           {:ok, data} <- get_coin(coin_id, state) do
        findings = build_findings(coin_id, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Get coin data by ID.
  """
  @spec get_coin(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets coin given coin id and given state.

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.get_coin("id_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.get_coin("id_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.get_coin("id_3", %{})
    {:ok, result}
  """
  def get_coin(coin_id, state) do
    params =
      "localization=false&tickers=true&market_data=true&community_data=true&developer_data=true"

    url = "#{state.base_url}/coins/#{URI.encode(coin_id)}?#{params}"
    get_request(url, state)
  end

  @doc """
  Search for coins.
  """
  @spec search(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.search(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.search(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.search(arg_3, %{})
    result
  """
  def search(query, state) do
    url = "#{state.base_url}/search?query=#{URI.encode(query)}"
    get_request(url, state)
  end

  @doc """
  Get coin list.
  """
  @spec list_coins(state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Lists coins given state.

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.list_coins(%{})
    [...]

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.list_coins(%{})
    [...]

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.list_coins(%{})
    [...]
  """
  def list_coins(state) do
    url = "#{state.base_url}/coins/list"
    get_request(url, state)
  end

  @doc """
  Get market chart data.
  """
  @spec get_market_chart(String.t(), integer(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets market chart given coin id and given days and given state.

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.get_market_chart("id_1", arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.get_market_chart("id_2", arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CoinGecko.get_market_chart("id_3", arg_3, %{})
    {:ok, result}
  """
  def get_market_chart(coin_id, days, state) do
    url =
      "#{state.base_url}/coins/#{URI.encode(coin_id)}/market_chart?vs_currency=usd&days=#{days}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map() | list()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    # Add API key header if available
    headers =
      if state.api_key do
        [{~c"x-cg-demo-api-key", String.to_charlist(state.api_key)} | headers]
      else
        headers
      end

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("CoinGecko API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("CoinGecko HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    # CoinGecko uses lowercase IDs
    {:ok, String.downcase(subject)}
  end

  defp parse_subject(%{coin_id: id}), do: {:ok, id}
  defp parse_subject(%{id: id}), do: {:ok, id}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(_coin_id, data) do
    name = Map.get(data, "name", "Unknown")
    symbol = Map.get(data, "symbol", "") |> String.upcase()

    market_data = Map.get(data, "market_data") || %{}
    community_data = Map.get(data, "community_data") || %{}
    developer_data = Map.get(data, "developer_data") || %{}

    price = get_in(market_data, ["current_price", "usd"]) || 0
    market_cap = get_in(market_data, ["market_cap", "usd"]) || 0
    volume = get_in(market_data, ["total_volume", "usd"]) || 0
    change_24h = Map.get(market_data, "price_change_percentage_24h") || 0
    rank = Map.get(market_data, "market_cap_rank")

    # Developer activity
    github_commits = get_in(developer_data, ["commit_count_4_weeks"]) || 0
    github_stars = Map.get(developer_data, "stars") || 0

    # Community
    twitter_followers = Map.get(community_data, "twitter_followers") || 0
    reddit_subscribers = Map.get(community_data, "reddit_subscribers") || 0

    [
      Finding.new(
        title: "CoinGecko: #{name} (#{symbol}) - $#{format_price(price)}",
        snippet: build_snippet(price, market_cap, volume, change_24h, rank, github_commits),
        category: :financial,
        risk_level: assess_risk(change_24h, market_cap, github_commits),
        confidence: 0.92,
        source_type: :tech_analysis,
        source_ref: "https://www.coingecko.com/en/coins/#{Map.get(data, "id")}",
        metadata: %{
          provider: "coingecko",
          id: Map.get(data, "id"),
          symbol: symbol,
          name: name,
          price_usd: price,
          market_cap_usd: market_cap,
          volume_24h_usd: volume,
          price_change_24h: change_24h,
          price_change_7d: Map.get(market_data, "price_change_percentage_7d"),
          price_change_30d: Map.get(market_data, "price_change_percentage_30d"),
          market_cap_rank: rank,
          circulating_supply: Map.get(market_data, "circulating_supply"),
          total_supply: Map.get(market_data, "total_supply"),
          max_supply: Map.get(market_data, "max_supply"),
          ath: get_in(market_data, ["ath", "usd"]),
          ath_change_percentage: get_in(market_data, ["ath_change_percentage", "usd"]),
          atl: get_in(market_data, ["atl", "usd"]),
          github_commits_4_weeks: github_commits,
          github_stars: github_stars,
          github_forks: Map.get(developer_data, "forks"),
          github_subscribers: Map.get(developer_data, "subscribers"),
          twitter_followers: twitter_followers,
          reddit_subscribers: reddit_subscribers,
          telegram_channel_user_count: Map.get(community_data, "telegram_channel_user_count"),
          categories: Map.get(data, "categories") || [],
          description: get_in(data, ["description", "en"]) |> truncate(500),
          homepage: get_in(data, ["links", "homepage"]) |> List.wrap() |> List.first(),
          blockchain_site:
            get_in(data, ["links", "blockchain_site"]) |> List.wrap() |> Enum.take(3),
          genesis_date: Map.get(data, "genesis_date"),
          sentiment_votes_up_percentage: Map.get(data, "sentiment_votes_up_percentage"),
          sentiment_votes_down_percentage: Map.get(data, "sentiment_votes_down_percentage")
        }
      )
    ]
  end

  @spec build_snippet(float(), float(), float(), float(), integer() | nil, integer()) ::
          String.t()
  defp build_snippet(price, market_cap, volume, change, rank, commits) do
    rank_str = if rank, do: "##{rank}", else: "N/A"

    change_str =
      if change >= 0, do: "+#{Float.round(change, 2)}%", else: "#{Float.round(change, 2)}%"

    """
    Price: $#{format_price(price)} (#{change_str} 24h)
    Market Cap: $#{format_large_number(market_cap)} | Volume: $#{format_large_number(volume)}
    Rank: #{rank_str} | GitHub Commits (4w): #{commits}
    """
    |> String.trim()
  end

  @spec format_price(float()) :: String.t()
  defp format_price(price) when is_nil(price), do: "0"
  defp format_price(price) when price >= 1, do: :erlang.float_to_binary(price * 1.0, decimals: 2)

  defp format_price(price) when price >= 0.01,
    do: :erlang.float_to_binary(price * 1.0, decimals: 4)

  defp format_price(price), do: :erlang.float_to_binary(price * 1.0, decimals: 8)

  @spec format_large_number(float() | integer() | nil) :: String.t()
  defp format_large_number(nil), do: "0"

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

  @spec assess_risk(float(), float(), integer()) :: atom()
  defp assess_risk(percent_change, market_cap, commits) do
    cond do
      abs(percent_change) > 50 -> :critical
      abs(percent_change) > 20 -> :high
      market_cap < 1_000_000 -> :high
      commits == 0 and market_cap > 1_000_000 -> :medium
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
      %{provider: :coingecko, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
