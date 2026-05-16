
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/web-crawler`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /web-crawler - Command Specification

**Command**: `/web-crawler` **Agent**: `osint-technical-security-specialist` **Category**: general
**Priority**: normal

## Description

Assisted web crawler development with AI-powered analysis

## Command Specification

`command-spec yaml command-spec: id: "web-crawler" name: "/web-crawler" version: "1.0.0" agent: "crawler-development-specialist" invocation: prefix: "/" argument_hint: "[target-url] [analysis-type]" model: "claude-opus-4.5" tools: [Task, WebFetch, Read, Write, Edit] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg2" position: 2 required: false type: "string" metadata: category: "general" priority: "normal" source: ".claude/commands/web-crawler.md" migrated_at: "2025-11-13T21:05:06.360635Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **crawler-development-specialist** agent, which provides: - Strategic
execution capabilities - Expert domain knowledge - Coordinated multi-agent workflows -
Quality-assured deliverables

## Parameters

- **$1** (arg1): (required) - **$2** (arg2): (optional)

## Usage Examples

```bash
/web-crawler https://seznamzpravy.cz czech-news-specialized

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

```bash
/web-crawler https://shop.example.com comprehensive
```

```bash
/web-crawler https://protected-site.com advanced-protection-bypass
```

## Original Documentation

# 🕷️ Web Crawler Assistant - Intelligent Scraper Development

| Attribute | Value | |-----------|-------| | **Classification** | SECRET | | **Operational
Authority** | Crawler Development Specialist | | **Mission Type** | Assisted Web Scraping
Engineering | | **Analysis Mode** | AI-POWERED PAGE ANALYSIS |

Execute intelligent web crawler development with automated page analysis and code generation.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Target URL** | $1 | | **Analysis Type** | $2
(default: comprehensive) | | **Development Mode** | ASSISTED | | **Code Generation** | AUTOMATIC |

## Web Crawler Operations

Initiating assisted crawler development for target: **$1** with analysis type: **${2:-comprehensive}**

### Analysis Types

#### Comprehensive Analysis - **DOM Structure**: Complete page hierarchy analysis - **Extraction
Targets**: All identifiable data extraction points - **Anti-Scraping Assessment**: Protection
mechanism detection - **Performance Profiling**: Load time and resource analysis - **Code
Generation**: Full Elixir scraper with tests

#### Quick Scan - **Basic Structure**: Essential page elements identification - **Primary Targets**:
Main content extraction points - **Simple Scraper**: Basic Floki-based scraper generation - **Rapid
Development**: Minimal configuration approach

#### Czech News Specialized - **News Portal Analysis**: Czech news site specific patterns -
**Content Extraction**: Article, author, date, category extraction - **Fact-Checking Integration**:
Cross-source verification hooks - **Daily Intelligence**: Automated news monitoring setup

#### Advanced Protection Bypass - **Cloudflare Detection**: Advanced protection mechanism analysis -
**JavaScript Requirements**: Dynamic content loading assessment - **Anti-Bot Measures**: CAPTCHA and
rate limiting detection - **Stealth Configuration**: Advanced evasion technique implementation

### Crawler Development Pipeline

#### Phase 1: Automated Page Analysis (2-5 minutes) - **URL Validation**: Target accessibility and
robots.txt compliance - **DOM Structure Analysis**: Page hierarchy and content organization -
**Extraction Target Identification**: Automated data point discovery - **Protection Assessment**:
Anti-scraping mechanism detection

#### Phase 2: Strategy Recommendation (1-2 minutes) - **Approach Selection**: Optimal scraping
strategy recommendation - **Tool Selection**: Floki vs Playwright vs hybrid approach - **Performance
Optimization**: Concurrent processing recommendations - **Anti-Detection Strategy**: Stealth
configuration suggestions

#### Phase 3: Automated Code Generation (3-8 minutes) - **Module Generation**: Complete Elixir
scraper module - **Test Suite Creation**: Comprehensive testing framework - **Configuration
Templates**: Deployment and monitoring setup - **Documentation**: Complete implementation
documentation

#### Phase 4: Integration and Deployment (5-15 minutes) - **Ecosystem Integration**:
Phoenix/LiveView dashboard integration - **Scheduler Setup**: Automated crawling schedule
configuration - **Monitoring Dashboard**: Real-time scraper performance tracking - **Alert
Configuration**: Failure detection and notification setup

### Czech News Integration Capabilities

#### Supported Czech News Sources - **Seznam Zprávy** (seznamzpravy.cz) - Rate limit: 1000ms -
**iDNES.cz** (idnes.cz) - Rate limit: 800ms - **Aktuálně.cz** (aktualne.cz) - Rate limit: 1200ms -
**Deník.cz** (denik.cz) - Rate limit: 1500ms - **Novinky.cz** (novinky.cz) - Rate limit: 1000ms

#### News Intelligence Features

```
News Extraction Framework:
├── Article Content (main text, images, videos)
├── Metadata (author, date, category, tags)
├── Social Engagement (shares, comments, reactions)
├── Related Articles (internal linking analysis)
├── Source Credibility (fact-check integration)
└── Intelligence Correlation (ongoing case integration)
```

#### Fact-Checking Integration - **Multi-Source Verification**: Cross-reference with other Czech
sources - **Credibility Scoring**: AI-powered source reliability assessment - **Bias Detection**:
Political and editorial bias identification - **Evidence Chain**: Immutable audit trail for
intelligence gathering - **Expert Validation**: Integration with subject matter expert networks

### Advanced Scraping Techniques

#### Anti-Detection Arsenal | Technique | Implementation | Effectiveness |
|-----------|----------------|---------------| | **User Agent Rotation** | 50+ real browser
signatures | 95% | | **Proxy Integration** | Rotating IP addresses | 90% | | **Request Timing** |
Human-like browsing patterns | 85% | | **Session Management** | Cookie and referrer simulation | 92%
| | **Browser Fingerprinting** | Realistic browser environment | 88% |

#### Performance Optimization | Strategy | Benefit | Implementation |
|----------|---------|----------------| | **Concurrent Processing** | 10x faster scraping | Worker
pool management | | **Intelligent Caching** | 50% reduced requests | Smart cache invalidation | |
**DOM Pruning** | 70% memory reduction | Selective element retention | | **Streaming Parsers** |
Real-time data processing | Event-driven architecture |

### Code Generation Templates

#### Floki-Based Scraper Template

```elixir
defmodule GeneratedScraper.{SiteName} do
  @moduledoc """
  Auto-generated scraper for {target_url}

  Extraction targets:
  - {target_1}: {selector_1}
  - {target_2}: {selector_2}

  Generated: {timestamp}
  """

  require Logger

  @base_url "{base_url}"
  @rate_limit {rate_limit}
  @headers {headers}

  def scrape(url \\ @base_url, options \\ []) do
    with {:ok, response} <- fetch_page(url, options),
         {:ok, document} <- parse_document(response.body),
         {:ok, data} <- extract_data(document) do
      {:ok, data}
    else
      error -> handle_error(error, url)
    end
  end

  # Generated helper functions based on page analysis
  {generated_functions}
end
```

#### Playwright-Based Dynamic Scraper

```elixir
defmodule GeneratedScraper.{SiteName}Dynamic do
  @moduledoc """
  Advanced dynamic scraper for JavaScript-heavy sites

  Capabilities:
  - JavaScript execution
  - Dynamic content loading
  - Advanced anti-detection
  """

  use GenServer

  def start_browser() do
    Playwright.launch_browser(:chromium, %{
      headless: true,
      args: {stealth_args}
    })
  end

  def scrape_dynamic_content(url, options \\ []) do
    with {:ok, browser} <- start_browser(),
         {:ok, page} <- Playwright.new_page(browser),
         :ok <- configure_stealth_mode(page),
         {:ok, _} <- Playwright.goto(page, url),
         :ok <- wait_for_content(page),
         {:ok, data} <- extract_dynamic_data(page) do
      Playwright.close_browser(browser)
      {:ok, data}
    end
  end
end
```

### Intelligence Integration Hooks

#### Daily News Briefing System

```elixir
defmodule CzechNewsIntelligence do
  def daily_briefing() do
    czech_sources()
    |> Enum.map(&scrape_latest_articles/1)
    |> correlate_stories()
    |> fact_check_claims()
    |> generate_intelligence_brief()
    |> integrate_with_investigations()
  end
end
```

### Success Metrics

| Metric | Target | Verification | |--------|--------|--------------| | **Generation Speed** | < 5
minutes for basic scraper | Performance timing | | **Code Quality** | 90%+ test coverage | Automated
testing | | **Extraction Accuracy** | 95%+ successful data extraction | Validation testing | |
**Anti-Detection** | Zero blocking incidents | Monitoring dashboards | | **Czech News Coverage** |
100% of major sources supported | Source integration testing |

### Usage Examples

```bash
# Quick analysis of Czech news site
/web-crawler https://seznamzpravy.cz czech-news-specialized

# Comprehensive e-commerce scraper
/web-crawler https://shop.example.com comprehensive

# Advanced protection bypass for difficult targets
/web-crawler https://protected-site.com advanced-protection-bypass

# Quick prototype for simple sites
/web-crawler https://simple-blog.com quick-scan
```

Engaging Crawler Development Specialist for intelligent web scraping assistance...

---

**Migration Information**: - **Source**: .claude/commands/web-crawler.md - **Migrated**:
2025-11-13T21:05:06.362000Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
