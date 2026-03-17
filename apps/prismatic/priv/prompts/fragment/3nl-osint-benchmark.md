+++
title = "3NL OSINT Benchmark Fragment"
description = "**Category**: Performance Validation"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "reusable", "3nl-osint-benchmark"]
source = "aiad/fragments"
source_file = ".aiad/fragments/3nl-osint-benchmark.frag.md"
provider = "any"
variables = []
complexity = "intermediate"
stability = "stable"
token_estimate = 596
use_cases = ["Composable prompt building", "Integration with other prompts"]
related_prompts = []
output_type = "text"
output_properties = {"response": "string"}
date_created = "2026-03-17"
date_updated = "2026-03-17"
+++

# 3NL OSINT Benchmark Fragment

**Version**: 1.0.0
**Category**: Performance Validation
**Methodology**: 3NL Refined Analysis

---

## Quick Reference

### Run All Benchmarks
```bash
mix benchmark.osint
```

### Quick Validation
```bash
mix benchmark.osint --quick
```

### Comprehensive Analysis
```bash
mix benchmark.osint --comprehensive
```

### Category-Specific
```bash
mix benchmark.osint --category threat_intelligence
mix benchmark.osint --category czech_intelligence
```

### With Reports
```bash
mix benchmark.osint --report
```

---

## Coverage Matrix

| Category | Adapters | Suites | Total |
|----------|----------|--------|-------|
| Threat Intelligence | 7 | 8 | 56 |
| Domain Intelligence | 7 | 8 | 56 |
| Email Intelligence | 6 | 7 | 42 |
| IP Intelligence | 6 | 8 | 48 |
| Crypto Intelligence | 6 | 8 | 48 |
| Breach Intelligence | 6 | 8 | 48 |
| Social Intelligence | 7 | 7 | 49 |
| Czech Intelligence | 8 | 9 | 72 |
| **TOTAL** | **53** | **63** | **419** |

---

## 3NL Architecture

```
L1 (Logic):     Systematic execution, reproducible results
L2 (Neural):    Pattern recognition, anomaly detection
L3 (Linguistic): Human-readable reports, actionable insights
```

---

## Performance Budgets

```yaml
init: 5ms
lookup: 50-200ms
search: 300-500ms
batch_10: 100ms
rate_limit: 1ms
error: 10ms
```

---

## Test Suite Pattern (7±2)

Based on Miller's Law:

1. `01_init` - Initialization
2. `02_lookup` - Primary lookup
3. `03_search` - Search/query
4. `04_details` - Detail retrieval
5. `05_rate_limit` - Rate limiting
6. `06_batch` - Batch processing
7. `07_error` - Error handling
8. `08_config` - Configuration (optional)
9. `09_special` - Domain-specific (optional)

---

## Output Files


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```
benchmarks/osint/
├── *_benchmark.html          # Interactive HTML
├── *_benchmark.json          # Machine-readable
├── 3nl_benchmark_report.md   # Markdown summary
└── 3nl_benchmark_report.json # Unified JSON
```

---

## AIAD Integration

- **Command**: `/benchmark-osint`
- **Agent**: `osint-benchmark-specialist`
- **Pipeline**: `osint-benchmark`
- **Mix Task**: `mix benchmark.osint`

---

## Key Adapters by Category

### Threat Intelligence
VirusTotal, Shodan, Censys, AbuseIPDB, AlienVault, ThreatCrowd, Pulsedive

### Domain Intelligence
Crtsh, DnsDumpster, DomainBigData, BuiltWith, SSLMate, PassiveTotal, SecurityTrails

### Email Intelligence
HIBP, Dehashed, EmailRep, FullContact, Clearbit, Hunter

### IP Intelligence
BGPView, BinaryEdge, GreyNoise, IPInfo, IPQualityScore, Onyphe

### Crypto Intelligence
Etherscan, BlockchainCom, CrystalBlockchain, Chainalysis, Elliptic, CoinGecko

### Breach Intelligence
HIBP, Dehashed, IntelligenceX, LeakCheck, Snusbase, SpyCloud

### Social Intelligence
Twitter, LinkedIn, Facebook, Instagram, Reddit, Telegram, Discord

### Czech Intelligence
ARES, Justice, ISIR, CUZK, CommercialRegister, CourtCases, Executors, HlidacStatu

---

## Statistical Analysis

- **P50**: Median latency
- **P95**: Production-realistic upper bound
- **P99**: Tail latency for SLA
- **Budget Compliance**: 100% target

---

**Fragment Authority**: OSINT Benchmark Specialist
**Last Updated**: 2025-12-28

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
