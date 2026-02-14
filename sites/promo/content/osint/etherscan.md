+++
title = "Etherscan"
weight = 50
[extra]
category = "global"
type = "crypto"
module = "Etherscan"
description = "Ethereum blockchain explorer and analytics platform for smart contract, token, and transaction intelligence"
has_api = true
url = "https://etherscan.io"
rate_limit = "5 calls/sec (free), 10 calls/sec (pro)"
capabilities = ["Transaction Lookup", "Address Analytics", "Smart Contract Verification", "Token Tracking", "Gas Analytics", "Event Log Search", "Internal Transaction Tracing"]
+++

## Overview

Etherscan is the dominant blockchain explorer for the Ethereum network, providing comprehensive access to all Ethereum transactions, smart contracts, tokens, and decentralized application (dApp) activity. As the most used Ethereum explorer with over 5 billion API calls per day, Etherscan is the standard reference for Ethereum blockchain intelligence.

Unlike Bitcoin's relatively simple transaction model, Ethereum's smart contract platform creates a far more complex analytical surface. Every token transfer (ERC-20), NFT transaction (ERC-721/ERC-1155), DeFi interaction, and smart contract execution is recorded on-chain. Etherscan indexes all of this activity and provides tools to decode, analyze, and trace it.

For [OSINT](@/glossary/osint.md) investigators, Etherscan reveals not just fund flows but programmatic interactions: which smart contracts an address has interacted with, what tokens it holds, which DeFi protocols it has used, and what NFTs it owns. This creates a much richer behavioral profile than Bitcoin analysis alone. The platform also provides smart contract source code verification, allowing investigators to understand the logic of contracts involved in scams, hacks, or money laundering.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Transactions** | Standard ETH transfers with full details |
| **Internal Transactions** | Contract-to-contract calls and value transfers |
| **Token Transfers** | ERC-20, ERC-721, ERC-1155 token movements |
| **Smart Contracts** | Verified source code, ABI, creation transaction |
| **Address Profiles** | Balance, transaction count, token holdings, labels |
| **Gas Analytics** | Gas prices, gas used, transaction costs |
| **Event Logs** | Smart contract event emissions |
| **Block Data** | Block details, miner/validator, rewards |

### Ethereum Transaction Complexity

```
Ethereum Address Activity
    |
    +-- ETH Transfers (standard value transfers)
    |
    +-- ERC-20 Token Transfers (stablecoins, utility tokens)
    |
    +-- ERC-721/1155 NFT Transfers (digital collectibles)
    |
    +-- Smart Contract Interactions (DeFi, DEX, lending)
    |
    +-- Internal Transactions (contract-to-contract calls)
    |
    v
All indexed and searchable via Etherscan API
```

## Integration with Prismatic

Etherscan provides Ethereum blockchain intelligence for the Prismatic platform's cryptocurrency investigation pipeline, complementing Bitcoin analysis from [Blockchain.com](@/osint/blockchain-com.md).

```elixir
# Get address information
{:ok, balance} = Etherscan.get_balance("0x742d35Cc6634C0532925a3b844Bc9e7595f2bD18")
# => %{
#   address: "0x742d35Cc6634C0532925a3b844Bc9e7595f2bD18",
#   balance_wei: "1500000000000000000",
#   balance_eth: 1.5
# }

# Get transaction list for an address
{:ok, txs} = Etherscan.transactions("0x742d35Cc...",
  start_block: 0, end_block: 99999999, sort: :desc
)

# Get ERC-20 token transfers
{:ok, tokens} = Etherscan.token_transfers("0x742d35Cc...",
  contract_address: "0xdAC17F958D2ee523a2206206994597C13D831ec7"  # USDT
)

# Get internal transactions (contract calls)
{:ok, internal} = Etherscan.internal_transactions("0x742d35Cc...")

# Get token holdings for an address
{:ok, holdings} = Etherscan.token_holdings("0x742d35Cc...")
# => [
#   %{token: "USDT", balance: "50000.00", contract: "0xdAC17F..."},
#   %{token: "USDC", balance: "25000.00", contract: "0xA0b86..."},
#   %{token: "WETH", balance: "10.5", contract: "0xC02aaA..."}
# ]

# Get smart contract source code
{:ok, contract} = Etherscan.contract_source("0xdAC17F958D2ee...")

# Get gas price oracle
{:ok, gas} = Etherscan.gas_oracle()

# Get contract event logs
{:ok, logs} = Etherscan.get_logs(
  address: "0xdAC17F958D2ee...",
  topic0: "0xddf252ad...",  # Transfer event
  from_block: 18000000
)
```

### Ethereum Investigation Pipeline

```elixir
defmodule PrismaticIntelligence.Crypto.EthereumAnalyzer do
  @moduledoc """
  Analyzes Ethereum addresses for compliance screening and
  financial crime investigation across ETH and token activity.
  """

  def analyze_address(address) do
    tasks = [
      Task.async(fn -> Etherscan.get_balance(address) end),
      Task.async(fn -> Etherscan.transactions(address, sort: :desc) end),
      Task.async(fn -> Etherscan.token_transfers(address) end),
      Task.async(fn -> Etherscan.internal_transactions(address) end),
      Task.async(fn -> Ofac.check_crypto_address(address) end)
    ]

    [balance, txs, tokens, internal, ofac] = Task.await_many(tasks, 30_000)

    {:ok, %{
      address: address,
      balance: extract_ok(balance),
      transaction_summary: summarize_transactions(txs),
      token_activity: summarize_token_activity(tokens),
      contract_interactions: summarize_internal(internal),
      ofac_status: extract_ok(ofac),
      risk_score: calculate_ethereum_risk(txs, tokens, internal, ofac),
      defi_exposure: detect_defi_interactions(internal),
      analyzed_at: DateTime.utc_now()
    }}
  end

  defp detect_defi_interactions(internal) do
    case internal do
      {:ok, txs} ->
        txs
        |> Enum.map(& &1.contract_address)
        |> Enum.uniq()
        |> Enum.filter(&known_defi_contract?/1)

      _ -> []
    end
  end
end
```

## Rate Limits and Access

| Tier | Rate Limit | Features |
|------|-----------|----------|
| **Free** | 5 calls/sec, 100K calls/day | Basic API, standard endpoints |
| **Standard** | 10 calls/sec, 200K calls/day | All endpoints, higher limits |
| **Advanced** | 20 calls/sec, 500K calls/day | Premium endpoints, priority |
| **Pro** | 30 calls/sec, Unlimited | Bulk data, [WebSocket](@/glossary/websocket.md), archive access |

### Authentication
API key required for all requests. Free tier available with email registration.

## Use Cases

### DeFi Investigation
- Trace token flows through decentralized exchanges and lending protocols
- Identify smart contract interactions revealing financial behavior
- Detect rug pulls and scam token patterns

### Cryptocurrency Compliance
- Screen Ethereum addresses against [OFAC](@/osint/ofac.md) sanctioned addresses
- Monitor stablecoin (USDT, USDC) transfers for suspicious activity
- Track funds through mixers and privacy protocols (Tornado Cash)

### Smart Contract Analysis
- Verify smart contract source code for auditing
- Detect known-malicious contract patterns (honeypots, reentrancy)
- Monitor newly deployed contracts for threat indicators

## Related Sources

- [Blockchain.com](@/osint/blockchain-com.md) - Bitcoin blockchain explorer
- [Chainalysis](@/osint/chainalysis.md) - Enterprise cryptocurrency compliance
- [Elliptic](@/osint/elliptic.md) - Crypto risk management and screening
- [Crystal Blockchain](@/osint/crystal-blockchain.md) - Blockchain analytics platform
- [OFAC](@/osint/ofac.md) - US sanctions including cryptocurrency addresses

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Cryptocurrency risk assessment
