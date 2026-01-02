defmodule PrismaticOsintSources.Adapters.Global.BlockchainCom do
  @moduledoc """
  Blockchain.com OSINT adapter for Bitcoin intelligence.

  Blockchain.com provides comprehensive Bitcoin blockchain data
  including address balances, transactions, and block information.

  ## Features

  - **Address Lookup**: Balance, transactions, history
  - **Transaction Info**: Details, inputs, outputs
  - **Block Data**: Block information and transactions
  - **Multi-Address**: Lookup multiple addresses
  - **Unspent Outputs**: UTXO data

  ## API Documentation

  - https://www.blockchain.com/api
  - Rate Limits: Basic (no auth needed for public data)

  ## Usage

      {:ok, state} = BlockchainCom.init([])
      {:ok, findings} = BlockchainCom.run("1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://blockchain.info"
  @default_timeout 30_000

  # Satoshis per BTC
  @satoshi_per_btc 100_000_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :blockchain_com

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.init([])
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

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("blockchain_com"),
           {:ok, query_type, query} <- parse_subject(subject),
           {:ok, data} <- lookup(query_type, query, state) do
        findings = build_findings(query_type, query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Get address information.
  """
  @spec get_address(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets address given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_address(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_address(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_address(arg_3, %{})
    {:ok, result}
  """
  def get_address(address, state) do
    url = "#{state.base_url}/rawaddr/#{address}"
    get_request(url, state)
  end

  @doc """
  Get address balance only.
  """
  @spec get_balance(String.t(), state()) :: {:ok, integer()} | {:error, term()}
  @doc """
  Gets balance given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_balance(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_balance(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_balance(arg_3, %{})
    {:ok, result}
  """
  def get_balance(address, state) do
    url = "#{state.base_url}/balance?active=#{address}"

    case get_request(url, state) do
      {:ok, data} ->
        balance = get_in(data, [address, "final_balance"]) || 0
        {:ok, balance}

      error ->
        error
    end
  end

  @doc """
  Get transaction details.
  """
  @spec get_transaction(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets transaction given tx hash and given state.

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_transaction(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_transaction(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_transaction(arg_3, %{})
    {:ok, result}
  """
  def get_transaction(tx_hash, state) do
    url = "#{state.base_url}/rawtx/#{tx_hash}"
    get_request(url, state)
  end

  @doc """
  Get block information.
  """
  @spec get_block(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets block given block hash and given state.

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_block(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_block(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_block(arg_3, %{})
    {:ok, result}
  """
  def get_block(block_hash, state) do
    url = "#{state.base_url}/rawblock/#{block_hash}"
    get_request(url, state)
  end

  @doc """
  Get unspent outputs for an address.
  """
  @spec get_unspent(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets unspent given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_unspent(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_unspent(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.BlockchainCom.get_unspent(arg_3, %{})
    {:ok, result}
  """
  def get_unspent(address, state) do
    url = "#{state.base_url}/unspent?active=#{address}"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:address, address, state) do
    get_address(address, state)
  end

  defp lookup(:transaction, tx_hash, state) do
    get_transaction(tx_hash, state)
  end

  defp lookup(:block, block_hash, state) do
    get_block(block_hash, state)
  end

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Blockchain.com API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Blockchain.com HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      # Bitcoin address (legacy, segwit, bech32)
      String.match?(subject, ~r/^(1|3|bc1)[a-zA-Z0-9]{25,62}$/) ->
        {:ok, :address, subject}

      # Transaction hash (64 hex chars)
      String.match?(subject, ~r/^[a-fA-F0-9]{64}$/) ->
        {:ok, :transaction, subject}

      # Block hash (64 hex chars, same format)
      true ->
        {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{address: addr}), do: {:ok, :address, addr}
  defp parse_subject(%{transaction: tx}), do: {:ok, :transaction, tx}
  defp parse_subject(%{block: block}), do: {:ok, :block, block}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:address, address, data) do
    build_address_findings(address, data)
  end

  defp build_findings(:transaction, tx_hash, data) do
    build_transaction_findings(tx_hash, data)
  end

  defp build_findings(:block, block_hash, data) do
    build_block_findings(block_hash, data)
  end

  @spec build_address_findings(String.t(), map()) :: [Finding.t()]
  defp build_address_findings(address, data) do
    final_balance = Map.get(data, "final_balance", 0)
    total_received = Map.get(data, "total_received", 0)
    total_sent = Map.get(data, "total_sent", 0)
    n_tx = Map.get(data, "n_tx", 0)
    txs = Map.get(data, "txs", [])

    balance_btc = final_balance / @satoshi_per_btc
    received_btc = total_received / @satoshi_per_btc
    sent_btc = total_sent / @satoshi_per_btc

    [
      Finding.new(
        title: "Blockchain.com: #{truncate(address, 15)}... - #{Float.round(balance_btc, 8)} BTC",
        snippet: build_address_snippet(balance_btc, received_btc, sent_btc, n_tx),
        category: :financial,
        risk_level: assess_address_risk(balance_btc, n_tx),
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://www.blockchain.com/explorer/addresses/btc/#{address}",
        metadata: %{
          provider: "blockchain_com",
          address: address,
          final_balance_satoshi: final_balance,
          final_balance_btc: balance_btc,
          total_received_satoshi: total_received,
          total_received_btc: received_btc,
          total_sent_satoshi: total_sent,
          total_sent_btc: sent_btc,
          transaction_count: n_tx,
          recent_transactions:
            txs
            |> Enum.take(10)
            |> Enum.map(fn tx ->
              %{
                hash: Map.get(tx, "hash"),
                time: Map.get(tx, "time"),
                block_height: Map.get(tx, "block_height"),
                result: Map.get(tx, "result")
              }
            end)
        }
      )
    ]
  end

  @spec build_transaction_findings(String.t(), map()) :: [Finding.t()]
  defp build_transaction_findings(tx_hash, data) do
    time = Map.get(data, "time")
    block_height = Map.get(data, "block_height")
    inputs = Map.get(data, "inputs", [])
    outputs = Map.get(data, "out", [])
    fee = Map.get(data, "fee", 0)
    size = Map.get(data, "size", 0)

    total_input =
      inputs
      |> Enum.map(&get_in(&1, ["prev_out", "value"]))
      |> Enum.filter(& &1)
      |> Enum.sum()

    total_output =
      outputs
      |> Enum.map(& &1["value"])
      |> Enum.filter(& &1)
      |> Enum.sum()

    total_btc = total_output / @satoshi_per_btc

    [
      Finding.new(
        title:
          "Blockchain.com TX: #{truncate(tx_hash, 15)}... - #{Float.round(total_btc, 8)} BTC",
        snippet: build_tx_snippet(total_btc, fee, size, length(inputs), length(outputs)),
        category: :financial,
        risk_level: :low,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://www.blockchain.com/explorer/transactions/btc/#{tx_hash}",
        metadata: %{
          provider: "blockchain_com",
          tx_hash: tx_hash,
          time: time,
          block_height: block_height,
          total_input_satoshi: total_input,
          total_output_satoshi: total_output,
          total_btc: total_btc,
          fee_satoshi: fee,
          fee_btc: fee / @satoshi_per_btc,
          size_bytes: size,
          input_count: length(inputs),
          output_count: length(outputs),
          inputs:
            inputs
            |> Enum.take(10)
            |> Enum.map(fn i ->
              prev_out = Map.get(i, "prev_out", %{})
              %{addr: prev_out["addr"], value: prev_out["value"]}
            end),
          outputs:
            outputs
            |> Enum.take(10)
            |> Enum.map(fn o -> %{addr: o["addr"], value: o["value"]} end)
        }
      )
    ]
  end

  @spec build_block_findings(String.t(), map()) :: [Finding.t()]
  defp build_block_findings(block_hash, data) do
    height = Map.get(data, "height")
    time = Map.get(data, "time")
    n_tx = Map.get(data, "n_tx", 0)
    size = Map.get(data, "size", 0)
    fee = Map.get(data, "fee", 0)

    [
      Finding.new(
        title: "Blockchain.com Block: ##{height}",
        snippet: build_block_snippet(height, n_tx, size, fee),
        category: :technical,
        risk_level: :low,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://www.blockchain.com/explorer/blocks/btc/#{block_hash}",
        metadata: %{
          provider: "blockchain_com",
          block_hash: block_hash,
          height: height,
          time: time,
          transaction_count: n_tx,
          size_bytes: size,
          fee_satoshi: fee,
          mrkl_root: Map.get(data, "mrkl_root"),
          prev_block: Map.get(data, "prev_block"),
          bits: Map.get(data, "bits"),
          nonce: Map.get(data, "nonce")
        }
      )
    ]
  end

  @spec build_address_snippet(float(), float(), float(), integer()) :: String.t()
  defp build_address_snippet(balance, received, sent, tx_count) do
    """
    Balance: #{Float.round(balance, 8)} BTC
    Received: #{Float.round(received, 8)} BTC | Sent: #{Float.round(sent, 8)} BTC
    Transactions: #{tx_count}
    """
    |> String.trim()
  end

  @spec build_tx_snippet(float(), integer(), integer(), integer(), integer()) :: String.t()
  defp build_tx_snippet(total, fee, size, inputs, outputs) do
    fee_btc = fee / @satoshi_per_btc

    """
    Total: #{Float.round(total, 8)} BTC
    Fee: #{Float.round(fee_btc, 8)} BTC | Size: #{size} bytes
    Inputs: #{inputs} | Outputs: #{outputs}
    """
    |> String.trim()
  end

  @spec build_block_snippet(integer(), integer(), integer(), integer()) :: String.t()
  defp build_block_snippet(height, tx_count, size, fee) do
    size_mb = Float.round(size / 1_000_000, 2)
    fee_btc = fee / @satoshi_per_btc

    """
    Height: #{height}
    Transactions: #{tx_count} | Size: #{size_mb} MB
    Total Fee: #{Float.round(fee_btc, 8)} BTC
    """
    |> String.trim()
  end

  @spec assess_address_risk(float(), integer()) :: atom()
  defp assess_address_risk(balance, tx_count) do
    cond do
      balance > 1000 -> :high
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
      %{provider: :blockchain_com, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
