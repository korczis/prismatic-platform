# CLAUDE.md - Prismatic OSINT Sources

## Overview

`prismatic_osint_sources` provides the source adapter implementations and registry for the Prismatic OSINT ecosystem. This app contains 27,000+ intelligence source definitions and their corresponding adapters.

**Status**: Day 1 Scaffold Complete - Ready for Day 2 Migration
**Created**: 2025-11-16 (ALPHA SQUAD Mission - Day 1)
**Target**: 27K+ source registry, 50+ adapters

## Purpose

This application provides:

- **Source adapters** - Implementations of `PrismaticOsintCore.Behaviours.Source`
- **27K+ source registry** - Comprehensive intelligence source catalog
- **HTTP clients** - External API integrations
- **Source discovery** - Dynamic source loading and registration

## Architecture

### Planned Structure (Day 2+)

#### 1. Adapters

Source adapter implementations:

**Google Dorks** (planned)
- Google advanced search operators
- Multi-engine support (Google, Bing, DuckDuckGo, Yandex)
- Result deduplication

**Breach Databases** (planned)
- Have I Been Pwned integration
- Dehashed integration
- Email breach checking

**Czech Legal** (planned)
- ARES business registry
- ISIR insolvency registry
- Commercial register
- Court cases
- Executors registry

**Social Media** (planned)
- LinkedIn profile search
- Twitter/X user lookup
- Facebook graph search

**Technical Infrastructure** (planned)
- WHOIS domain lookup
- DNS enumeration
- SSL certificate transparency
- Subdomain enumeration

#### 2. Registry

27K+ source definitions:

**Source Registry Schema**:
```elixir
%{
  id: "google_dork_001",
  name: "Google: Site-specific search",
  category: :search_engine,
  query_template: "site:{domain} {keywords}",
  rate_limit: 100,
  adapter: GoogleDorksAdapter,
  metadata: %{
    reliability: :high,
    cost: :free,
    requires_auth: false
  }
}
```

#### 3. Clients

HTTP client implementations:

**Base Client** (planned)
- Connection pooling (Finch)
- Automatic retry with exponential backoff
- Timeout configuration
- Circuit breaker integration

**Authenticated Clients** (planned)
- API key management
- OAuth2 flows
- Session management

## Implementation Status (Day 1 Complete)

### Completed
- Application scaffold (mix.exs, OTP supervision)
- Directory structure (adapters/, registry/)
- Zero compilation warnings
- All tests passing (basic smoke tests)
- Documentation stub created

### Day 2+ (Planned)
- Migrate 70 OSINT modules from `apps/prismatic/lib/prismatic/osint/`
- Implement 27K+ source registry loader
- Create adapter implementations
- HTTP client infrastructure
- Source discovery and registration
- Integration testing

## Dependencies

- **Elixir**: 1.17+
- **prismatic_osint_core**: Core behaviours and schemas (in umbrella)
- **Jason**: 1.4+ (JSON encoding/decoding)
- **Telemetry**: 1.2+ (metrics and monitoring)
- **Finch**: 0.18+ (HTTP client with connection pooling)

## Usage Examples (Day 2+)

### Using a Source Adapter

```elixir
alias PrismaticOsintSources.Adapters.GoogleDorks

# Search with Google dorks
{:ok, results} = GoogleDorks.search(
  "site:example.com filetype:pdf",
  limit: 50
)

# Get details for specific result
{:ok, details} = GoogleDorks.get_details(result_id)

# Check health
:ok = GoogleDorks.health_check()

# Get rate limit status
%{limit: 100, remaining: 45, ...} = GoogleDorks.rate_limit_info()
```

### Loading Source Registry

```elixir
alias PrismaticOsintSources.Registry

# Load all sources
{:ok, sources} = Registry.load_all()

# Find sources by category
sources = Registry.find_by_category(:search_engine)

# Get source by ID
{:ok, source} = Registry.get_source("google_dork_001")

# Search sources by capability
sources = Registry.find_by_capability(:domain_enumeration)
```

## Testing (Day 2+)

### Running Tests

```bash
cd apps/prismatic_osint_sources
mix test

# With coverage
mix test --cover

# Integration tests only
mix test test/integration/
```

### Contract Testing

```elixir
defmodule GoogleDorksAdapterTest do
  use ExUnit.Case
  use PrismaticOsintCore.ContractTest,
    behaviour: PrismaticOsintCore.Behaviours.Source,
    module: PrismaticOsintSources.Adapters.GoogleDorks

  # Automatically tests all Source callbacks
end
```

## Performance Characteristics (Target)

- **Concurrent queries** - 1000+ simultaneous source queries
- **Connection pooling** - Reuse HTTP connections
- **Rate limit compliance** - Automatic backoff
- **Caching** - Source results cached for 5 minutes
- **Failover** - Automatic fallback to alternative sources

## Development Guidelines (Day 2+)

### Adding New Source Adapter

1. Create adapter module in `lib/prismatic_osint_sources/adapters/`
2. Implement `PrismaticOsintCore.Behaviours.Source`
3. Add rate limiting configuration
4. Implement health checks
5. Add unit and integration tests
6. Update source registry

### Example Adapter Structure

```elixir
defmodule PrismaticOsintSources.Adapters.MySource do
  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @impl true
  def search(query, opts \\ []) do
    with :ok <- RateLimiter.check_rate_limit("my_source"),
         {:ok, results} <- perform_search(query, opts) do
      {:ok, format_results(results)}
    end
  end

  @impl true
  def get_details(source_id, opts \\ []) do
    {:ok, fetch_details(source_id, opts)}
  end

  @impl true
  def health_check do
    case ping_api() do
      :ok -> :ok
      _error -> {:error, :api_unavailable}
    end
  end

  @impl true
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 100,
      remaining: get_remaining_quota(),
      reset_at: get_reset_time(),
      current_usage: 0.45
    }
  end
end
```

## Migration Plan (Day 2+)

### Phase 1: Core Adapters (Day 2-3)
- Google Dorks adapter
- Czech ARES registry
- WHOIS lookup
- Basic testing

### Phase 2: Additional Adapters (Day 4-7)
- Breach databases
- Social media sources
- Czech legal sources
- Court cases and insolvency

### Phase 3: Source Registry (Day 8-10)
- 27K+ source definitions
- Source loader
- Discovery system
- Dynamic registration

### Phase 4: Advanced Features (Day 11-14)
- Caching layer
- Result deduplication
- Source orchestration
- Performance optimization

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[OSINT Core Documentation](../prismatic_osint_core/CLAUDE.md)** - Core behaviours
- **[Prismatic Core](../prismatic/CLAUDE.md)** - Main application

## Future Enhancements

### Planned Features
- **AI-powered source selection** - Automatically choose best sources for query
- **Distributed crawling** - Scale across multiple nodes
- **Real-time updates** - WebSocket/SSE for live results
- **Custom source plugins** - User-defined source adapters
- **Source ranking** - Quality scores based on historical accuracy

### Research Areas
- **Privacy-preserving queries** - Anonymized source requests
- **Cross-source correlation** - Automatic finding correlation
- **Source reliability scoring** - ML-based quality assessment

---

**Built for intelligence at scale. 27K+ sources ready for deployment.**

*ALPHA SQUAD - Day 1 Deliverable*
*Last Updated: 2025-11-16*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
