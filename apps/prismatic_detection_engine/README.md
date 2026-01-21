# Prismatic Detection Engine

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Universal multi-vector detection and comparison platform for white hat operations with ML-powered analysis.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[OSINT Core](../prismatic_osint_core/README.md)** - OSINT foundation

---

## Overview

The Prismatic Detection Engine provides comprehensive, multi-vector detection and comparison capabilities designed for white hat operations. It unifies 5 specialized detection vectors into a single API with cross-vector correlation analysis.

### Detection Vectors

| Vector | Purpose | Key Capabilities |
|--------|---------|------------------|
| **A: Entity Correlation** | OSINT entity detection | 33+ source correlation, fuzzy matching |
| **B: Threat Analysis** | Security threat detection | IOC analysis, behavioral patterns, APT recognition |
| **C: Quality Validation** | Data quality assessment | 4-dimension scoring, source reliability |
| **D: Pattern Detection** | ML-powered anomaly detection | Isolation Forest, clustering, statistical methods |
| **E: Competitive Intelligence** | Market analysis | SWOT, Porter's Five Forces, innovation tracking |

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_detection_engine, in_umbrella: true}
```

### Basic Usage

```elixir
# Run comprehensive detection across all vectors
{:ok, results} = PrismaticDetectionEngine.UniversalDetector.detect_all(
  target_entity,
  vectors: [:entity, :threat, :quality, :pattern, :competitive],
  analysis_depth: :standard
)

# Individual vector detection
{:ok, entities} = PrismaticDetectionEngine.detect_entities(search_params)
{:ok, threats} = PrismaticDetectionEngine.detect_threats(indicators)
{:ok, quality} = PrismaticDetectionEngine.validate_quality(dataset)
{:ok, patterns} = PrismaticDetectionEngine.detect_patterns(data)
{:ok, intel} = PrismaticDetectionEngine.analyze_competitive_landscape(params)
```

## Architecture

```
UniversalDetector (Main API)
├── EntityCorrelator (Vector A)    # OSINT correlation across 33+ sources
├── ThreatAnalyzer (Vector B)      # Security threat & behavioral analysis
├── QualityValidator (Vector C)    # Data quality across 4 dimensions
├── PatternDetector (Vector D)     # ML anomaly detection
└── CompetitiveAnalyzer (Vector E) # Market intelligence & strategy
```

### Integration Points

```
Detection Engine
├── OSINT Domains (4 apps)
│   ├── Czech Legal (4 sources)
│   ├── EU Institutions (13 sources)
│   ├── Business Financial (8 sources)
│   └── Social Media (8 sources)
├── Storage Core (traits/protocols)
├── ML Libraries (Nx/Scholar/Explorer)
└── Telemetry (monitoring/metrics)
```

## Key Features

### Vector A: Entity Correlation
- **Identifier Matching**: IČO, LEI, VAT, Company Numbers
- **Fuzzy Name Matching**: International variants, corporate suffixes
- **Address Normalization**: Geographic correlation
- **Confidence Scoring**: 0.0-1.0 with factor breakdown

### Vector B: Threat Detection
- **IOC Analysis**: IPs, domains, hashes, URLs, emails
- **Behavioral Analysis**: C2, exfiltration, lateral movement
- **Attack Pattern Recognition**: APT groups, ransomware families
- **Risk Assessment**: Severity scoring with recommendations

### Vector C: Quality Validation
- **Four Dimensions**: Completeness, Accuracy, Consistency, Timeliness
- **Source Reliability**: Cross-source validation and ranking
- **Quality Trends**: Historical analysis and degradation detection
- **Quality Grading**: A+ to F scoring system

### Vector D: Pattern Detection
- **Statistical Methods**: Z-score, IQR, statistical outliers
- **Machine Learning**: Isolation Forest, clustering algorithms
- **Fraud Detection**: Transaction patterns, behavioral anomalies
- **Network Analysis**: Community detection, centrality measures

### Vector E: Competitive Intelligence
- **Market Landscape**: Competitor identification and positioning
- **Innovation Tracking**: Patent analysis, R&D monitoring
- **Strategic Analysis**: SWOT, Porter's Five Forces
- **Financial Intelligence**: Revenue, funding, performance metrics

## ML Integration

- **Nx** - Numerical computing
- **Scholar** - ML algorithms
- **Explorer** - Data analysis
- **Flow** - Parallel processing

## Performance

### Throughput (per second)

| Vector | Single Detection | Batch (100) | Parallel (4 cores) |
|--------|------------------|-------------|---------------------|
| Entity Correlation | ~50 ops/s | ~2,000 | ~8,000 |
| Threat Detection | ~100 ops/s | ~5,000 | ~20,000 |
| Quality Validation | ~200 ops/s | ~10,000 | ~40,000 |
| Pattern Detection | ~30 ops/s | ~1,500 | ~6,000 |

### Latency (99th percentile)

| Operation | Cold Start | Warm Cache |
|-----------|------------|------------|
| Universal Detection | <2s | <200ms |
| Single Vector | <500ms | <50ms |
| Cross-Vector Correlation | <800ms | <100ms |

## Configuration

```elixir
config :prismatic_detection_engine,
  entity_correlation: %{
    default_threshold: 0.7,
    max_results: 100,
    cache_ttl: :timer.hours(1)
  },
  threat_detection: %{
    severity_threshold: :medium,
    analysis_depth: :standard,
    cache_ttl: :timer.minutes(15)
  },
  quality_validation: %{
    dimensions: [:completeness, :accuracy, :consistency, :timeliness],
    weights: %{completeness: 0.3, accuracy: 0.3, consistency: 0.2, timeliness: 0.2}
  },
  pattern_detection: %{
    algorithms: [:statistical, :isolation_forest, :clustering],
    anomaly_threshold: 0.8
  }
```

## White Hat Use Cases

### Due Diligence & KYC
```elixir
{:ok, results} = UniversalDetector.detect_all(company_data,
  vectors: [:entity, :quality, :competitive],
  analysis_depth: :deep
)
```

### Security Assessment
```elixir
{:ok, security_results} = UniversalDetector.detect_all(network_data,
  vectors: [:threat, :pattern, :quality],
  threat_options: %{severity_threshold: :low, include_behavioral: true}
)
```

### Fraud Detection
```elixir
{:ok, fraud_results} = UniversalDetector.detect_all(transaction_data,
  vectors: [:pattern, :entity, :quality],
  pattern_options: %{analysis_type: :fraud_detection}
)
```

## Testing

```bash
cd apps/prismatic_detection_engine
mix test

# Test specific vectors
mix test test/prismatic_detection_engine/entity_correlator_test.exs
mix test test/prismatic_detection_engine/threat_analyzer_test.exs
mix test test/prismatic_detection_engine/quality_validator_test.exs
mix test test/prismatic_detection_engine/pattern_detector_test.exs
```

## Dependencies

### Umbrella Dependencies
- `prismatic_osint_core` - OSINT foundation
- `prismatic_osint_sources` - Source adapters
- `prismatic_osint_czech_legal` - Czech legal sources
- `prismatic_osint_eu_institutions` - EU sources
- `prismatic_osint_business_financial` - Business sources
- `prismatic_storage_core` - Storage traits

### External Dependencies
- `nx` ~> 0.6 - Numerical computing
- `scholar` ~> 0.3 - ML algorithms
- `explorer` ~> 0.8 - Data analysis
- `flow` ~> 1.2 - Parallel processing

## AIAD Integration

### Related Agents
- **[detection-engine-specialist](.aiad/agents/)** - Detection domain expertise
- **[osint-intelligence-operative](.aiad/agents/osint/)** - OSINT operations

### Related Commands
- **/detect** - Universal detection command
- **/investigate** - Deep investigation
- **/analyze** - Analysis operations

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **NABLA** - Epistemic uncertainty handling
- **White Hat Operations** - Ethical intelligence gathering

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[OSINT Core](../prismatic_osint_core/CLAUDE.md)** - OSINT foundation
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade OSINT Infrastructure*
*Mission Status: COMPLETE - Universal Detection Engine Operational*
