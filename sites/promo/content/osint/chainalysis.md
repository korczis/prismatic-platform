+++
title = "Chainalysis"
weight = 51
[extra]
category = "global"
type = "crypto"
module = "Chainalysis"
description = "Enterprise cryptocurrency compliance and investigation platform used by 100+ government agencies and 70+ financial institutions"
has_api = true
url = "https://www.chainalysis.com"
rate_limit = "Contract-dependent, typically 100 req/min"
capabilities = ["Transaction Screening", "Address Risk Scoring", "Cluster Analysis", "Flow Visualization", "Sanctions Compliance", "DeFi Monitoring", "Cross-Chain Tracing", "Real-Time Alerts"]
+++

## Overview

Chainalysis is the leading cryptocurrency investigation and compliance platform, used by over 100 government agencies, 70+ financial institutions, and thousands of companies worldwide. The platform provides the most comprehensive blockchain analytics capability available, covering Bitcoin, Ethereum, and over 150 other cryptocurrencies and tokens.

At its core, Chainalysis maintains a proprietary attribution database that maps cryptocurrency addresses to real-world entities: exchanges, darknet markets, ransomware operators, sanctioned entities, DeFi protocols, mixers, and more. This attribution data, built over years of law enforcement collaboration and independent research, transforms pseudonymous blockchain data into actionable intelligence.

Chainalysis offers three primary products: **Reactor** for investigation (visual transaction tracing and graph analysis), **KYT (Know Your Transaction)** for compliance (real-time transaction screening and risk scoring), and **Kryptos** for market intelligence (institutional-grade research). For the Prismatic platform, Chainalysis provides the gold standard for cryptocurrency compliance screening, far exceeding what raw blockchain explorer data from [Blockchain.com](@/osint/blockchain-com.md) or [Etherscan](@/osint/etherscan.md) can provide alone.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **Entity Attribution** | Address-to-entity mapping (exchanges, darknet, ransomware, etc.) |
| **[Risk Score](@/glossary/risk-score.md)s** | Address and transaction risk ratings (low, medium, high, severe) |
| **Cluster Analysis** | Address clustering identifying wallets controlled by same entity |
| **Transaction Flows** | Visual fund flow tracing across hops and chains |
| **[Sanctions Screening](@/glossary/sanctions-screening.md)** | Real-time screening against OFAC, EU, and other sanctions lists |
| **DeFi Interactions** | [Protocol](@/glossary/protocol.md)-level tracking (Uniswap, Aave, Tornado Cash, etc.) |
| **Cross-Chain** | Tracing across bridge transactions (BTC to ETH, L2 bridges) |
| **Historical Data** | Full historical coverage since each blockchain's genesis |

### Attribution Categories

| Category | Risk Level | Examples |
|----------|------------|---------|
| **Sanctions** | Severe | OFAC SDN-listed cryptocurrency addresses |
| **Darknet Market** | High | Hydra, AlphaBay, Silk Road addresses |
| **Ransomware** | High | REvil, Conti, LockBit payment addresses |
| **Stolen Funds** | High | Addresses holding proceeds of hacks |
| **Mixer/Tumbler** | Medium-High | Tornado Cash, Wasabi, CoinJoin transactions |
| **Scam** | Medium-High | Ponzi schemes, phishing, pig butchering addresses |
| **P2P Exchange** | Medium | Peer-to-peer exchange addresses |
| **Exchange** | Low | Regulated cryptocurrency exchanges |

## Integration with Prismatic

Chainalysis provides enterprise-grade cryptocurrency compliance for the Prismatic platform, integrating with the dual-jurisdiction sanctions screening pipeline alongside [OFAC](@/osint/ofac.md) and [EU Sanctions](@/osint/eu-sanctions.md).

```elixir
# Screen a cryptocurrency address for risk
{:ok, risk} = Chainalysis.screen_address("bc1q...")
# => %{
#   address: "bc1q...",
#   asset: "BTC",
#   risk_score: :high,
#   risk_rating: 8.5,
#   cluster: %{
#     name: "Unknown Entity",
#     category: :unnamed,
#     size: 47
#   },
#   exposure: %{
#     direct: [%{category: :exchange, name: "Binance", percentage: 45.2}],
#     indirect: [%{category: :darknet_market, name: "Hydra", percentage: 3.1, hops: 2}]
#   },
#   sanctions_match: false,
#   alerts: ["Indirect exposure to darknet market within 2 hops"]
# }

# Real-time transaction screening (KYT)
{:ok, screening} = Chainalysis.kyt_screen_transfer(
  asset: "ETH",
  direction: :received,
  transfer_reference: "0xabc123...",
  address: "0x742d35Cc..."
)

# Trace fund flows through the blockchain
{:ok, flow} = Chainalysis.trace_flows("bc1q...",
  direction: :both,
  depth: 5,
  min_value_usd: 1000
)

# Get entity attribution for an address
{:ok, entity} = Chainalysis.get_attribution("bc1q...")

# Screen against sanctions lists
{:ok, sanctions} = Chainalysis.sanctions_screen("0x742d35Cc...")

# Monitor address for future activity
{:ok, _} = Chainalysis.create_alert(
  address: "bc1q...",
  conditions: [min_value_usd: 10_000],
  notify: :webhook
)
```

### Crypto Compliance Pipeline

```elixir
defmodule PrismaticCompliance.Crypto.ComplianceScreener do
  @moduledoc """
  Enterprise cryptocurrency compliance screening using Chainalysis
  for risk scoring and OFAC/EU sanctions matching.
  """

  def screen_crypto_address(address, asset \\ "BTC") do
    tasks = [
      Task.async(fn -> Chainalysis.screen_address(address) end),
      Task.async(fn -> Ofac.check_crypto_address(address) end),
      Task.async(fn -> get_blockchain_data(address, asset) end)
    ]

    [chainalysis, ofac, blockchain] = Task.await_many(tasks, 30_000)

    {:ok, %{
      address: address,
      asset: asset,
      chainalysis_risk: extract_ok(chainalysis),
      ofac_match: extract_ok(ofac),
      blockchain_data: extract_ok(blockchain),
      composite_risk: calculate_composite_risk(chainalysis, ofac),
      action_required: determine_action(chainalysis, ofac),
      screened_at: DateTime.utc_now()
    }}
  end

  defp determine_action(chainalysis, ofac) do
    cond do
      match?({:ok, %{sanctions_match: true}}, chainalysis) -> :block_immediately
      match?({:ok, %{match: true}}, ofac) -> :block_immediately
      match?({:ok, %{risk_score: :high}}, chainalysis) -> :enhanced_review
      match?({:ok, %{risk_score: :medium}}, chainalysis) -> :standard_review
      true -> :clear
    end
  end
end
```

## Rate Limits and Access

| Product | Access | Typical Users |
|---------|--------|---------------|
| **KYT Standard** | Enterprise contract | Exchanges, fintechs |
| **KYT Complete** | Enterprise contract | Financial institutions, 100+ chains |
| **Reactor** | Enterprise license | Law enforcement, investigators |
| **Kryptos** | Research subscription | Institutional investors, researchers |

### Authentication
API key and secret required. Enterprise onboarding process with compliance review.

## Use Cases

### Regulatory Compliance
- Real-time transaction screening for VASP (Virtual Asset Service Provider) obligations
- Automated sanctions screening against [OFAC](@/osint/ofac.md) and [EU](@/osint/eu-sanctions.md) lists
- Travel Rule compliance for cross-border cryptocurrency transfers

### Financial Crime Investigation
- Trace ransomware payments through blockchain to identify cash-out points
- Investigate cryptocurrency money laundering through mixers and DeFi
- Support law enforcement with court-admissible blockchain evidence

### Risk Assessment
- Score cryptocurrency addresses for onboarding decisions
- Monitor customer transaction patterns for suspicious activity (SAR filing)
- Assess counterparty risk for OTC and institutional trades

## Related Sources

- [Blockchain.com](@/osint/blockchain-com.md) - Bitcoin blockchain explorer for raw data
- [Etherscan](@/osint/etherscan.md) - Ethereum blockchain explorer and analytics
- [Elliptic](@/osint/elliptic.md) - Crypto risk management and compliance
- [Crystal Blockchain](@/osint/crystal-blockchain.md) - Blockchain analytics and visualization
- [OFAC](@/osint/ofac.md) - US sanctions including cryptocurrency addresses
- [EU Sanctions](@/osint/eu-sanctions.md) - European Union sanctions compliance

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Cryptocurrency compliance in [security rating](@/glossary/security-rating.md)s
