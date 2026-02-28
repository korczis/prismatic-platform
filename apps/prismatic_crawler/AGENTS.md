---
title: "Prismatic Crawler - Agent Deployment Guide"
version: "0.1.0"
category: "agent-guides"
type: "domain-specific"
status: "active"
priority: "high"
created: "2025-10-01"
updated: "2025-10-01"
author: "Prismatic Platform Team"
maintainer: "korczis"
tags: ["agents", "crawler-development", "czech-intelligence", "osint", "web-scraping", "deployment-guide"]
classification: "internal"
security_level: "confidential"
references:
  - type: "internal"
    link: "../../../.claude/agents/domain/crawler-development-specialist.md"
    description: "Primary crawler development agent"
  - type: "internal"
    link: "../../../.claude/agents/domain/intel-osint-specialist.md"
    description: "OSINT intelligence specialist"
  - type: "internal"
    link: "../../../.claude/AGENT_REGISTRY.md"
    description: "Complete agent registry"
  - type: "internal"
    link: "./CLAUDE.md"
    description: "Comprehensive API documentation"
related_files:
  - "lib/prismatic_crawler/czech_registry_crawler.ex"
  - "lib/prismatic_crawler/podnikatel_crawler.ex"
  - "lib/prismatic_crawler/http_client.ex"
---

# AGENTS.md - Prismatic Crawler Agent Deployment Guide

## Overview

This guide specifies the **mandatory agent deployment patterns** for all development, maintenance, and operational work on the Prismatic Crawler application. The crawler system's complexity—spanning Czech registry expertise, ethical scraping, state management, and performance optimization—requires coordinated agent collaboration.

**CRITICAL**: Agent usage is **strictly mandatory** for all work on this application. See [Root CLAUDE.md](../../CLAUDE.md#mandatory-agent-usage-requirement) for enforcement policy.

## Table of Contents

1. [Agent Ecosystem Overview](#agent-ecosystem-overview)
2. [Primary Agents](#primary-agents)
3. [Supporting Agents](#supporting-agents)
4. [Deployment Patterns](#deployment-patterns)
5. [Use Case: Adding New Data Source](#use-case-adding-new-data-source)
6. [Use Case: Performance Optimization](#use-case-performance-optimization)
7. [Use Case: Czech Registry Enhancement](#use-case-czech-registry-enhancement)
8. [Use Case: Debugging Crawler Issues](#use-case-debugging-crawler-issues)
9. [Use Case: Security Audit](#use-case-security-audit)
10. [Agent Collaboration Workflows](#agent-collaboration-workflows)

## Agent Ecosystem Overview

### Hierarchical Agent Structure

```
┌─────────────────────────────────────────────────────────────────┐
│                    Supreme Command Layer                         │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  /supreme_coordinator        - Cross-domain orchestration       │
│  /prismatic_supreme_commander - Platform-wide decisions         │
│  /strategic_command          - Architectural decisions          │
│  /tactical_command           - Implementation coordination      │
│                                                                  │
└──────────────────────────────┬──────────────────────────────────┘
                               │
                               │ Delegates to
                               │
┌──────────────────────────────▼──────────────────────────────────┐
│                    Domain Specialists                            │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  PRIMARY AGENTS (Always Required):                              │
│  ✓ /crawler_development_specialist  - Web scraping expertise   │
│  ✓ /intel_osint_specialist          - OSINT operations         │
│                                                                  │
│  SUPPORTING AGENTS (Context-Dependent):                         │
│  • /backend_performance_engineer    - Performance optimization  │
│  • /database_core_specialist        - Data persistence         │
│  • /elixir_core_specialist          - Elixir patterns          │
│  • /qa_testing_specialist           - Testing strategies       │
│  • /security_specialist             - Security audits          │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### Agent Roles & Responsibilities

| Agent | Primary Responsibility | When to Deploy |
|-------|------------------------|----------------|
| **Crawler Development Specialist** | Web scraping patterns, extraction logic, rate limiting | ALL crawler work |
| **Intel OSINT Specialist** | Czech registry expertise, intelligence gathering | Czech-specific features |
| **Backend Performance Engineer** | Finch optimization, concurrent processing | Performance work |
| **Database Core Specialist** | Ecto persistence, state management | Storage integration |
| **Elixir Core Specialist** | GenServer patterns, OTP supervision | Core architecture |
| **QA Testing Specialist** | Test strategies, property-based testing | Quality assurance |
| **Security Specialist** | Ethical scraping, compliance, data protection | Security features |

## Primary Agents

### 1. Crawler Development Specialist

**Agent**: `/crawler_development_specialist`

**Specialization**: Advanced web scraping, anti-detection, Czech data sources

**Expertise**:
- Assisted crawler development pipeline with AI-powered analysis
- Page structure analysis and extraction target identification
- Automatic Elixir/Floki/Playwright code generation
- Rate limiting and anti-detection techniques
- Performance optimization for crawlers
- Czech news source integration (Seznam Zprávy, iDNES.cz, Aktuálně.cz)

**Deployment Pattern**:

```bash
# ALWAYS deploy for:
# - New crawler implementation
# - Extraction logic changes
# - Rate limiting adjustments
# - Performance optimization
# - Anti-detection enhancement

# Example session start:
/crawler_development_specialist

Task: Implement new crawler for Czech Statistical Office (CZSO)

Context:
- Target: https://www.czso.cz
- Data: Economic indicators, business statistics
- Requirements: Rate limit 1 req/2sec, robots.txt compliance
- Integration: Store in Ecto, index in Meilisearch

Expected Deliverables:
1. Crawler module with GenServer pattern
2. Extraction rules for key data points
3. Rate limiting configuration
4. Error handling and retry logic
5. Tests (unit + integration)
6. Documentation
```

**Key Capabilities**:

- **Automated Page Analysis**: DOM structure detection, extraction target suggestions
- **Code Generation**: Complete Elixir crawler modules with best practices
- **Czech-Specific Patterns**: Diacritics handling, address parsing, registry navigation
- **Anti-Detection**: User-agent rotation, request timing, fingerprinting avoidance
- **Performance Patterns**: Concurrent scraping, backpressure handling, connection pooling

### 2. Intel OSINT Specialist

**Agent**: `/intel_osint_specialist`

**Specialization**: Open-source intelligence, Czech registry systems, due diligence

**Expertise**:
- Czech government registry expertise (ARES, Justice.cz, ČÚZK, ISIR)
- OSINT data acquisition methodologies
- Cross-registry correlation techniques
- Intelligence gathering workflows
- Compliance with Czech data protection laws

**Deployment Pattern**:

```bash
# ALWAYS deploy for:
# - Czech registry integration
# - Cross-registry correlation
# - Intelligence gathering features
# - Due diligence workflows
# - Data source evaluation

# Example session start:
/intel_osint_specialist

Task: Enhance cross-registry correlation algorithm

Context:
- Current: Basic name matching across ARES, Justice.cz, ČÚZK
- Issue: False positives with common names
- Goal: Improve accuracy to >95% confidence

Requirements:
1. Multi-factor matching (name + address + dates)
2. Confidence scoring algorithm
3. Temporal consistency validation
4. Risk flag identification
5. Performance: <500ms correlation time

Expected Deliverables:
- Enhanced correlation algorithm
- Confidence scoring implementation
- Test suite with real-world cases
- Performance benchmarks
```

**Key Capabilities**:

- **Registry Navigation**: Expert knowledge of Czech registry systems and APIs
- **Data Correlation**: Advanced entity resolution across multiple sources
- **Intelligence Analysis**: Pattern detection, relationship mapping, timeline construction
- **Compliance**: GDPR compliance, ethical data handling, legal frameworks
- **Czech Market Expertise**: Understanding of Czech business structures, legal entities

## Supporting Agents

### 3. Backend Performance Engineer

**Agent**: `/backend_performance_engineer`

**When to Deploy**: Performance optimization, connection pooling, concurrent processing

**Collaboration Pattern**:

```bash
/backend_performance_engineer + /crawler_development_specialist

Task: Optimize Finch connection pooling for 10x throughput increase

Current Performance:
- Throughput: 30 requests/min
- p95 latency: 2.5s
- Connection pool: 50 conns, 10 pools

Target Performance:
- Throughput: 300 requests/min
- p95 latency: <1s
- Maintain rate limit compliance

Focus Areas:
1. Connection pool tuning
2. Concurrent crawler sessions
3. Request batching strategies
4. Memory usage optimization
```

### 4. Database Core Specialist

**Agent**: `/database_core_specialist`

**When to Deploy**: Ecto integration, state persistence, data modeling

**Collaboration Pattern**:

```bash
/database_core_specialist + /crawler_development_specialist

Task: Implement efficient state persistence for 100k+ concurrent sessions

Requirements:
- ETS for hot data (active sessions)
- PostgreSQL for cold data (historical sessions)
- <10ms read latency
- Automatic archival after 30 days
- Crash recovery with <1min RTO

Deliverables:
- Hybrid storage implementation
- Migration strategy
- Performance benchmarks
- Monitoring integration
```

### 5. Elixir Core Specialist

**Agent**: `/elixir_core_specialist`

**When to Deploy**: OTP design, GenServer patterns, supervision trees

**Collaboration Pattern**:

```bash
/elixir_core_specialist + /crawler_development_specialist

Task: Redesign supervision tree for fault tolerance

Current Issues:
- Single StateManager failure crashes all sessions
- No graceful degradation on Finch pool exhaustion
- Circuit breaker not integrated with supervision

Requirements:
1. :one_for_one strategy with proper restart limits
2. DynamicSupervisor for crawler sessions
3. Circuit breaker as supervised process
4. Health monitoring integration
```

### 6. QA Testing Specialist

**Agent**: `/qa_testing_specialist`

**When to Deploy**: Test design, property-based testing, quality assurance

**Collaboration Pattern**:

```bash
/qa_testing_specialist + /crawler_development_specialist

Task: Design comprehensive test suite for Czech Registry Crawler

Test Categories:
1. Unit tests: Extraction logic, normalization
2. Integration tests: Live registry access (VCR-style mocking)
3. Property tests: Data normalization invariants
4. Contract tests: Registry API compatibility
5. Performance tests: Throughput, latency benchmarks

Quality Standards:
- 80%+ code coverage
- All public APIs have specs
- All extraction rules have tests
- Performance regression detection
```

### 7. Security Specialist

**Agent**: `/security_specialist`

**When to Deploy**: Security audits, compliance, ethical scraping

**Collaboration Pattern**:

```bash
/security_specialist + /crawler_development_specialist

Task: Security audit of crawler system

Audit Scope:
1. Ethical scraping compliance
   - Robots.txt adherence
   - Rate limiting enforcement
   - User-Agent identification
   - Data usage policy

2. Data protection
   - GDPR compliance
   - PII handling
   - Data retention policies
   - Encryption at rest

3. Attack surface
   - Injection vulnerabilities
   - XXE attacks in HTML parsing
   - DOS protection
   - Credential management

Deliverables:
- Security audit report
- Vulnerability fixes
- Compliance checklist
- Best practices documentation
```

## Deployment Patterns

### Pattern 1: New Feature Development

**Standard Flow**:

```
1. Strategic Planning
   └─> /strategic_command
       ├─> Architectural decisions
       └─> Technology selection

2. Domain Expertise
   └─> /crawler_development_specialist (primary)
       ├─> Technical design
       ├─> Implementation approach
       └─> Performance considerations

3. Specialized Knowledge
   └─> /intel_osint_specialist (if Czech-specific)
       ├─> Registry expertise
       ├─> Compliance requirements
       └─> Data source evaluation

4. Quality Assurance
   └─> /qa_testing_specialist
       ├─> Test strategy
       ├─> Coverage requirements
       └─> Performance benchmarks

5. Implementation Review
   └─> /tactical_command
       ├─> Code review coordination
       ├─> Integration testing
       └─> Deployment planning
```

### Pattern 2: Bug Fix

**Rapid Response Flow**:

```
1. Issue Analysis
   └─> /crawler_development_specialist
       ├─> Root cause identification
       ├─> Impact assessment
       └─> Fix strategy

2. Implementation
   └─> /crawler_development_specialist + /elixir_core_specialist
       ├─> Fix implementation
       ├─> Regression prevention
       └─> Testing

3. Verification
   └─> /qa_testing_specialist
       ├─> Verify fix
       ├─> Regression tests
       └─> Performance validation
```

### Pattern 3: Performance Optimization

**Optimization Flow**:

```
1. Profiling
   └─> /backend_performance_engineer
       ├─> Identify bottlenecks
       ├─> Benchmark baseline
       └─> Optimization targets

2. Implementation
   └─> /crawler_development_specialist + /backend_performance_engineer
       ├─> Optimization code
       ├─> Load testing
       └─> Performance validation

3. Verification
   └─> /qa_testing_specialist
       ├─> Performance regression tests
       ├─> Stress testing
       └─> Production validation
```

## Use Case: Adding New Data Source

### Scenario: Add Crawler for Czech Chamber of Commerce

**Objective**: Implement crawler for https://www.komora.cz to extract business member directory.

**Agent Deployment**:

```bash
# Step 1: Strategic Planning
/strategic_command

Context: Add Czech Chamber of Commerce as data source
Requirements:
- Extract business member profiles
- Integration with existing Czech registry correlation
- Respect rate limits: 1 req/2sec
- Store in Ecto, index in Meilisearch

Decision Points:
1. Crawler architecture (GenServer vs Task.async_stream?)
2. State management strategy
3. Integration points with existing system
4. Performance targets

# Step 2: Crawler Development
/crawler_development_specialist

Task: Implement Chamber of Commerce crawler

Analysis Required:
1. Page structure analysis (https://www.komora.cz/clenove)
2. Extraction target identification
3. Pagination strategy
4. Rate limiting configuration

Deliverables:
- PrismaticCrawler.ChamberCrawler module
- Extraction rules configuration
- State management integration
- Error handling and retry logic

# Step 3: OSINT Integration
/intel_osint_specialist

Task: Integrate Chamber data with cross-registry correlation

Requirements:
1. Map Chamber data to unified company schema
2. Enhance correlation algorithm with Chamber membership data
3. Add Chamber as verification source for existing companies
4. Identify unique intelligence value (certifications, memberships)

# Step 4: Testing
/qa_testing_specialist

Task: Design test suite for Chamber crawler

Test Categories:
1. Unit tests for extraction rules
2. Integration tests with mocked responses
3. Property tests for data normalization
4. Performance tests (pagination, rate limiting)

Quality Gates:
- 80%+ coverage
- <2s average page processing time
- Zero rate limit violations in testing

# Step 5: Implementation Review
/tactical_command

Coordination:
- Code review
- Integration testing
- Documentation review
- Deployment readiness
```

**Implementation Steps**:

1. **Page Analysis** (Crawler Development Specialist):
```elixir
# Auto-generated extraction rules
extraction_rules = %{
  company_name: {:css, ".member-profile h3", :text},
  membership_type: {:css, ".member-type", :text},
  industry: {:css, ".member-industry", :text},
  certifications: {:css, ".certifications .cert", :text, :list},
  contact_person: {:css, ".contact-name", :text},
  website: {:css, ".member-website", {:attr, "href"}},

  # Nested address
  address: {:nested, ".address", %{
    street: {:css, ".street", :text},
    city: {:css, ".city", :text},
    zip: {:css, ".zip", :text}
  }}
}
```

2. **Crawler Module** (Crawler Development Specialist):
```elixir
defmodule PrismaticCrawler.ChamberCrawler do
  use GenServer
  require Logger

  alias PrismaticCrawler.{HttpClient, StateManager, Extractor}

  @base_url "https://www.komora.cz"
  @members_endpoint "/clenove"
  @rate_limit 2000  # 1 req per 2 seconds

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def search_members(query, opts \\ []) do
    GenServer.call(__MODULE__, {:search, query, opts})
  end

  # GenServer implementation...
end
```

3. **Integration** (OSINT Specialist):
```elixir
defmodule PrismaticCrawler.ChamberIntegration do
  @doc """
  Integrate Chamber data into cross-registry correlation.
  """
  def enhance_company_profile(company, chamber_data) do
    company
    |> add_membership_verification(chamber_data)
    |> add_certifications(chamber_data.certifications)
    |> increase_confidence_score(chamber_data)
  end

  defp add_membership_verification(company, chamber_data) do
    verification = %{
      source: :chamber_of_commerce,
      verified_at: DateTime.utc_now(),
      membership_type: chamber_data.membership_type,
      confidence_boost: 0.1
    }

    Map.update(company, :verifications, [verification], &([verification | &1]))
  end
end
```

4. **Testing** (QA Testing Specialist):
```elixir
defmodule PrismaticCrawler.ChamberCrawlerTest do
  use ExUnit.Case
  alias PrismaticCrawler.ChamberCrawler

  describe "search_members/2" do
    test "extracts company data correctly" do
      # VCR-style mocked response
      html = File.read!("test/fixtures/chamber_member_page.html")

      result = ChamberCrawler.extract_member_data(html)

      assert result.company_name == "Test Company s.r.o."
      assert result.membership_type == "Standard Member"
      assert "ISO 9001" in result.certifications
    end

    @tag :integration
    test "respects rate limiting" do
      start_time = System.monotonic_time(:millisecond)

      # Make 5 requests
      Enum.each(1..5, fn _ ->
        ChamberCrawler.search_members("test")
      end)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should take at least 8 seconds (4 delays * 2 seconds)
      assert duration >= 8000
    end
  end
end
```

## Use Case: Performance Optimization

### Scenario: 10x Throughput Increase for ARES Registry Crawler

**Objective**: Increase ARES crawler throughput from 30 to 300 requests/minute while maintaining compliance.

**Agent Deployment**:

```bash
# Step 1: Performance Analysis
/backend_performance_engineer

Task: Profile ARES crawler and identify bottlenecks

Current Metrics:
- Throughput: 30 req/min (0.5 req/sec)
- p50 latency: 850ms
- p95 latency: 2.1s
- p99 latency: 3.5s

Profiling Areas:
1. HTTP client overhead
2. Connection pool utilization
3. State management latency
4. Data extraction time
5. Storage write time

Tools: :fprof, :eprof, telemetry metrics

# Step 2: Optimization Strategy
/crawler_development_specialist + /backend_performance_engineer

Collaborative Task: Design optimization approach

Identified Bottlenecks:
1. Sequential processing (no parallelization)
2. Connection pool underutilized (50 conns, only 5 used)
3. ETS state writes on every request (unnecessary)
4. Floki parsing not optimized

Optimization Plan:
1. Implement concurrent crawling with Task.async_stream
2. Increase connection pool usage
3. Batch state updates (every 10 requests)
4. Optimize Floki selectors
5. Add caching layer for repeated queries

# Step 3: Implementation
/crawler_development_specialist

Implementation Tasks:
1. Refactor to concurrent processing
2. Optimize extraction rules
3. Implement batched state updates
4. Add intelligent caching

# Step 4: Validation
/qa_testing_specialist

Performance Testing:
1. Load testing with k6
2. Stress testing to find limits
3. Regression testing (functionality unchanged)
4. Production canary deployment
```

**Implementation Example**:

```elixir
# Before: Sequential processing
defp search_ares_sequential(queries) do
  Enum.map(queries, &search_single_query/1)
end

# After: Concurrent processing
defp search_ares_concurrent(queries) do
  queries
  |> Task.async_stream(
    &search_single_query/1,
    max_concurrency: 20,
    timeout: 30_000,
    on_timeout: :kill_task
  )
  |> Enum.map(fn
    {:ok, result} -> result
    {:exit, :timeout} -> {:error, :timeout}
  end)
end

# Batched state updates
defp batch_state_updates(updates) do
  updates
  |> Enum.chunk_every(10)
  |> Enum.each(&StateManager.batch_update/1)
end

# Optimized Floki extraction
# Before: Multiple Floki.find calls
def extract_company_old(html) do
  {:ok, doc} = Floki.parse_document(html)

  %{
    name: doc |> Floki.find(".company-name") |> Floki.text(),
    ico: doc |> Floki.find(".ico") |> Floki.text(),
    address: doc |> Floki.find(".address") |> Floki.text()
  }
end

# After: Single traversal
def extract_company_optimized(html) do
  {:ok, doc} = Floki.parse_document(html)

  # Single traversal with Floki.traverse
  Floki.traverse(doc, %{}, fn
    {"span", [{"class", "company-name"}], [name]}, acc ->
      {[], Map.put(acc, :name, name)}

    {"span", [{"class", "ico"}], [ico]}, acc ->
      {[], Map.put(acc, :ico, ico)}

    {"div", [{"class", "address"}], [address]}, acc ->
      {[], Map.put(acc, :address, address)}

    node, acc ->
      {[node], acc}
  end)
  |> elem(1)
end
```

**Performance Results**:

| Metric | Before | After | Improvement |
|--------|--------|-------|-------------|
| **Throughput** | 30 req/min | 300 req/min | 10x |
| **p50 Latency** | 850ms | 320ms | 2.7x faster |
| **p95 Latency** | 2.1s | 680ms | 3.1x faster |
| **p99 Latency** | 3.5s | 950ms | 3.7x faster |
| **CPU Usage** | 15% | 45% | Better utilization |
| **Memory** | 120MB | 180MB | Acceptable increase |

## Use Case: Czech Registry Enhancement

### Scenario: Add Historical Data Tracking to ARES Crawler

**Objective**: Track changes in company data over time (board members, addresses, ownership).

**Agent Deployment**:

```bash
# Step 1: OSINT Analysis
/intel_osint_specialist

Task: Design historical data tracking for ARES registry

Intelligence Requirements:
1. Track board member changes (appointments, resignations)
2. Monitor address changes (relocation patterns)
3. Detect ownership structure changes
4. Identify temporal anomalies (rapid changes = risk flag)

Data Schema:
- Event-based timeline
- Change detection algorithm
- Confidence scoring for changes
- Anomaly detection

# Step 2: Implementation Design
/crawler_development_specialist + /database_core_specialist

Collaborative Task: Design storage and crawling strategy

Storage Approach:
1. Event sourcing pattern (append-only timeline)
2. Snapshot + deltas for efficient queries
3. PostgreSQL JSONB for flexible schema
4. Indexes on company_id, event_type, event_date

Crawling Strategy:
1. Periodic full crawls (weekly)
2. Diff detection against last snapshot
3. Generate change events
4. Store in timeline table

# Step 3: Implementation
/crawler_development_specialist

Implementation:
1. Change detection logic
2. Event generation
3. Timeline storage
4. Anomaly detection rules

# Step 4: Testing
/qa_testing_specialist

Test Strategy:
1. Property tests: Timeline consistency
2. Integration tests: Change detection accuracy
3. Performance tests: Query performance with large timelines
```

**Implementation Example**:

```elixir
defmodule PrismaticCrawler.HistoricalTracking do
  @moduledoc """
  Track changes in Czech registry data over time.
  """

  alias PrismaticStorage.Adapter.Ecto

  def detect_changes(company_id, new_data) do
    case get_latest_snapshot(company_id) do
      nil ->
        # First crawl, create initial snapshot
        create_snapshot(company_id, new_data)

      previous_data ->
        # Detect changes
        changes = diff_company_data(previous_data, new_data)

        if changes != [] do
          # Generate change events
          events = Enum.map(changes, &create_change_event(company_id, &1))

          # Store events
          Enum.each(events, &store_event/1)

          # Create new snapshot
          create_snapshot(company_id, new_data)

          # Check for anomalies
          detect_anomalies(company_id, events)

          {:ok, events}
        else
          {:ok, :no_changes}
        end
    end
  end

  defp diff_company_data(old_data, new_data) do
    changes = []

    # Detect board member changes
    changes =
      if old_data.board_members != new_data.board_members do
        added = new_data.board_members -- old_data.board_members
        removed = old_data.board_members -- new_data.board_members

        member_changes =
          Enum.map(added, &%{type: :board_member_added, data: &1}) ++
          Enum.map(removed, &%{type: :board_member_removed, data: &1})

        changes ++ member_changes
      else
        changes
      end

    # Detect address change
    changes =
      if old_data.address != new_data.address do
        changes ++ [%{
          type: :address_changed,
          data: %{from: old_data.address, to: new_data.address}
        }]
      else
        changes
      end

    # Detect ownership change
    changes =
      if old_data.ownership != new_data.ownership do
        changes ++ [%{
          type: :ownership_changed,
          data: %{from: old_data.ownership, to: new_data.ownership}
        }]
      else
        changes
      end

    changes
  end

  defp create_change_event(company_id, change) do
    %{
      company_id: company_id,
      event_type: change.type,
      event_data: change.data,
      event_date: DateTime.utc_now(),
      source: :ares_registry,
      confidence_score: calculate_change_confidence(change)
    }
  end

  defp detect_anomalies(company_id, events) do
    # Get recent events (last 90 days)
    recent_events = get_recent_events(company_id, days: 90)

    all_events = recent_events ++ events

    # Anomaly detection rules
    anomalies = []

    # Rule 1: Rapid board member turnover (3+ changes in 30 days)
    board_changes =
      Enum.filter(all_events, &(&1.event_type in [:board_member_added, :board_member_removed]))

    if length(board_changes) >= 3 do
      anomalies = anomalies ++ [%{
        type: :rapid_board_turnover,
        severity: :high,
        description: "#{length(board_changes)} board member changes in 90 days"
      }]
    end

    # Rule 2: Multiple address changes (2+ in 90 days)
    address_changes = Enum.filter(all_events, &(&1.event_type == :address_changed))

    if length(address_changes) >= 2 do
      anomalies = anomalies ++ [%{
        type: :frequent_relocation,
        severity: :medium,
        description: "#{length(address_changes)} address changes in 90 days"
      }]
    end

    # Store anomalies
    if anomalies != [] do
      store_anomalies(company_id, anomalies)
    end

    anomalies
  end
end
```

## Use Case: Debugging Crawler Issues

### Scenario: ČÚZK Property Registry Crawler Failing Intermittently

**Objective**: Diagnose and fix intermittent failures in ČÚZK crawler (success rate: 75%).

**Agent Deployment**:

```bash
# Step 1: Issue Analysis
/crawler_development_specialist

Task: Diagnose ČÚZK crawler failures

Symptoms:
- Success rate: 75% (should be >99%)
- Failures: Random, no clear pattern
- Error: "Extraction failed - missing required field 'property_id'"

Analysis Steps:
1. Review telemetry data (last 7 days)
2. Examine failed request logs
3. Compare successful vs failed responses
4. Check for ČÚZK website changes

# Step 2: Root Cause Investigation
/crawler_development_specialist + /intel_osint_specialist

Collaborative Investigation:

Findings:
1. ČÚZK uses multiple page templates (old + new design)
2. Old template: 80% of pages
3. New template: 20% of pages
4. Extraction rules only work with old template

Root Cause: Website migration in progress, two templates coexist

# Step 3: Fix Implementation
/crawler_development_specialist

Solution: Multi-template extraction strategy

Implementation:
1. Detect template version
2. Apply appropriate extraction rules
3. Fallback logic if detection fails
4. Logging for new template patterns

# Step 4: Testing & Validation
/qa_testing_specialist

Validation:
1. Test with both template versions
2. Property tests for template detection
3. Regression tests
4. Monitor production for 7 days
```

**Implementation**:

```elixir
defmodule PrismaticCrawler.CUZKCrawler do
  @moduledoc """
  Czech Property Registry crawler with multi-template support.
  """

  @old_template_rules %{
    property_id: {:css, ".property-info .id", :text},
    address: {:css, ".address-old", :text},
    owners: {:css, ".owners-list-old li", :text, :list}
  }

  @new_template_rules %{
    property_id: {:css, "div[data-property-id]", {:attr, "data-property-id"}},
    address: {:css, ".property-address-new", :text},
    owners: {:css, ".owner-card .owner-name", :text, :list}
  }

  def extract_property_data(html) do
    {:ok, document} = Floki.parse_document(html)

    # Detect template version
    template_version = detect_template_version(document)

    Logger.debug("Detected ČÚZK template version: #{template_version}")

    # Apply appropriate extraction rules
    extraction_rules =
      case template_version do
        :old -> @old_template_rules
        :new -> @new_template_rules
        :unknown -> @old_template_rules  # Default fallback
      end

    # Extract data
    data = Extractor.extract(html, extraction_rules)

    # Validate required fields
    case validate_required_fields(data) do
      :ok ->
        {:ok, data}

      {:error, missing_fields} ->
        # Log for investigation
        Logger.warning("Extraction failed",
          template_version: template_version,
          missing_fields: missing_fields,
          html_sample: String.slice(html, 0, 500)
        )

        # Try alternative template rules
        try_alternative_extraction(html, template_version)
    end
  end

  defp detect_template_version(document) do
    cond do
      # New template has data-property-id attribute
      Floki.find(document, "div[data-property-id]") != [] ->
        :new

      # Old template has .property-info class
      Floki.find(document, ".property-info") != [] ->
        :old

      # Unknown template
      true ->
        :unknown
    end
  end

  defp try_alternative_extraction(html, detected_version) do
    # Try the opposite template rules
    alternative_rules =
      case detected_version do
        :old -> @new_template_rules
        :new -> @old_template_rules
        :unknown -> @new_template_rules
      end

    data = Extractor.extract(html, alternative_rules)

    case validate_required_fields(data) do
      :ok ->
        Logger.info("Alternative extraction successful",
          detected: detected_version,
          actual: (if detected_version == :old, do: :new, else: :old)
        )

        {:ok, data}

      {:error, missing_fields} ->
        {:error, {:extraction_failed, missing_fields}}
    end
  end

  defp validate_required_fields(data) do
    required = [:property_id, :address, :owners]

    missing =
      Enum.filter(required, fn field ->
        is_nil(Map.get(data, field)) or Map.get(data, field) == ""
      end)

    if missing == [] do
      :ok
    else
      {:error, missing}
    end
  end
end
```

**Results**:
- Success rate improved from 75% to 99.2%
- Handles both template versions correctly
- Automatic fallback if detection fails
- Comprehensive logging for future template changes

## Use Case: Security Audit

### Scenario: Comprehensive Security Audit of Crawler System

**Objective**: Ensure crawler complies with ethical scraping standards, GDPR, and security best practices.

**Agent Deployment**:

```bash
# Step 1: Security Assessment
/security_specialist

Task: Comprehensive security audit

Audit Scope:
1. Ethical Scraping Compliance
   - Robots.txt adherence
   - Rate limiting enforcement
   - User-Agent identification
   - Terms of Service compliance

2. Data Protection (GDPR)
   - PII handling procedures
   - Data retention policies
   - Right to deletion
   - Consent mechanisms

3. Attack Surface
   - Input validation
   - XML/HTML injection risks
   - DOS protection
   - Credential management

4. Code Security
   - Dependency vulnerabilities
   - Secure HTTP communication
   - Secret management
   - Logging (no PII in logs)

# Step 2: Vulnerability Analysis
/security_specialist + /crawler_development_specialist

Collaborative Review:

Focus Areas:
1. Floki HTML parsing (XXE vulnerabilities)
2. Rate limiter bypass scenarios
3. State manager access control
4. HTTP client SSL/TLS configuration

# Step 3: Remediation
/crawler_development_specialist

Implementation:
- Fix identified vulnerabilities
- Implement security controls
- Add security tests
- Update documentation

# Step 4: Compliance Verification
/security_specialist + /intel_osint_specialist

Verification:
- Ethical scraping checklist
- GDPR compliance review
- Czech law compliance
- Documentation updates
```

**Security Findings & Remediation**:

```elixir
# Finding 1: Robots.txt not checked before crawling
# Remediation: Add robots.txt verification

defmodule PrismaticCrawler.RobotsCompliance do
  @moduledoc """
  Ensure robots.txt compliance before crawling.
  """

  @cache_ttl 3600  # Cache robots.txt for 1 hour

  def can_crawl?(url) do
    base_url = URI.parse(url) |> Map.take([:scheme, :host, :port]) |> URI.to_string()
    robots_url = "#{base_url}/robots.txt"

    # Check cache first
    case get_cached_robots(robots_url) do
      nil ->
        fetch_and_parse_robots(robots_url, url)

      robots_rules ->
        check_url_allowed(robots_rules, url)
    end
  end

  defp fetch_and_parse_robots(robots_url, original_url) do
    case HttpClient.get(robots_url, [], timeout: 5000) do
      {:ok, %{status: 200, body: body}} ->
        rules = parse_robots_txt(body)
        cache_robots(robots_url, rules)
        check_url_allowed(rules, original_url)

      {:ok, %{status: 404}} ->
        # No robots.txt = allowed
        cache_robots(robots_url, :allow_all)
        {:ok, :allowed}

      {:error, _reason} ->
        # Conservative: disallow if can't fetch
        {:error, :robots_txt_unavailable}
    end
  end

  defp parse_robots_txt(body) do
    # Simple parser (could use robots.txt parsing library)
    body
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reduce(%{user_agent: "*", rules: []}, fn line, acc ->
      cond do
        String.starts_with?(line, "User-agent:") ->
          ua = line |> String.replace("User-agent:", "") |> String.trim()
          %{acc | user_agent: ua}

        String.starts_with?(line, "Disallow:") ->
          path = line |> String.replace("Disallow:", "") |> String.trim()
          %{acc | rules: acc.rules ++ [{:disallow, path}]}

        true ->
          acc
      end
    end)
  end
end

# Finding 2: PII in logs
# Remediation: Sanitize logs

defmodule PrismaticCrawler.SecureLogging do
  @moduledoc """
  Sanitize sensitive data from logs.
  """

  def sanitize_for_logging(data) do
    data
    |> sanitize_pii()
    |> sanitize_credentials()
  end

  defp sanitize_pii(data) when is_map(data) do
    sensitive_fields = [:email, :phone, :date_of_birth, :personal_id]

    Enum.reduce(data, %{}, fn {key, value}, acc ->
      if key in sensitive_fields do
        Map.put(acc, key, "[REDACTED]")
      else
        Map.put(acc, key, sanitize_pii(value))
      end
    end)
  end

  defp sanitize_pii(data), do: data

  defp sanitize_credentials(data) when is_map(data) do
    credential_fields = [:password, :api_key, :token, :secret]

    Enum.reduce(data, data, fn key, acc ->
      if key in credential_fields do
        Map.put(acc, key, "[REDACTED]")
      else
        acc
      end
    end)
  end

  defp sanitize_credentials(data), do: data
end

# Finding 3: XXE vulnerability in Floki
# Remediation: Configure Floki parser safely

defmodule PrismaticCrawler.SecureExtractor do
  @moduledoc """
  Secure HTML parsing with XXE protection.
  """

  def extract(html, rules) do
    # Configure Floki to disable external entities
    parser_opts = [
      expand_entities: false,
      allow_dtd: false
    ]

    case Floki.parse_document(html, parser_opts) do
      {:ok, document} ->
        Extractor.extract_fields(document, rules)

      {:error, reason} ->
        Logger.error("HTML parsing failed: #{inspect(reason)}")
        {:error, :parse_error}
    end
  end
end
```

## Agent Collaboration Workflows

### Workflow 1: End-to-End Feature Development

```mermaid
graph TD
    A[User Request] --> B[/strategic_command]
    B --> C{Feature Category?}
    C -->|Czech Registry| D[/intel_osint_specialist]
    C -->|Performance| E[/backend_performance_engineer]
    C -->|General Crawler| F[/crawler_development_specialist]

    D --> G[Design & Implementation]
    E --> G
    F --> G

    G --> H[/database_core_specialist]
    H --> I[Storage Integration]

    I --> J[/qa_testing_specialist]
    J --> K[Testing & Validation]

    K --> L[/tactical_command]
    L --> M[Code Review & Deployment]

    M --> N{Pass Review?}
    N -->|No| G
    N -->|Yes| O[Production Deployment]
```

### Workflow 2: Incident Response

```mermaid
graph TD
    A[Incident Detected] --> B[/crawler_development_specialist]
    B --> C[Triage & Analysis]

    C --> D{Root Cause?}
    D -->|Performance| E[/backend_performance_engineer]
    D -->|Security| F[/security_specialist]
    D -->|Data Issue| G[/database_core_specialist]
    D -->|Czech Registry| H[/intel_osint_specialist]

    E --> I[Fix Implementation]
    F --> I
    G --> I
    H --> I

    I --> J[/qa_testing_specialist]
    J --> K[Validation Testing]

    K --> L[Hotfix Deployment]
    L --> M[Post-Mortem]

    M --> N[Documentation Update]
```

### Workflow 3: Continuous Improvement

```mermaid
graph TD
    A[Performance Monitoring] --> B{Identify Opportunity}
    B -->|Optimization| C[/backend_performance_engineer]
    B -->|New Feature| D[/crawler_development_specialist]
    B -->|Data Quality| E[/intel_osint_specialist]

    C --> F[Proposal & Design]
    D --> F
    E --> F

    F --> G[/strategic_command]
    G --> H{Approve?}

    H -->|Yes| I[Implementation]
    H -->|No| J[Document & Archive]

    I --> K[/qa_testing_specialist]
    K --> L[A/B Testing]

    L --> M{Improved?}
    M -->|Yes| N[Deploy to Production]
    M -->|No| O[Rollback & Learn]
```

## Summary

**Key Principles**:

1. **Always Deploy Supreme Coordinators First**: `/strategic_command` or `/tactical_command` for architecture-level decisions
2. **Primary Agents Are Mandatory**: `/crawler_development_specialist` for ALL crawler work
3. **Add Czech Expertise When Needed**: `/intel_osint_specialist` for registry-specific features
4. **Collaborate Across Domains**: Performance + Security + Testing = Robust systems
5. **Document Agent Decisions**: Record why agents were deployed and outcomes

**Agent Selection Matrix**:

| Task Type | Primary Agent | Supporting Agents |
|-----------|---------------|-------------------|
| **New Crawler** | Crawler Development Specialist | OSINT Specialist, QA Testing Specialist |
| **Performance** | Backend Performance Engineer | Crawler Development Specialist, Elixir Core Specialist |
| **Czech Registry** | Intel OSINT Specialist | Crawler Development Specialist, Database Core Specialist |
| **Bug Fix** | Crawler Development Specialist | QA Testing Specialist |
| **Security** | Security Specialist | Crawler Development Specialist, OSINT Specialist |
| **Testing** | QA Testing Specialist | Crawler Development Specialist |

**Remember**: Agent usage is **mandatory and automatically enforced**. Always deploy the best selection of agents to achieve optimal results.

---

**Documentation Version**: 0.1.0
**Last Updated**: 2025-10-01
**Maintainer**: Prismatic Platform Team

For more information:
- **[README.md](./README.md)** - Quick start and overview
- **[CLAUDE.md](./CLAUDE.md)** - Comprehensive API reference
- **[Agent Registry](../../../.claude/AGENT_REGISTRY.md)** - Complete agent catalog
- **[Root CLAUDE.md](../../CLAUDE.md)** - Platform-wide agent policy

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
