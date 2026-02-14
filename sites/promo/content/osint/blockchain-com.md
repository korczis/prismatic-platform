+++
title = "Blockchain.com"
weight = 42
[extra]
icon = "currency"
color = "cyan"
category = "global"
type = "crypto"
module = "BlockchainCom"
source_type = "crypto"
description = "Blockchain explorer and analytics - Bitcoin and Ethereum transaction tracing and wallet analysis"
has_api = true
url = "https://www.blockchain.com/explorer"
rate_limit = "Free: rate limited, API key available"
capabilities = ["Transaction Lookup", "Address Balance", "Block Explorer", "Wallet Clustering", "Payment Verification", "Network Statistics"]
+++

## Overview

Blockchain.com is one of the oldest and most widely used blockchain explorers, providing real-time access to Bitcoin and Ethereum transaction data. Founded in 2011, its explorer allows analysts to trace cryptocurrency flows across wallets, verify transaction histories, examine block details, and investigate address clustering patterns. With over 80 million wallets created on its platform, Blockchain.com also provides network statistics and market data.

For [OSINT](@/glossary/osint.md) and financial crime investigations, blockchain explorers are essential tools for tracing cryptocurrency payments associated with ransomware, fraud, sanctions evasion, and money laundering. Blockchain.com's explorer provides the raw transaction data that feeds more advanced analytics tools.

## Key Features

- Real-time Bitcoin and Ethereum transaction lookup and tracing
- Address balance and transaction history with full detail
- Block-level data including miner information and fees
- Network statistics and mempool monitoring

## Data Points

| Data Type | Description |
|-----------|-------------|
| **Transactions** | Sender, recipient, amount, fee, confirmations, timestamp |
| **Address Data** | Balance, total received, total sent, transaction count |
| **Block Information** | Block height, hash, miner, size, transaction count |
| **Network Stats** | Hash rate, difficulty, mempool size, average fees |
| **Unspent Outputs** | UTXO data for Bitcoin addresses |
| **Token Transfers** | ERC-20 token movements on Ethereum |

## API Access

Blockchain.com provides a [REST API](@/glossary/rest-api.md) at `https://blockchain.info/` (Bitcoin) and supports Ethereum through its explorer. The API offers transaction lookups, address queries, block data, and market statistics. Basic access is free with [rate limiting](@/glossary/rate-limiting.md). API keys are available for higher quotas. The API supports single address queries, multi-address queries, and raw transaction data. [WebSocket](@/glossary/websocket.md) feeds are available for real-time transaction monitoring.

## Use Cases

- Tracing cryptocurrency flows in ransomware and fraud investigations
- Verifying cryptocurrency payments and transaction confirmations
- Investigating wallet addresses associated with known threat actors
- Monitoring addresses on sanctions lists for new transaction activity
- Building transaction graphs to identify cryptocurrency laundering patterns

## Integration

Prismatic Platform integrates Blockchain.com as the primary cryptocurrency intelligence source. Wallet addresses discovered during investigations are automatically queried for balance, transaction history, and associated addresses. Transaction data feeds into the platform's financial intelligence pipeline, where it is correlated with sanctions lists (OFAC, EU) and [threat intelligence](@/glossary/threat-intelligence.md) databases. The adapter supports monitoring mode for alerting on new transactions to watched addresses.

## Related Sources

- [OFAC](/osint/ofac/) - US sanctions list with designated cryptocurrency addresses
- [EU Sanctions](/osint/eu-sanctions/) - EU sanctions for compliance screening
- [VirusTotal](/osint/virustotal/) - Malware analysis often revealing crypto wallets
- [ThreatFox](/osint/threatfox/) - Malware IOCs including ransom payment addresses
- [AlienVault OTX](/osint/alienvault-otx/) - Threat intelligence with crypto indicators
