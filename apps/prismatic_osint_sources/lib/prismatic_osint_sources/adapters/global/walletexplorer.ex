defmodule PrismaticOsintSources.Adapters.Global.WalletExplorer do
  @moduledoc """
  WalletExplorer OSINT adapter for Bitcoin wallet clustering.

  WalletExplorer provides Bitcoin wallet clustering analysis,
  identifying addresses belonging to the same wallet/entity.

  ## Features

  - **Wallet Clustering**: Group addresses by common ownership
  - **Entity Identification**: Known exchanges, services
  - **Transaction History**: Wallet activity timeline
  - **Balance Tracking**: Current and historical balances
  - **Address Labels**: Community-contributed labels

  ## API Documentation

  - https://www.walletexplorer.com/info
  - Rate Limits: Be respectful, no official limits

  ## Usage

      {:ok, state} = WalletExplorer.init([])
      {:ok, findings} = WalletExplorer.run("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://www.walletexplorer.com"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :walletexplorer

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.init([])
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

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("walletexplorer"),
           {:ok, address} <- parse_subject(subject),
           {:ok, data} <- get_address_info(address, state) do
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
  Get address information including wallet clustering.
  """
  @spec get_address_info(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets address info given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.get_address_info(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.get_address_info(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.get_address_info(arg_3, %{})
    {:ok, result}
  """
  def get_address_info(address, state) do
    url = "#{state.base_url}/api/1/address?address=#{address}&caller=prismatic"
    get_request(url, state)
  end

  @doc """
  Get wallet information by wallet ID.
  """
  @spec get_wallet(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets wallet given wallet id and given state.

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.get_wallet("id_1", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.get_wallet("id_2", %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.WalletExplorer.get_wallet("id_3", %{})
    {:ok, result}
  """
  def get_wallet(wallet_id, state) do
    url = "#{state.base_url}/api/1/wallet?wallet=#{wallet_id}&caller=prismatic"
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

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("WalletExplorer API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("WalletExplorer HTTP error: #{inspect(reason)}")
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
    wallet_id = Map.get(data, "wallet_id")
    label = Map.get(data, "label")
    balance = Map.get(data, "balance", 0)
    n_tx = Map.get(data, "n_tx", 0)
    total_received = Map.get(data, "total_received", 0)
    total_sent = Map.get(data, "total_sent", 0)

    # Wallet info
    wallet_info = Map.get(data, "wallet") || %{}
    wallet_label = Map.get(wallet_info, "label")
    wallet_addresses = Map.get(wallet_info, "n_addr", 0)

    balance_btc = balance / 100_000_000
    received_btc = total_received / 100_000_000
    sent_btc = total_sent / 100_000_000

    entity_name = label || wallet_label || "Unknown"

    [
      Finding.new(
        title: "WalletExplorer: #{truncate(address, 15)}... - #{entity_name}",
        snippet: build_snippet(balance_btc, n_tx, wallet_addresses, entity_name),
        category: :financial,
        risk_level: assess_risk(entity_name, balance_btc, n_tx),
        confidence: 0.88,
        source_type: :tech_analysis,
        source_ref: "#{@default_base_url}/address/#{address}",
        metadata: %{
          provider: "walletexplorer",
          address: address,
          wallet_id: wallet_id,
          label: label,
          wallet_label: wallet_label,
          balance_satoshi: balance,
          balance_btc: balance_btc,
          total_received_satoshi: total_received,
          total_received_btc: received_btc,
          total_sent_satoshi: total_sent,
          total_sent_btc: sent_btc,
          transaction_count: n_tx,
          wallet_address_count: wallet_addresses,
          first_seen: Map.get(data, "first_seen"),
          last_seen: Map.get(data, "last_seen"),
          is_known_entity: not is_nil(label) or not is_nil(wallet_label)
        }
      )
    ]
  end

  @spec build_snippet(float(), integer(), integer(), String.t()) :: String.t()
  defp build_snippet(balance, tx_count, wallet_addresses, entity) do
    """
    Entity: #{entity}
    Balance: #{Float.round(balance, 8)} BTC | Transactions: #{tx_count}
    Wallet contains: #{wallet_addresses} addresses
    """
    |> String.trim()
  end

  @spec assess_risk(String.t(), float(), integer()) :: atom()
  defp assess_risk(entity, balance, tx_count) do
    entity_lower = String.downcase(entity)

    high_risk_keywords = ["mixer", "tumbler", "gambling", "darknet", "ransomware"]
    medium_risk_keywords = ["exchange", "unknown"]

    cond do
      Enum.any?(high_risk_keywords, &String.contains?(entity_lower, &1)) -> :high
      balance > 1000 -> :high
      Enum.any?(medium_risk_keywords, &String.contains?(entity_lower, &1)) -> :medium
      balance > 100 -> :medium
      tx_count > 10000 -> :medium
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
      %{provider: :walletexplorer, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
