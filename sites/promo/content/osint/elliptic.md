+++
title = "Elliptic"
weight = 52
[extra]
category = "global"
type = "crypto"
module = "Elliptic"
description = "Blockchain analytics and crypto compliance platform for financial crime detection across 100+ blockchains"
has_api = true
url = "https://www.elliptic.co"
rate_limit = "Plan-dependent enterprise contracts"
capabilities = ["Transaction Screening", "Wallet Screening", "Risk Scoring", "Sanctions Checking", "Source of Funds Analysis", "Cross-Chain Analytics", "DeFi Risk Assessment", "NFT Compliance"]
+++

## Overview

Elliptic is a blockchain analytics company that provides cryptocurrency compliance and financial crime detection solutions. Founded in 2013, Elliptic was one of the first companies to apply data science to blockchain analysis, and it now covers over 100 blockchains including Bitcoin, Ethereum, and all major DeFi and NFT ecosystems.

Elliptic's core technology is the Elliptic Lens and Navigator suite. **Lens** provides real-time wallet and transaction screening with [risk score](@/glossary/risk-score.md)s, while **Navigator** enables investigators to visually trace fund flows across blockchains, through mixers, and across cross-chain bridges. The platform's Holistic Screening technology is particularly notable: it screens not just direct counterparty risk but also the risk of funds that have passed through multiple intermediaries, providing a more complete picture of exposure to illicit activity.

For the Prismatic platform, Elliptic serves as a complementary cryptocurrency compliance source alongside [Chainalysis](@/osint/chainalysis.md), providing independent risk assessments and cross-validation. The dual-provider approach is considered best practice in cryptocurrency compliance, as different analytics firms may have different attribution databases and risk methodologies. When combined with raw blockchain data from [Blockchain.com](@/osint/blockchain-com.md) and [Etherscan](@/osint/etherscan.md), Elliptic completes the cryptocurrency intelligence stack.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Wallet Risk Scores** | Risk ratings for cryptocurrency addresses (0-10 scale) |
| **Transaction Screening** | Real-time risk assessment of individual transactions |
| **Source of Funds** | Analysis of where funds originated (exchanges, mixers, etc.) |
| **Destination of Funds** | Where screened funds ultimately flow |
| **Entity Attribution** | Known entity labels (exchange, darknet, ransomware, etc.) |
| **Sanctions Matches** | OFAC, EU, UN sanctions list screening |
| **DeFi Exposure** | [Protocol](@/glossary/protocol.md)-level risk for DeFi interactions |
| **Cross-Chain Tracing** | Fund flow tracking across bridge transactions |

### Holistic Screening Model

```
Traditional Screening: Direct counterparty only
    Address A --> Address B (screened) --> Address C
                      ^
                      |
                  Screen HERE only

Elliptic Holistic Screening: Full fund flow analysis
    Address A --> Address B --> Address C --> ... --> Address N
        ^            ^            ^                      ^
        |            |            |                      |
    All intermediaries screened for risk exposure
```

## Integration with Prismatic

Elliptic provides independent cryptocurrency risk assessment for the Prismatic platform, enabling cross-validation with [Chainalysis](@/osint/chainalysis.md) for high-confidence compliance decisions.

```elixir
# Screen a wallet address
{:ok, screening} = Elliptic.screen_wallet("bc1q...")
# => %{
#   address: "bc1q...",
#   risk_score: 6.2,
#   risk_level: :medium,
#   entity: nil,
#   categories: [
#     %{name: :mixer, direction: :source, percentage: 12.5, hops: 3},
#     %{name: :exchange, direction: :destination, percentage: 87.5, hops: 1}
#   ],
#   sanctions_match: false,
#   screening_type: :holistic
# }

# Screen a transaction
{:ok, tx_screen} = Elliptic.screen_transaction(
  hash: "abc123...",
  asset: "BTC",
  output_address: "bc1q..."
)

# Source of funds analysis
{:ok, source} = Elliptic.source_of_funds("bc1q...",
  depth: 10,
  min_percentage: 1.0
)
# => %{
#   address: "bc1q...",
#   sources: [
#     %{category: :exchange, name: "Coinbase", percentage: 65.0},
#     %{category: :unknown, percentage: 23.0},
#     %{category: :mixer, percentage: 12.0}
#   ]
# }

# Cross-chain tracing
{:ok, cross_chain} = Elliptic.trace_cross_chain("0x742d35Cc...",
  chains: [:ethereum, :polygon, :arbitrum]
)

# Bulk wallet screening
{:ok, bulk} = Elliptic.screen_batch([
  %{address: "bc1q...", asset: "BTC"},
  %{address: "0x742d...", asset: "ETH"},
  %{address: "T9yD14...", asset: "TRX"}
])
```

### Dual-Provider Compliance Pipeline

```elixir
defmodule PrismaticCompliance.Crypto.DualProviderScreener do
  @moduledoc """
  Cross-validates cryptocurrency risk assessments using both
  Chainalysis and Elliptic for maximum compliance confidence.
  """

  def comprehensive_screen(address, asset) do
    tasks = [
      Task.async(fn -> Chainalysis.screen_address(address) end),
      Task.async(fn -> Elliptic.screen_wallet(address) end),
      Task.async(fn -> Ofac.check_crypto_address(address) end)
    ]

    [chainalysis, elliptic, ofac] = Task.await_many(tasks, 30_000)

    {:ok, %{
      address: address,
      asset: asset,
      chainalysis: extract_ok(chainalysis),
      elliptic: extract_ok(elliptic),
      ofac: extract_ok(ofac),
      consensus_risk: determine_consensus_risk(chainalysis, elliptic),
      disagreements: find_disagreements(chainalysis, elliptic),
      action: determine_action(chainalysis, elliptic, ofac),
      screened_at: DateTime.utc_now()
    }}
  end

  defp determine_consensus_risk(chainalysis, elliptic) do
    c_risk = extract_risk_level(chainalysis)
    e_risk = extract_risk_level(elliptic)

    case {c_risk, e_risk} do
      {:high, :high} -> :high_consensus
      {:high, _} -> :high_single_provider
      {_, :high} -> :high_single_provider
      {:medium, :medium} -> :medium_consensus
      _ -> :low
    end
  end
end
```

## Rate Limits and Access

| Product | Access | Features |
|---------|--------|----------|
| **Lens** | Enterprise | Real-time wallet/transaction screening |
| **Navigator** | Enterprise | Visual fund flow investigation |
| **Discovery** | Enterprise | Proactive blockchain monitoring |
| **API** | Enterprise | Programmatic screening integration |

### Authentication
API key required. Enterprise contracts with dedicated onboarding and support.

## Use Cases

### Cryptocurrency Compliance
- Real-time transaction screening for exchange and payment providers
- Independent cross-validation with [Chainalysis](@/osint/chainalysis.md)
- Holistic screening including indirect exposure assessment

### DeFi Risk Management
- Assess risk of DeFi protocol interactions for compliance
- Screen liquidity pool deposits and withdrawals
- Monitor cross-chain bridge transactions for illicit fund flows

### NFT Compliance
- Screen NFT marketplace transactions for sanctions exposure
- Detect wash trading and market manipulation patterns
- Trace provenance of high-value NFTs through blockchain history

## Related Sources

- [Chainalysis](@/osint/chainalysis.md) - Enterprise blockchain analytics (cross-validation partner)
- [Crystal Blockchain](@/osint/crystal-blockchain.md) - Blockchain analytics and visualization
- [Blockchain.com](@/osint/blockchain-com.md) - Bitcoin blockchain raw data
- [Etherscan](@/osint/etherscan.md) - Ethereum blockchain explorer
- [OFAC](@/osint/ofac.md) - US sanctions including cryptocurrency addresses
- [EU Sanctions](@/osint/eu-sanctions.md) - European sanctions compliance

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Cryptocurrency risk in [security rating](@/glossary/security-rating.md)s
