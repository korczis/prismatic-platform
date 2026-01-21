# Prismatic Crawler

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

**Specialized web crawling and data acquisition for Czech business registries and intelligence gathering.**

## Navigation

- **[Apps Overview](../README.md)** - All applications
- **[Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[Crawler Core](../prismatic_crawler_core/README.md)** - Foundation components

---

## Overview

Prismatic Crawler is a sophisticated, ethical web scraping system specifically designed for acquiring business intelligence from Czech government registries and business databases. Built with Elixir/OTP, it provides robust, resumable crawling with intelligent rate limiting and comprehensive error handling.

### Key Capabilities

- **Czech Registry Expertise**: Specialized crawlers for ARES, Justice.cz, ČÚZK (Property Registry), ISIR (Insolvency)
- **Podnikatel.cz Integration**: Business directory scraping with semantic data extraction
- **Intelligent Search**: Multi-strategy query analysis with fuzzy matching and Czech-specific handling
- **Resumable Sessions**: Persistent state management for long-running investigations
- **Ethical Scraping**: Built-in rate limiting, robots.txt compliance, respectful request patterns
- **Production Ready**: Finch HTTP client with connection pooling, circuit breakers, retry logic

## Quick Start

### Installation

Add to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_crawler, in_umbrella: true}
  ]
end
```

### Command-Line Usage

**Investigate a Czech business entity:**

```bash
# Start comprehensive investigation
mix czech_registry.investigate "Zdenek Svoboda"

# Monitor investigation progress
mix czech_registry.status czech_registry_a1b2c3d4_1640995200

# View complete investigation report
mix czech_registry.report czech_registry_a1b2c3d4_1640995200

# List all investigations
mix czech_registry.list
```

### Programmatic API

**Czech Registry Investigation:**

```elixir
# Start investigation
{:ok, investigation_id} =
  PrismaticCrawler.CzechRegistryCrawler.investigate("Target Name")

# Check all registries for matches
results = PrismaticCrawler.CzechRegistryCrawler.get_results(investigation_id)

# Results include:
# - ARES business registry matches
# - Commercial register entries
# - Property ownership records
# - Insolvency proceedings
# - Court records
# - Cross-registry correlation analysis
```

**Podnikatel.cz Search:**

```elixir
# Search company database
{:ok, _pid} = PrismaticCrawler.PodnikatelCrawler.search_company(
  "Company Name",
  max_pages: 10,
  extract_details: true,
  index_to_meilisearch: true
)

# Monitor progress
progress = PrismaticCrawler.PodnikatelCrawler.get_progress("Company Name")
# => %{current_page: 3, total_pages: 10, companies_found: 45}

# Retrieve discovered companies
companies = PrismaticCrawler.PodnikatelCrawler.get_companies("Company Name")
```

**Intelligent Search Strategies:**

```elixir
# Analyze complex query
analysis = PrismaticCrawler.SearchStrategy.analyze_query(
  "John Smith, Company ABC, Prague"
)

# Generates multiple search strategies:
# - Exact: "John Smith Company ABC Prague"
# - Person + location: "John Smith Prague"
# - Business + location: "Company ABC Prague"
# - With diacritics: "Praha", "Praga"
# - Individual components for maximum recall

IO.inspect(analysis.strategies)
```

## Supported Data Sources

### Czech Government Registries

| Registry | Description | Coverage | Update Frequency |
|----------|-------------|----------|------------------|
| **ARES** | Business Registry | All registered businesses | Real-time |
| **Justice.cz (OR)** | Commercial Register | Corporations, board members | Daily |
| **ČÚZK** | Property Registry | Land & building ownership | Real-time |
| **ISIR** | Insolvency Registry | Bankruptcies, restructuring | Daily |
| **Court System** | Court records | Civil, commercial, family cases | Weekly |

### Business Directories

| Source | Description | Data Quality | Rate Limit |
|--------|-------------|--------------|------------|
| **Podnikatel.cz** | Business directory | High | 1 req/sec |
| **Firmy.cz** | Company profiles | Medium | 2 req/sec |
| **CZSO** | Statistical Office | Authoritative | 1 req/2sec |

See [Czech OSINT Sources](../../../.claude/knowledge/06-osint/27k-sources/CZ/) for complete registry documentation.

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     Prismatic Crawler                            │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │ Czech        │  │ Podnikatel   │  │ Search       │          │
│  │ Registry     │  │ Crawler      │  │ Strategy     │          │
│  │ Crawler      │  │              │  │ Analyzer     │          │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │
│         │                 │                  │                   │
│         └─────────────────┴──────────────────┘                   │
│                           │                                      │
│         ┌─────────────────┴─────────────────┐                   │
│         │                                     │                   │
│  ┌──────▼───────┐  ┌──────────────┐  ┌──────▼───────┐          │
│  │ HTTP Client  │  │ State        │  │ Rate         │          │
│  │ (Finch)      │  │ Manager      │  │ Limiter      │          │
│  │              │  │ (ETS)        │  │ (ExRated)    │          │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │
│         │                 │                  │                   │
│         └─────────────────┴──────────────────┘                   │
│                           │                                      │
│                  ┌────────▼────────┐                             │
│                  │  Supervision    │                             │
│                  │  Tree           │                             │
│                  └─────────────────┘                             │
└─────────────────────────────────────────────────────────────────┘
                           │
        ┌──────────────────┼──────────────────┐
        │                  │                   │
┌───────▼────────┐ ┌──────▼──────┐  ┌────────▼────────┐
│ Prismatic      │ │ Meilisearch │  │ Prismatic Web   │
│ Storage (Ecto) │ │ (Search)    │  │ (Dashboards)    │
└────────────────┘ └─────────────┘  └─────────────────┘
```

## Crawling Strategies

### 1. Comprehensive Investigation (Czech Registry)

**Use Case**: Deep due diligence on Czech business entities or individuals

**Strategy**:
- Parallel search across all major registries
- Cross-registry correlation (e.g., link business ownership to property records)
- Historical data tracking (board membership changes, address changes)
- Relationship mapping (associated persons, related companies)

**Configuration**:
```elixir
config :prismatic_crawler, :czech_registry,
  registries: [:ares, :justice_or, :cuzk, :isir, :court_registry],
  correlation_depth: 3,  # How deep to follow relationships
  historical_lookback: 5_years,
  confidence_threshold: 0.75
```

### 2. Business Directory Mining (Podnikatel.cz)

**Use Case**: Market research, competitive intelligence, lead generation

**Strategy**:
- Pagination with state persistence
- Semantic extraction for search indexing
- Duplicate detection across sessions
- Progressive enhancement (basic → detailed profiles)

**Configuration**:
```elixir
config :prismatic_crawler, :podnikatel,
  max_pages_per_session: 100,
  extract_details: true,
  semantic_fields: [:name, :industry, :location, :contacts],
  meilisearch_index: "companies_cz"
```

### 3. Multi-Strategy Search

**Use Case**: Fuzzy queries with incomplete information

**Strategy**:
- Component extraction (names, companies, locations)
- Variation generation (with/without diacritics)
- Parallel search with result aggregation
- Confidence scoring and ranking

**Example**:
```elixir
# Input: "John Smith, Company ABC, Praha"
# Generates:
strategies = [
  %{type: :exact, query: "John Smith Company ABC Praha", weight: 1.0},
  %{type: :person_location, query: "John Smith Praha", weight: 0.9},
  %{type: :business_location, query: "Company ABC Praha", weight: 0.9},
  %{type: :person_only, query: "John Smith", weight: 0.7},
  %{type: :business_only, query: "Company ABC", weight: 0.7},
  %{type: :diacritic_variants, query: "Praga", weight: 0.6}
]
```

## Rate Limiting & Ethical Scraping

**Core Principles**:
1. **Respect robots.txt**: Always check and honor robots.txt directives
2. **Identify yourself**: Clear User-Agent with contact information
3. **Rate limiting**: Never exceed 1 request per second per domain
4. **Backoff strategies**: Exponential backoff on errors
5. **Legal compliance**: Only public data, respect copyright

**Implementation**:

```elixir
# Automatic rate limiting (30 requests per minute)
ExRated.check_rate(:crawler_rate_limit, 60_000, 30)

# Exponential backoff on retries
delay = base_delay * :math.pow(2, retry_count)

# Respectful User-Agent
{"User-Agent", "PrismaticCrawler/1.0 Business Intelligence (+https://github.com/korczis/prismatic)"}
```

**Registry-Specific Rate Limits**:

```elixir
@czech_registries %{
  ares: %{rate_limit: 1000},        # 1 request per second
  justice_or: %{rate_limit: 2000},  # 1 request per 2 seconds
  cuzk: %{rate_limit: 3000},        # 1 request per 3 seconds
  isir: %{rate_limit: 2500}         # Conservative approach
}
```

## State Management

**Persistent Sessions** enable long-running investigations that survive crashes:

```elixir
# Session state includes:
%PrismaticCrawler.StateManager{
  session_id: "czech_registry_abc123_1640995200",
  start_time: ~U[2024-01-01 10:00:00Z],
  last_update: ~U[2024-01-01 10:15:30Z],
  total_urls_discovered: 1234,
  total_urls_processed: 856,
  total_urls_failed: 12,
  visited_urls: #MapSet<[...]>,
  retry_queue: [...],
  status: :in_progress
}

# Resume after crash
{:ok, state} = StateManager.get_state(session_id)
CzechRegistryCrawler.resume(session_id)
```

## HTTP Client Configuration

**Finch Connection Pooling**:

```elixir
# Application supervision tree
{Finch,
  name: PrismaticCrawler.Finch,
  pools: %{
    :default => [
      size: 50,           # Connection pool size
      count: 10,          # Number of pools
      conn_opts: [
        timeout: 30_000,
        receive_timeout: 30_000
      ]
    ]
  }
}
```

**Retry Logic**:

```elixir
# Intelligent retry with circuit breaker
@max_retries 3
@retry_delays [1000, 2000, 5000]  # Progressive backoff

# Retry on transient errors
retry_statuses = [429, 503, 502, 504]

# Circuit breaker pattern
# - 5 consecutive failures → open circuit
# - 30 second recovery period
# - Half-open state for testing recovery
```

## Testing

### Unit Tests

```bash
# Run all tests
mix test

# Run specific crawler tests
mix test test/prismatic_crawler/czech_registry_crawler_test.exs

# Run with coverage
mix test --cover
```

### Integration Tests

```elixir
# Test with VCR-style recorded responses
defmodule PrismaticCrawler.IntegrationTest do
  use ExUnit.Case

  @tag :external
  test "Czech registry search returns valid results" do
    {:ok, results} = CzechRegistryCrawler.search_ares("Test Company")
    assert length(results) > 0
    assert %{ico: _, name: _, address: _} = hd(results)
  end
end
```

## Performance Characteristics

| Operation | Latency (p50) | Latency (p99) | Throughput |
|-----------|---------------|---------------|------------|
| **ARES Search** | 850ms | 2.1s | 30 req/min |
| **Justice.cz Search** | 1.2s | 3.5s | 20 req/min |
| **Podnikatel.cz Page** | 650ms | 1.8s | 50 req/min |
| **State Persistence** | 5ms | 15ms | 10k ops/sec |

## Configuration

**Application Config** (`config/config.exs`):

```elixir
config :prismatic_crawler,
  # HTTP client settings
  http_timeout: 30_000,
  max_retries: 3,

  # Rate limiting (requests per minute)
  rate_limit: 30,

  # State persistence
  state_backup_enabled: true,
  state_backup_file: "crawler_state.backup",

  # Czech registry specific
  czech_registry: [
    enabled_registries: [:ares, :justice_or, :cuzk, :isir],
    correlation_enabled: true,
    historical_data: true
  ],

  # Storage integration
  storage_adapter: :ecto,
  meilisearch_enabled: true
```

## Production Deployment

### Supervision Tree

```elixir
# Robust error handling with restart strategies
children = [
  # HTTP client pool
  {Finch, name: PrismaticCrawler.Finch, pools: finch_pools()},

  # State manager (permanent worker)
  {PrismaticCrawler.StateManager, strategy: :one_for_one},

  # Optional: Dynamic supervisor for crawler sessions
  {DynamicSupervisor,
    name: PrismaticCrawler.SessionSupervisor,
    strategy: :one_for_one}
]

opts = [strategy: :one_for_one, name: PrismaticCrawler.Supervisor]
Supervisor.start_link(children, opts)
```

### Monitoring

**Telemetry Events**:

```elixir
# Crawler performance metrics
[:prismatic_crawler, :request, :start]
[:prismatic_crawler, :request, :stop]
[:prismatic_crawler, :request, :exception]

# State management
[:prismatic_crawler, :state, :update]
[:prismatic_crawler, :session, :start]
[:prismatic_crawler, :session, :complete]

# Registry-specific metrics
[:prismatic_crawler, :czech_registry, :search]
[:prismatic_crawler, :podnikatel, :page_processed]
```

**Health Checks**:

```elixir
# Check crawler health
PrismaticCrawler.health_check()
# => %{
#   finch_pool: :healthy,
#   state_manager: :healthy,
#   active_sessions: 3,
#   rate_limit_status: :ok
# }
```

## Compliance & Legal

### Data Usage Policy

- **Public Data Only**: Only scrapes publicly accessible data
- **No Authentication Bypass**: Never attempts to bypass login or paywalls
- **Respect Copyright**: Does not republish copyrighted content
- **Czech Law Compliance**: Adheres to Czech data protection regulations
- **GDPR Compliance**: Handles personal data according to GDPR

### Robots.txt Compliance

```elixir
# Always check robots.txt before crawling
defp check_robots_txt(base_url) do
  robots_url = URI.merge(base_url, "/robots.txt")

  case HttpClient.get(robots_url) do
    {:ok, %{body: body}} ->
      parse_and_respect_robots_txt(body)
    _ ->
      # Conservative: disallow if robots.txt unavailable
      {:error, :robots_txt_unavailable}
  end
end
```

## Documentation

- **[CLAUDE.md](./CLAUDE.md)** - Comprehensive API reference and architecture details
- **[AGENTS.md](./AGENTS.md)** - AI agent deployment guide for crawler development
- **[Czech OSINT Knowledge Base](../../../.claude/knowledge/06-osint/27k-sources/CZ/)** - Registry-specific documentation
- **[Root CLAUDE.md](../../CLAUDE.md)** - Prismatic platform overview

## Contributing

### Adding New Data Sources

1. **Create Crawler Module**: Implement crawler-specific logic
2. **Define Extraction Rules**: Specify data extraction patterns
3. **Add Rate Limiting**: Configure respectful request rates
4. **Add Tests**: Unit and integration tests
5. **Update Documentation**: Add to supported sources list

See [AGENTS.md](./AGENTS.md) for agent-assisted development workflow.

### Code Quality Standards

- **Dialyzer**: All public APIs must have `@spec` typespecs
- **Credo**: Pass all Credo checks
- **Test Coverage**: Minimum 80% coverage
- **Documentation**: All modules need `@moduledoc`, all functions need `@doc`

## AIAD Integration

### Related Agents
- **[crawler-development-specialist](.aiad/agents/)** - Crawler domain expertise
- **[intel-osint-specialist](.aiad/agents/osint/)** - OSINT operations
- **[backend-performance-engineer](.aiad/agents/)** - Performance optimization

### Related Commands
- **/investigate** - Entity investigation command
- **/crawl** - Crawling operations command
- **/osint** - OSINT operations

### Doctrine Compliance
- **NO MERCY, NO DOUBTS** - Zero-tolerance quality enforcement
- **Ethical Scraping** - Rate limiting, robots.txt compliance
- **NABLA** - Epistemic uncertainty handling

## License

Part of the Prismatic Platform - see root LICENSE file.

## Links

- **[CLAUDE.md](./CLAUDE.md)** - Detailed architecture
- **[Crawler Core](../prismatic_crawler_core/CLAUDE.md)** - Foundation components
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - All 393 agents
- **[Command Registry](../../.claude/COMMAND_REGISTRY.md)** - All 189 commands

---

*Part of [Prismatic Platform](../../README.md) - Enterprise-grade OSINT Infrastructure*
*Built with Elixir, Finch, Floki, ExRated, Broadway, GenStage*
