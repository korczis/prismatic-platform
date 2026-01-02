defmodule PrismaticOsintSources.Adapters.Global.Etherscan do
  @moduledoc """
  Etherscan OSINT adapter for Ethereum blockchain intelligence.

  Etherscan provides comprehensive Ethereum data including addresses,
  transactions, tokens, and smart contracts.

  ## Features

  - **Address Lookup**: ETH balance, token balances
  - **Transaction History**: Normal and internal transactions
  - **Token Transfers**: ERC-20/721/1155 movements
  - **Contract Info**: Source code, ABI, verification
  - **Gas Tracker**: Current gas prices

  ## API Documentation

  - https://docs.etherscan.io/
  - Rate Limits: 5 calls/sec (free), 10/sec (Pro)

  ## Usage

      {:ok, state} = Etherscan.init(api_key: "your-key")
      {:ok, findings} = Etherscan.run("0x...", state)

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

  @default_base_url "https://api.etherscan.io/api"
  @default_timeout 30_000

  # Wei per ETH
  @wei_per_eth 1_000_000_000_000_000_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :etherscan

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("ETHERSCAN_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("etherscan"),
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
  Get ETH balance for an address.
  """
  @spec get_balance(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Gets balance given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_balance(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_balance(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_balance(arg_3, %{})
    {:ok, result}
  """
  def get_balance(address, state) do
    params = %{
      "module" => "account",
      "action" => "balance",
      "address" => address,
      "tag" => "latest",
      "apikey" => state.api_key
    }

    api_request(params, state)
  end

  @doc """
  Get transaction list for an address.
  """
  @spec get_transactions(String.t(), keyword(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets transactions given address and given opts and given state.

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_transactions(arg_1, [], %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_transactions(arg_2, [], %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_transactions(arg_3, [], %{})
    {:ok, result}
  """
  def get_transactions(address, opts, state) do
    params = %{
      "module" => "account",
      "action" => "txlist",
      "address" => address,
      "startblock" => Keyword.get(opts, :start_block, 0),
      "endblock" => Keyword.get(opts, :end_block, 99_999_999),
      "page" => Keyword.get(opts, :page, 1),
      "offset" => Keyword.get(opts, :offset, 50),
      "sort" => Keyword.get(opts, :sort, "desc"),
      "apikey" => state.api_key
    }

    api_request(params, state)
  end

  @doc """
  Get token transfers for an address.
  """
  @spec get_token_transfers(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets token transfers given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_token_transfers(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_token_transfers(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_token_transfers(arg_3, %{})
    {:ok, result}
  """
  def get_token_transfers(address, state) do
    params = %{
      "module" => "account",
      "action" => "tokentx",
      "address" => address,
      "page" => 1,
      "offset" => 100,
      "sort" => "desc",
      "apikey" => state.api_key
    }

    api_request(params, state)
  end

  @doc """
  Get contract source code.
  """
  @spec get_contract_source(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets contract source given address and given state.

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_contract_source(arg_1, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_contract_source(arg_2, %{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_contract_source(arg_3, %{})
    {:ok, result}
  """
  def get_contract_source(address, state) do
    params = %{
      "module" => "contract",
      "action" => "getsourcecode",
      "address" => address,
      "apikey" => state.api_key
    }

    api_request(params, state)
  end

  @doc """
  Get current gas price.
  """
  @spec get_gas_price(state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets gas price given state.

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_gas_price(%{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_gas_price(%{})
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.Etherscan.get_gas_price(%{})
    {:ok, result}
  """
  def get_gas_price(state) do
    params = %{
      "module" => "gastracker",
      "action" => "gasoracle",
      "apikey" => state.api_key
    }

    api_request(params, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup(atom(), String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup(:address, address, state) do
    with {:ok, balance} <- get_balance(address, state),
         {:ok, txs} <- get_transactions(address, [], state),
         {:ok, tokens} <- get_token_transfers(address, state) do
      {:ok,
       %{
         balance: balance,
         transactions: txs,
         token_transfers: tokens
       }}
    end
  end

  defp lookup(:contract, address, state) do
    with {:ok, source} <- get_contract_source(address, state),
         {:ok, balance} <- get_balance(address, state) do
      {:ok,
       %{
         source: source,
         balance: balance
       }}
    end
  end

  defp lookup(:transaction, tx_hash, state) do
    params = %{
      "module" => "proxy",
      "action" => "eth_getTransactionByHash",
      "txhash" => tx_hash,
      "apikey" => state.api_key
    }

    api_request(params, state)
  end

  @spec api_request(map(), state()) :: {:ok, term()} | {:error, term()}
  defp api_request(params, state) do
    query = URI.encode_query(params)
    url = "#{state.base_url}?#{query}"

    headers = [
      {"Accept", "application/json"},
      {"User-Agent", "PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        data = Jason.decode!(List.to_string(body))

        case Map.get(data, "status") do
          "1" -> {:ok, Map.get(data, "result")}
          "0" -> {:error, {:api_error, Map.get(data, "message")}}
          nil -> {:ok, Map.get(data, "result")}
        end

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Etherscan API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Etherscan HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, atom(), String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    cond do
      # Ethereum address (42 chars starting with 0x)
      String.match?(subject, ~r/^0x[a-fA-F0-9]{40}$/) ->
        {:ok, :address, subject}

      # Transaction hash (66 chars starting with 0x)
      String.match?(subject, ~r/^0x[a-fA-F0-9]{64}$/) ->
        {:ok, :transaction, subject}

      true ->
        {:error, :invalid_subject}
    end
  end

  defp parse_subject(%{address: addr}), do: {:ok, :address, addr}
  defp parse_subject(%{contract: addr}), do: {:ok, :contract, addr}
  defp parse_subject(%{transaction: tx}), do: {:ok, :transaction, tx}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(atom(), String.t(), map()) :: [Finding.t()]
  defp build_findings(:address, address, data) do
    build_address_findings(address, data)
  end

  defp build_findings(:contract, address, data) do
    build_contract_findings(address, data)
  end

  defp build_findings(:transaction, tx_hash, data) do
    build_tx_findings(tx_hash, data)
  end

  @spec build_address_findings(String.t(), map()) :: [Finding.t()]
  defp build_address_findings(address, data) do
    balance_wei = parse_balance(Map.get(data, :balance, "0"))
    balance_eth = balance_wei / @wei_per_eth

    txs = Map.get(data, :transactions, [])
    tokens = Map.get(data, :token_transfers, [])

    tx_count = if is_list(txs), do: length(txs), else: 0
    token_count = if is_list(tokens), do: length(tokens), else: 0

    # Get unique tokens
    unique_tokens =
      if is_list(tokens) do
        tokens
        |> Enum.map(& &1["tokenSymbol"])
        |> Enum.uniq()
        |> Enum.filter(& &1)
      else
        []
      end

    [
      Finding.new(
        title: "Etherscan: #{truncate(address, 15)}... - #{Float.round(balance_eth, 6)} ETH",
        snippet: build_address_snippet(balance_eth, tx_count, unique_tokens),
        category: :financial,
        risk_level: assess_address_risk(balance_eth, tx_count),
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://etherscan.io/address/#{address}",
        metadata: %{
          provider: "etherscan",
          address: address,
          balance_wei: balance_wei,
          balance_eth: balance_eth,
          transaction_count: tx_count,
          token_transfer_count: token_count,
          unique_tokens: unique_tokens,
          recent_transactions:
            if is_list(txs) do
              txs
              |> Enum.take(10)
              |> Enum.map(fn tx ->
                %{
                  hash: tx["hash"],
                  from: tx["from"],
                  to: tx["to"],
                  value: tx["value"],
                  timestamp: tx["timeStamp"]
                }
              end)
            else
              []
            end
        }
      )
    ]
  end

  @spec build_contract_findings(String.t(), map()) :: [Finding.t()]
  defp build_contract_findings(address, data) do
    source_list = Map.get(data, :source, [])
    source = if is_list(source_list), do: List.first(source_list) || %{}, else: %{}
    balance_wei = parse_balance(Map.get(data, :balance, "0"))
    balance_eth = balance_wei / @wei_per_eth

    contract_name = Map.get(source, "ContractName", "Unknown")
    is_verified = Map.get(source, "SourceCode", "") != ""
    compiler = Map.get(source, "CompilerVersion")

    [
      Finding.new(
        title: "Etherscan Contract: #{contract_name} (#{truncate(address, 10)}...)",
        snippet: build_contract_snippet(contract_name, is_verified, balance_eth, compiler),
        category: :technical,
        risk_level: if(is_verified, do: :low, else: :medium),
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://etherscan.io/address/#{address}#code",
        metadata: %{
          provider: "etherscan",
          address: address,
          contract_name: contract_name,
          is_verified: is_verified,
          compiler_version: compiler,
          license_type: Map.get(source, "LicenseType"),
          optimization_used: Map.get(source, "OptimizationUsed"),
          balance_eth: balance_eth
        }
      )
    ]
  end

  @spec build_tx_findings(String.t(), map()) :: [Finding.t()]
  defp build_tx_findings(tx_hash, data) do
    from = Map.get(data, "from")
    to = Map.get(data, "to")
    value = parse_hex_value(Map.get(data, "value", "0x0"))
    value_eth = value / @wei_per_eth
    gas = parse_hex_value(Map.get(data, "gas", "0x0"))
    gas_price = parse_hex_value(Map.get(data, "gasPrice", "0x0"))

    [
      Finding.new(
        title: "Etherscan TX: #{truncate(tx_hash, 15)}... - #{Float.round(value_eth, 6)} ETH",
        snippet: build_tx_snippet(from, to, value_eth, gas),
        category: :financial,
        risk_level: :low,
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://etherscan.io/tx/#{tx_hash}",
        metadata: %{
          provider: "etherscan",
          tx_hash: tx_hash,
          from: from,
          to: to,
          value_wei: value,
          value_eth: value_eth,
          gas: gas,
          gas_price: gas_price,
          block_number: parse_hex_value(Map.get(data, "blockNumber", "0x0")),
          nonce: parse_hex_value(Map.get(data, "nonce", "0x0"))
        }
      )
    ]
  end

  @spec parse_balance(String.t() | integer()) :: integer()
  defp parse_balance(balance) when is_binary(balance) do
    case Integer.parse(balance) do
      {val, _} -> val
      :error -> 0
    end
  end

  defp parse_balance(balance) when is_integer(balance), do: balance
  defp parse_balance(_), do: 0

  @spec parse_hex_value(String.t()) :: integer()
  defp parse_hex_value("0x" <> hex) do
    case Integer.parse(hex, 16) do
      {val, _} -> val
      :error -> 0
    end
  end

  defp parse_hex_value(_), do: 0

  @spec build_address_snippet(float(), integer(), [String.t()]) :: String.t()
  defp build_address_snippet(balance, tx_count, tokens) do
    token_str =
      if Enum.empty?(tokens) do
        "None"
      else
        tokens |> Enum.take(5) |> Enum.join(", ")
      end

    """
    Balance: #{Float.round(balance, 6)} ETH
    Transactions: #{tx_count}
    Tokens: #{token_str}
    """
    |> String.trim()
  end

  @spec build_contract_snippet(String.t(), boolean(), float(), String.t() | nil) :: String.t()
  defp build_contract_snippet(name, verified, balance, compiler) do
    verified_str = if verified, do: "Verified", else: "Unverified"
    compiler_str = compiler || "Unknown"

    """
    Contract: #{name}
    Status: #{verified_str} | Compiler: #{compiler_str}
    Balance: #{Float.round(balance, 6)} ETH
    """
    |> String.trim()
  end

  @spec build_tx_snippet(String.t() | nil, String.t() | nil, float(), integer()) :: String.t()
  defp build_tx_snippet(from, to, value, gas) do
    from_short = if from, do: truncate(from, 12) <> "...", else: "Unknown"
    to_short = if to, do: truncate(to, 12) <> "...", else: "Contract Creation"

    """
    From: #{from_short}
    To: #{to_short}
    Value: #{Float.round(value, 6)} ETH | Gas: #{gas}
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
      %{provider: :etherscan, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
