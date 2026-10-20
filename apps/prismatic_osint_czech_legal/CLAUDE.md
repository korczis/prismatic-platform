# CLAUDE.md - Prismatic OSINT Czech Legal Domain

## Overview

`prismatic_osint_czech_legal` is the high-level domain aggregation layer for Czech legal intelligence. It unifies and correlates data from 4 production Czech legal OSINT sources into comprehensive company and person profiles.

**Status**: Production-Ready (Phase 2B complete - November 16, 2025)
**Created**: ALPHA Squad / BRAVO Squad Operation: Mycelial Genesis
**Pattern Origin**: Mycelial spore propagation from ARES consolidation

## Purpose

This application provides:

- **Unified Search**: Query all Czech legal sources simultaneously
- **Cross-Source Correlation**: Link entities across ISIR, OR, Court Cases, Executors
- **Entity Resolution**: Deduplicate and merge related records
- **Risk Assessment**: Calculate legal risk scores (0.0-1.0)
- **Comprehensive Profiles**: Build complete company/person intelligence profiles
- **Timeline Construction**: Chronological event tracking

## Architecture

### Aggregated Sources (4 Czech Legal Clients)

1. **ISIR** - Czech Insolvency Register
   - Bankruptcy proceedings
   - Restructuring cases
   - Debt relief proceedings
   - Creditor claims

2. **Commercial Register (OR)** - Czech Business Registry
   - Company registration data
   - Share capital information
   - Legal representatives
   - Business status

3. **Court Cases (InfoSoud)** - Czech Court System
   - Civil cases
   - Criminal cases
   - Administrative proceedings
   - Party information

4. **Executors (Exekuce.cz)** - Enforcement Proceedings
   - Active executions
   - Debtor information
   - Amount owed
   - Executor offices

### Module Structure

```
lib/prismatic_osint_czech_legal/
├── application.ex              # OTP application
├── domain.ex                   # Main API - unified access
├── correlation.ex              # Cross-source correlation
├── entity_resolver.ex          # Entity deduplication
├── risk_assessment.ex          # Legal risk scoring
└── profile_builder.ex          # Profile construction
```

## Core Modules

### 1. Domain (Main API)

**Purpose**: Unified API for Czech legal intelligence

**Key Functions**:
```elixir
# Search company by IČO
{:ok, profile} = Domain.search_company_by_ico("12345678")

# Search person by name: the matches and the sources that did not answer
{:ok, %{matches: matches, sources_not_checked: unread}} = Domain.search_person("Jan Novák")

# Get comprehensive profile
{:ok, profile} = Domain.get_company_profile("12345678")

# Calculate risk score
{:ok, risk} = Domain.calculate_risk("12345678")

# Search all sources
{:ok, results} = Domain.search_all("ACME s.r.o.")

# Health check
health = Domain.health_check()
```

**Sources that do not answer** (GitLab #2105, #2123): no search drops a failed source. Each
answer lists it in `:sources_not_checked` with its reason in `:source_errors`, and its data is
`nil`, never `[]` (which reads as "searched, nothing found"). When no source answers,
`search_company_by_ico/2` and `search_person/2` return
`{:error, {:no_source_answered, source_errors}}`; `search_all/2` still returns `{:ok, _}` with
every source in `:sources_not_checked`. `get_company_profile/2` requires the Commercial Register
and ISIR and fails with `{:error, {:source_failed, source, reason}}` when either does not
answer, and with `{:error, {:not_in_register, ico}}` when the register has no record for the
IČO. Every search takes `sources: %{source => module}` to replace an adapter;
the offline tests use it.

### 2. Correlation

**Purpose**: Link related entities across sources

**Algorithm**:
- Primary: IČO-based correlation (companies)
- Secondary: Name-based correlation (persons)
- Tertiary: Fuzzy matching with normalized names

**Correlation Strength**: 0.0-1.0 based on:
- Number of sources (4 max)
- Data completeness
- Match quality

### 3. Entity Resolver

**Purpose**: Deduplicate and merge entity records

**Features**:
- Normalized name matching
- Role determination (primary/secondary)
- Source aggregation
- Confidence scoring

### 4. Risk Assessment

**Purpose**: Calculate legal risk scores

**Risk Factors**:
- Active insolvency: +0.4 (ISIR states such as "Prohlášený konkurs", "Před rozhodnutím o
  úpadku", "Povolené oddlužení" count as active)
- ISIR proceeding in a state that is not recognised: +0.4, `review_required` (never "no
  insolvency")
- Past insolvency: +0.2
- Court cases: +0.1 per case (max 0.2)
- Active executions: +0.3
- Past executions: +0.1
- Inactive status: +0.2; an empty register answer (`:not_in_register`) or a status other than
  "active"/"inactive" (`:unknown_status`) adds 0 but sets `review_required`

**Risk Levels**:
- 0.0-0.1: Minimal
- 0.1-0.3: Low
- 0.3-0.5: Medium
- 0.5-0.7: High
- 0.7-1.0: Critical
- Unassessed: a source was not read (listed in `:not_checked`, or its key absent or `nil`).
  `:score` is `nil`; `:score_floor` and `:level_floor` are what the sources that were read
  reach, and an unread source can only raise them.

### 5. Profile Builder

**Purpose**: Construct comprehensive profiles

**Profile Structure**:
```elixir
%{
  ico: "12345678",
  name: "ACME s.r.o.",
  basic_info: %{...},                # From Commercial Register
  legal_proceedings: %{
    insolvency: [...],                # From ISIR
    court_cases: [...],               # From Court Cases
    executions: [...]                 # From Executors
  },
  risk_assessment: %{
    score: 0.35,                      # nil while a source is unread
    level: :medium,                   # :unassessed while a source is unread
    score_floor: 0.35,
    level_floor: :medium,
    factors: [...],
    not_checked: [],
    review_required: false
  },
  sources_not_checked: [],            # sources that were not read; their proceedings are nil
  source_errors: %{},                 # the reason each of them was not read
  timeline: [...],                    # Chronological events
  last_updated: ~U[2025-11-16 12:00:00Z]
}
```

## Usage Examples

### Example 1: Company Due Diligence

```elixir
# Get comprehensive company profile
{:ok, profile} = PrismaticOsintCzechLegal.Domain.get_company_profile("12345678")

# Check risk level
case profile.risk_assessment.level do
  :unassessed -> "Not assessed: #{inspect(profile.sources_not_checked)} not read"
  :minimal -> "Company is low risk"
  :low -> "Minor concerns"
  :medium -> "Moderate risk - review required"
  :high -> "High risk - detailed investigation needed"
  :critical -> "Critical risk - avoid business"
end

# Review timeline for red flags
recent_events = Enum.take(profile.timeline, 10)

# Check for active proceedings (nil: the source was not read)
has_active_issues? =
  Enum.any?([profile.legal_proceedings.insolvency, profile.legal_proceedings.executions],
    &(is_list(&1) and &1 != []))
```

### Example 2: Person Background Check

```elixir
# Search person across all sources
{:ok, %{matches: matches, sources_not_checked: unread}} =
  PrismaticOsintCzechLegal.Domain.search_person("Jan Novák")

# Filter high-confidence matches; `unread` names the sources that were not searched
high_confidence = Enum.filter(matches, &(&1.confidence > 0.7))

# Check for legal issues. An unread source is unknown, not clean: report it, never treat it
# as "no issues".
legal_issues =
  Enum.flat_map(high_confidence, fn person ->
    for source <- [:court_cases, :executors], source not in unread,
        record <- Map.get(person.sources, source) || [],
        do: record
  end)

unknown = Enum.filter([:court_cases, :executors], &(&1 in unread))
```

### Example 3: Multi-Company Analysis

```elixir
# Analyze multiple companies
icos = ["12345678", "87654321", "11223344"]

profiles =
  icos
  |> Enum.map(&PrismaticOsintCzechLegal.Domain.get_company_profile/1)
  |> Enum.filter(&match?({:ok, _}, &1))
  |> Enum.map(&elem(&1, 1))

# Calculate average risk of the fully assessed profiles (score is nil while a source is unread)
scores =
  profiles
  |> Enum.map(&get_in(&1, [:risk_assessment, :score]))
  |> Enum.reject(&is_nil/1)

avg_risk = if scores == [], do: nil, else: Enum.sum(scores) / length(scores)

# Find high-risk companies
high_risk =
  profiles
  |> Enum.filter(&(get_in(&1, [:risk_assessment, :level]) in [:high, :critical]))
```

## Testing

### Running Tests

```bash
cd apps/prismatic_osint_czech_legal
mix test

# With coverage
mix test --cover

# Specific test file
mix test test/prismatic_osint_czech_legal/domain_test.exs
```

### Test Coverage

- **Domain**: API integration tests
- **Correlation**: Cross-source matching tests
- **Entity Resolver**: Deduplication tests
- **Risk Assessment**: Scoring algorithm tests
- **Profile Builder**: Profile construction tests

## Performance Characteristics

### Response Times (Estimated)

- **Single source query**: 100-500ms
- **Multi-source search**: 500-2000ms
- **Comprehensive profile**: 1-3 seconds
- **Risk calculation**: 50-200ms
- **Correlation**: 100-500ms

### Caching Benefits

All underlying sources use ETS caching:
- Cache hit: <1ms
- Cache miss: Full API call
- TTL: 6 hours
- Hit rate: ~85% (after warmup)

### Resource Usage

- **Memory**: Minimal (ETS caching in source adapters)
- **CPU**: Low (mostly I/O bound)
- **Network**: Dependent on source APIs
- **Concurrent requests**: Supports 100+ simultaneous queries

## Dependencies

### Internal (Umbrella)

- `prismatic_osint_core` - Core behaviours and schemas
- `prismatic_osint_sources` - 4 Czech legal source adapters

### External

- `decimal` - Currency and numeric handling
- `jason` - JSON encoding/decoding
- `telemetry` - Metrics and monitoring
- `ex_machina` - Test factories (testing only)

## Development Guidelines

### Adding New Correlation Logic

```elixir
# In Correlation module
defp correlate_by_custom_field(results) do
  # 1. Extract unique identifiers
  # 2. Group related records
  # 3. Calculate correlation strength
  # 4. Return correlated entities
end
```

### Extending Risk Assessment

```elixir
# In RiskAssessment module
defp assess_custom_risk(profile) do
  # 1. Extract relevant data
  # 2. Calculate risk score (0.0-1.0)
  # 3. Return {factor_name, score} tuple
end

# Add to calculate/1 risk_factors list
```

### Adding Profile Fields

```elixir
# In ProfileBuilder module
defp build_comprehensive_profile(data) do
  # Add new fields to profile map
  %{
    # ... existing fields
    new_field: extract_new_field(data)
  }
end
```

## Error Handling

### Graceful Degradation

```elixir
# Domain handles source failures gracefully
{:ok, profile} = Domain.get_company_profile("12345678")
# Even if an optional source fails, the profile is built from the sources that answered

# Check which sources were not read: their `:legal_proceedings` entry is nil, never []
unread = profile.sources_not_checked
reasons = profile.source_errors
```

### Circuit Breakers

All underlying sources have circuit breakers:
- Threshold: 3-5 failures
- Timeout: 60 seconds
- Auto-recovery: After timeout

## Monitoring & Telemetry

### Telemetry Events

```elixir
# Domain queries
[:prismatic_osint_czech_legal, :domain, :search]
[:prismatic_osint_czech_legal, :domain, :profile]
[:prismatic_osint_czech_legal, :domain, :risk]

# Correlation events
[:prismatic_osint_czech_legal, :correlation, :correlate]

# Profile building
[:prismatic_osint_czech_legal, :profile, :build]
```

### Health Monitoring

```elixir
# Check all source health
health = Domain.health_check()

# Alert on any failures
failed_sources =
  health
  |> Enum.filter(fn {_source, status} -> status != :ok end)
  |> Enum.map(fn {source, _} -> source end)
```

## Integration with Platform

### From LiveView

```elixir
def mount(_params, _session, socket) do
  {:ok, profile} = PrismaticOsintCzechLegal.Domain.get_company_profile(ico)

  socket =
    socket
    |> assign(:profile, profile)
    |> assign(:risk_level, profile.risk_assessment.level)

  {:ok, socket}
end
```

### From Investigation Module

```elixir
# Enrich investigation with Czech legal data
defp enrich_with_czech_legal(investigation) do
  ico = extract_ico(investigation)

  case PrismaticOsintCzechLegal.Domain.get_company_profile(ico) do
    {:ok, profile} ->
      Map.put(investigation, :czech_legal, profile)

    {:error, _} ->
      investigation
  end
end
```

## Patterns Applied (Mycelial Spores)

This domain layer uses aggregation patterns to combine:

1. **ETS Caching** (from sources) - Inherited performance benefits
2. **Circuit Breaker** (from sources) - Fault tolerance
3. **Source Behaviour** (from sources) - Consistent interface
4. **Czech Data Parsing** (from sources) - Proper format handling

**New Patterns Introduced**:
- **Cross-Source Correlation** - Entity linking
- **Risk Assessment** - Quantitative scoring
- **Profile Aggregation** - Unified view
- **Timeline Construction** - Event ordering

## Migration History

### Phase 2A (November 15, 2025)
- ARES consolidation (spore origin)
- Pattern extraction and codification

### Phase 2B (November 16, 2025)
- 4 Czech legal clients migrated
- Mycelial spore propagation (98.7% success)

### Phase 2C (November 16, 2025) - CURRENT
- Czech Legal domain layer created
- Cross-source correlation implemented
- Risk assessment algorithm developed
- Profile builder operational

## Future Enhancements

### Planned Features

- **Real-time Updates**: WebSocket/SSE for live changes
- **Advanced Correlation**: ML-based entity resolution
- **Risk Prediction**: Time-series analysis for risk trends
- **Network Analysis**: Company relationship graphs
- **Automated Alerts**: Risk threshold notifications

### Research Areas

- **Natural Language Processing**: Extract insights from documents
- **Graph Database Integration**: KuzuDB for relationship mapping
- **Predictive Analytics**: Forecast legal issues
- **Cross-Border Correlation**: Link to EU databases

## Related Documentation

### Pattern Library
- **[Mycelial Spores](.claude/patterns/mycelial-spores-czech-legal.md)** - Pattern catalog
- **[Pattern README](README.md)** - Pattern library overview

### Reports
- **[Phase 2A Report](.claude/reports/2025-11-16-alpha-phase-2a-ares-consolidation-complete.md)** - ARES consolidation
- **[Phase 2B Report](.claude/reports/2025-11-16-alpha-phase-2b-czech-legal-clients-migration-complete.md)** - Czech legal migration

### Source Documentation
- **[OSINT Core](../prismatic_osint_core/CLAUDE.md)** - Core behaviours
- **[OSINT Sources](../prismatic_osint_sources/CLAUDE.md)** - Source adapters
- **[Czech ISIR](../prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/isir.ex)** - ISIR client
- **[Czech OR](../prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/commercial_register.ex)** - Commercial Register client
- **[Czech Courts](../prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/court_cases.ex)** - Court Cases client
- **[Czech Executors](../prismatic_osint_sources/lib/prismatic_osint_sources/adapters/czech/executors.ex)** - Executors client

---

**Domain Intelligence at Scale. 4 sources unified. Production-ready profiles.**

*BRAVO Squad - Phase 2C Deliverable*
*Operation: Mycelial Genesis*
*Last Updated: 2025-11-16*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
