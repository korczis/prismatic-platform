+++
title = "Crystal Blockchain"
weight = 53
[extra]
category = "global"
type = "crypto"
module = "CrystalBlockchain"
description = "Blockchain analytics platform providing transaction monitoring, visualization, and compliance for cryptocurrency investigations"
has_api = true
url = "https://crystalblockchain.com"
rate_limit = "Plan-dependent enterprise contracts"
capabilities = ["Transaction Tracing", "Wallet Analysis", "Risk Scoring", "AML Compliance", "Cluster Analysis", "Cross-Chain Tracking", "Visual Graph Explorer", "Real-Time Monitoring"]
+++

## Overview

Crystal Blockchain, developed by Bitfury Group, provides blockchain analytics for cryptocurrency transaction monitoring, compliance, and investigation. The platform covers Bitcoin, Ethereum, and multiple other blockchains, offering risk scoring, entity attribution, transaction tracing, and a powerful visual graph explorer that enables investigators to follow fund flows across the blockchain.

Crystal distinguishes itself through its visual investigation interface and detailed entity reports. The Crystal graph explorer allows investigators to interactively expand transaction graphs, filter by time period and amount, and identify clusters of related addresses. The platform's risk scoring considers both direct and indirect exposure to categories including darknet markets, ransomware, mixers, stolen funds, and sanctioned entities.

For the Prismatic platform, Crystal serves as a third-party validation source alongside [Chainalysis](@/osint/chainalysis.md) and [Elliptic](@/osint/elliptic.md). In high-stakes compliance scenarios, having multiple independent analytics providers is essential for demonstrating due diligence. Crystal's graph visualization capabilities are also particularly valuable for producing investigation reports and court evidence that communicate complex fund flows to non-technical audiences.

## Data Coverage

| Data Type | Description |
|-----------|-------------|
| **[Risk Score](@/glossary/risk-score.md)s** | Address and transaction risk ratings (0-100 scale) |
| **Entity Attribution** | Address labels for known entities (exchanges, services, etc.) |
| **Cluster Data** | Address groupings by common ownership patterns |
| **Transaction Graphs** | Interactive visual fund flow exploration |
| **[Sanctions Screening](@/glossary/sanctions-screening.md)** | OFAC, EU, UN sanctions list matching |
| **Entity Reports** | Detailed profiles of known cryptocurrency entities |
| **Cross-Chain Data** | Bitcoin, Ethereum, Litecoin, and additional chains |
| **Real-Time Alerts** | Configurable monitoring for address activity |

### Risk Scoring Model

```
Crystal Risk Assessment
    |
    +-- Direct Risk: Immediate counterparty category
    |       Exchange (low), Mixer (medium), Darknet (high), Sanctions (critical)
    |
    +-- Indirect Risk: Exposure through intermediaries (up to N hops)
    |       Weighted by distance and proportion of funds
    |
    +-- Behavioral Risk: Transaction patterns and timing analysis
    |       Structuring, rapid movement, unusual amounts
    |
    v
Composite Risk Score (0-100) with category breakdown
```

## Integration with Prismatic

Crystal Blockchain provides visual investigation capabilities and independent risk assessment for the Prismatic platform's cryptocurrency compliance pipeline.

```elixir
# Analyze a cryptocurrency address
{:ok, analysis} = CrystalBlockchain.analyze_address("bc1q...")
# => %{
#   address: "bc1q...",
#   risk_score: 42,
#   risk_level: :medium,
#   entity: nil,
#   cluster_size: 23,
#   first_seen: ~U[2023-06-15 00:00:00Z],
#   last_seen: ~U[2025-12-01 00:00:00Z],
#   total_received_btc: 15.234,
#   total_sent_btc: 14.891,
#   exposure: %{
#     exchange: 78.5,
#     unknown: 15.2,
#     mixer: 6.3
#   }
# }

# Trace transaction flow
{:ok, flow} = CrystalBlockchain.trace_flow("bc1q...",
  direction: :incoming,
  depth: 5,
  min_btc: 0.01
)

# Get entity report
{:ok, entity} = CrystalBlockchain.entity_report("binance")

# Screen against sanctions
{:ok, sanctions} = CrystalBlockchain.sanctions_screen("0x742d35Cc...")

# Monitor address for new transactions
{:ok, monitor} = CrystalBlockchain.create_monitor(
  address: "bc1q...",
  alert_threshold_btc: 1.0,
  webhook_url: "https://prismatic.io/hooks/crystal"
)

# Batch risk assessment
{:ok, batch} = CrystalBlockchain.batch_assess([
  "bc1q...", "1A1zP1...", "3J98t1..."
])
```

### Triple-Provider Compliance Pipeline

```elixir
defmodule PrismaticCompliance.Crypto.TripleProviderScreener do
  @moduledoc """
  Maximum-confidence cryptocurrency compliance using three independent
  analytics providers for critical screening decisions.
  """

  def critical_screen(address, asset) do
    tasks = [
      Task.async(fn -> Chainalysis.screen_address(address) end),
      Task.async(fn -> Elliptic.screen_wallet(address) end),
      Task.async(fn -> CrystalBlockchain.analyze_address(address) end),
      Task.async(fn -> Ofac.check_crypto_address(address) end)
    ]

    [chainalysis, elliptic, crystal, ofac] = Task.await_many(tasks, 30_000)

    {:ok, %{
      address: address,
      providers: %{
        chainalysis: extract_ok(chainalysis),
        elliptic: extract_ok(elliptic),
        crystal: extract_ok(crystal)
      },
      ofac: extract_ok(ofac),
      consensus: calculate_three_way_consensus(chainalysis, elliptic, crystal),
      confidence: provider_agreement_score(chainalysis, elliptic, crystal),
      action: determine_critical_action(chainalysis, elliptic, crystal, ofac),
      screened_at: DateTime.utc_now()
    }}
  end
end
```

## Rate Limits and Access

| Product | Access | Features |
|---------|--------|----------|
| **Crystal Expert** | Enterprise | Full investigation, graph explorer |
| **Crystal Compliance** | Enterprise | Automated screening, monitoring |
| **Crystal API** | Enterprise | Programmatic risk scoring |
| **Crystal Reports** | Per-report | Individual entity reports |

### Authentication
API key required. Enterprise contracts with tiered access levels.

## Use Cases

### Visual Investigation
- Interactive graph exploration of cryptocurrency fund flows
- Generate visual evidence packages for court proceedings
- Map complex money laundering networks through cluster analysis

### Compliance Automation
- Automated screening of incoming cryptocurrency deposits
- [Real-time monitoring](@/capabilities/real-time-monitoring.md) of high-risk addresses
- Batch processing for customer portfolio screening

### Multi-Provider Validation
- Cross-validate risk assessments from [Chainalysis](@/osint/chainalysis.md) and [Elliptic](@/osint/elliptic.md)
- Demonstrate comprehensive due diligence to regulators
- Resolve disagreements between primary screening providers

## Related Sources

- [Chainalysis](@/osint/chainalysis.md) - Enterprise blockchain analytics leader
- [Elliptic](@/osint/elliptic.md) - Crypto compliance with holistic screening
- [Blockchain.com](@/osint/blockchain-com.md) - Bitcoin blockchain raw data
- [Etherscan](@/osint/etherscan.md) - Ethereum blockchain explorer
- [OFAC](@/osint/ofac.md) - US sanctions including cryptocurrency addresses

## Related Platform Components

- [OSINT Core](@/apps/prismatic-osint-core.md) - Core OSINT framework and adapter layer
- [Prismatic Perimeter](@/apps/prismatic-perimeter.md) - Cryptocurrency risk in [security rating](@/glossary/security-rating.md)s
