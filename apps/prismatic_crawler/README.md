# Aplikace Prismatic Crawler — Specializovaný web crawler a sběr OSINT dat (Prismatic Crawler - Specialized Web Crawling & OSINT Data Acquisition)

## 🇨🇿 Manažerské shrnutí

`prismatic_crawler` je sofistikovaný, eticky vedený web crawler navržený pro extrakci business intelligence z dynamických webových zdrojů s důrazem na český trh. Jeho klíčovou doménou jsou české vládní registry (ARES, Justice.cz, ČÚZK, ISIR) a podnikatelské databáze (Podnikatel.cz, Firmy.cz). Modul implementuje robustní, obnovitelnou architekturu s perzistentní správou stavu (ETS s diskovou zálohou), inteligentním rate limitingem na úrovni jednotlivých domén, adaptivními crawling strategiemi a komplexním řízením chyb — exponenciální backoff, circuit breakers a inteligentní retry logika.

Pod kapotou používá Finch s connection poolingem (50 spojení × 10 poolů), Floki pro HTML parsing a ExRated pro token-bucket throttling (30 požadavků / 60 s globálně, registrově specifické limity 1 req/s pro ARES až 1 req/3 s pro ČÚZK). Vyznačuje se křížovou korelací napříč registry — propojuje vlastnictví firem, nemovitosti, insolvenční řízení a soudní záznamy do jednotného entitního grafu se skórováním důvěryhodnosti. Search Strategy Engine zvládá komplexní dotazy v přirozeném jazyce, generuje varianty s/bez diakritiky a paralelně spouští více vyhledávacích strategií pro maximální recall.

Crawler důsledně dodržuje právní a etické rámce: striktní respekt `robots.txt`, jasná identifikace prostřednictvím User-Agent, sběr výhradně veřejně dostupných dat, žádné obcházení autentizace či CAPTCHA, plný soulad s GDPR a českou legislativou ochrany osobních údajů. Performance dosahuje p50 latencí 650 ms–1,2 s pro registrové dotazy a 30–50 req/min throughput. Crawler slouží jako primární vstupní bod pro `prismatic_osint_core`, dodává data do `prismatic_storage` (perzistence) a `prismatic_storage_meilisearch` (full-text search), a tvoří klíčovou součást Czech DD wedge produktové strategie platformy.

### Hlavní schopnosti

- **Expertíza na české registry**: specializované crawlery pro ARES (Obchodní rejstřík), Justice.cz (OR), ČÚZK (Katastr nemovitostí) a ISIR (Insolvenční rejstřík).
- **Etický a obnovitelný scraping**: vestavěný inteligentní rate limiting, soulad s `robots.txt` a perzistentní správa stavu pro dlouhotrvající investigace odolné vůči pádům.
- **Adaptivní strategie crawlingu**: vícestrategická analýza dotazů s fuzzy matchingem, zpracováním diakritiky a dynamickou adaptací na měnící se struktury webů.
- **Forenzní zachycení důkazů**: pečlivé zachycení full-page screenshotů, HTML snapshotů a network logs — kompletní chain of custody pro veškerá extrahovaná data.
- **Produkční odolnost**: Finch HTTP klient s connection poolingem, circuit breakers a inteligentní retry logikou pro robustní provoz v náročných prostředích.
- **Extrakce strukturovaných dat**: transformace surového HTML do strukturovaných, sémanticky bohatých dat vhodných pro analýzu a další integraci.

### Křížová korelace napříč registry

Engine propojuje záznamy z různých registrů do jednotného entitního grafu:

- **Identifikační markery**: jména s variantami, datum narození, adresní historie, daňová ID (IČO).
- **Skórování důvěryhodnosti**: Levenshtein vzdálenost pro jména, fuzzy matching adres, multi-source verifikace, temporální konzistence.
- **Časové osy**: chronologická rekonstrukce klíčových událostí (akvizice nemovitostí, registrace firem, jmenování do funkcí).
- **Risk flags**: detekce vzorců (násobné insolvence, rychlé změny adres, kruhové vlastnictví).

## Original English content

# Prismatic Crawler (`prismatic_crawler`) - Specialized Web Crawling & OSINT Data Acquisition

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-OSINT-blue.svg)]()

## Abstract

`prismatic_crawler` is a sophisticated, ethical web crawling and data acquisition system within the Prismatic Platform, specifically designed for extracting high-fidelity business intelligence from dynamic web sources. Emphasizing its specialization in Czech government registries and business databases, it features a robust, resumable architecture with intelligent rate limiting, adaptive crawling strategies, and comprehensive error handling. This module is crucial for Open-Source Intelligence (OSINT) operations, providing legally compliant, forensically sound, and structured data collection from publicly accessible web assets, thereby significantly extending the platform's investigative and analytical capabilities.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

The internet represents the largest repository of publicly available information, yet extracting structured intelligence from it remains a complex endeavor. Dynamic web content, evolving site structures, and sophisticated anti-bot measures pose significant challenges to automated data acquisition. `prismatic_crawler` addresses these by integrating principles from information retrieval, ethical web scraping, and distributed systems:

-   **Web Crawling & Information Retrieval:** At its core, this module is an advanced web crawler, systematically browsing the World Wide Web for information retrieval. It tackles challenges such as managing crawl frontiers, handling politeness (rate limiting, `robots.txt` compliance), and processing vast, heterogeneous data. The focus is on targeted, deep crawls of specific domains rather than broad internet indexing.
-   **Ethical Web Scraping & Legal Compliance:** Operates under strict ethical and legal guidelines. Key considerations include:
    -   **`robots.txt` Compliance:** Adhering to site-specific crawling policies.
    -   **Rate Limiting:** Implementing polite, domain-specific rate limits to avoid overwhelming target servers.
    -   **Identification:** Clearly identifying the crawler via `User-Agent` strings.
    -   **Data Usage:** Strictly adhering to the collection of publicly available data only, respecting copyright, and complying with data protection regulations like GDPR.
    These principles ensure responsible and sustainable data acquisition.
-   **Distributed Crawling Architectures:** Built upon Elixir/OTP's inherent concurrency, `prismatic_crawler` employs principles of distributed crawling. This allows for scalable and resilient operations, managing multiple parallel crawling sessions, state persistence for long-running tasks, and automatic recovery from transient network or target site errors.
-   **Open-Source Intelligence (OSINT) Methodologies:** Positioned as a critical tool for automated OSINT collection, particularly for "closed-world" scenarios (e.g., specific government databases without public APIs). It blends technical automation with investigative methodologies to extract, verify, and structure data relevant to business intelligence and legal due diligence.
-   **Data Lineage & Provenance:** Every piece of extracted data is accompanied by comprehensive metadata, including source URL, timestamp, and the specific crawler/agent responsible. This focus on provenance ensures data auditability and maintains a clear chain of custody, crucial for forensic integrity in OSINT investigations.
-   **Adaptive Strategies & Machine Learning in Crawling:** Incorporates "intelligent search" and "multi-strategy query analysis" (e.g., fuzzy matching, diacritic handling, variations) to effectively navigate and extract information from complex forms and search interfaces, potentially leveraging machine learning for adaptive form filling or content classification.

---

## 2. Architecture & Design

`prismatic_crawler` functions as a specialized, ethical web crawling engine, orchestrating data acquisition from target web sources and providing structured intelligence.

### 2.1 System Composition

```mermaid
graph TD
    subgraph External Web Sources
        A[Czech Business Registries (ARES, OR)] --> B{HTTP Request Layer};
        C[Czech Legal Registries (Justice.cz, InfoSoud)] --> B;
        D[Czech Property Registers (ČÚZK)] --> B;
        E[Business Directories (e.g., Podnikatel.cz)] --> B;
    end

    subgraph "Prismatic Crawler (prismatic_crawler)"
        B -- Requests Data Via --> F[HTTP Client (Finch)];
        F -- Leverages --> G[Browser Automation (prismatic_browser)];
        G -- Handles Dynamic Content --> H[Web Scraping Engine];
        H -- Applies --> I[Source Adapters (e.g., AresAdapter)];
        H -- Utilizes --> J[Crawling Strategies];
        J -- Managed By --> K[State Manager (ETS-backed)];
        H -- Filters & Parses --> L[Data Extractor];
        L -- Generates --> M[Structured Data & Evidence];
        L -- Notifies --> N[Telemetry & Monitoring];
    end

    subgraph Prismatic Platform Services
        M -- Ingests To --> O[Prismatic OSINT Core];
        M -- Stored In --> P[Prismatic Storage];
        M -- Audited By --> Q[Prismatic Audit];
        M -- Exposed Via --> R[Prismatic API (/api)];
        K -- Relies On --> S[Prismatic Core (Utilities)];
        O -- Powers --> T[OSINT Agents (prismatic_agents)];
        M -- Checked By --> U[Prismatic AI Alignment Core];
        M -- Validated By --> V[App AI Safety];
        M -- Traced By --> W[App AI Transparency];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style W fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Capabilities

-   **Czech Registry Expertise**: Specialized crawlers for targeted data acquisition from ARES (Business Registry), Justice.cz (Commercial Register), ČÚZK (Property Registry), and ISIR (Insolvency Register).
-   **Ethical & Resumable Scraping**: Built-in intelligent rate limiting, `robots.txt` compliance, and persistent state management for long-running, crash-resilient investigations.
-   **Adaptive Crawling Strategies**: Multi-strategy query analysis with fuzzy matching, diacritic handling, and dynamic adaptation to evolving website structures.
-   **Forensic Evidence Capture**: Meticulous capture of full-page screenshots, HTML snapshots, and network logs, ensuring a complete chain of custody for all extracted evidence.
-   **Production Resilience**: Leverages Finch HTTP client with connection pooling, circuit breakers, and intelligent retry logic for robust operation in challenging web environments.
-   **Structured Data Extraction**: Transforms raw HTML into structured, semantically rich data suitable for analysis and integration with other platform components.

---

## 3. Platform Integration & Usage

`prismatic_crawler` is a fundamental enabler for the Prismatic Platform's OSINT capabilities, providing a robust and ethical foundation for web-based data acquisition.

-   **[Prismatic API (`/api`)]**: Crawling tasks (e.g., "investigate company X", "search for legal proceedings of Y") can be submitted and results/evidence retrieved programmatically via the `prismatic_api`.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on ethical web scraping, OSINT methodologies, data extraction techniques, and the responsible use of automated crawlers, utilizing `prismatic_crawler` for practical exercises.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to define new crawling strategies, refine extraction rules for specific web sources, and test data acquisition pipelines with real-time feedback.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for simulating complex crawling scenarios, stress-testing rate limiters, benchmarking data acquisition performance, and validating anti-detection strategies under various network conditions.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_crawler` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: Specialized `prismatic_agents` (e.g., `osint-crawler-agent`, `czech-registry-analyst`) orchestrate and execute crawling tasks, leveraging `prismatic_crawler`'s capabilities for automated data collection.
-   **[Prismatic OSINT Core (`prismatic_osint_core`)]**: The structured data extracted and verified by `prismatic_crawler` feeds directly into `prismatic_osint_core`, significantly enhancing the platform's broader OSINT capabilities.
-   **[Prismatic Browser (`prismatic_browser`)]**: `prismatic_crawler` integrates with `prismatic_browser` to handle dynamic web content and execute JavaScript-heavy scraping routines, providing robust headless browser automation.
-   **[Prismatic Crawler Core (`prismatic_crawler_core`)]**: Provides the foundational behaviors and infrastructure upon which `prismatic_crawler` is built, ensuring modularity and extensibility.
-   **[Prismatic Storage (`prismatic_storage`)]**: Raw and processed web data, along with forensic evidence, are securely stored and managed by `prismatic_storage`, ensuring data integrity and long-term accessibility.
-   **[Prismatic Audit (`prismatic_audit`)]**: All crawling actions, data extraction events, and evidence captures are meticulously logged by `prismatic_audit`, providing a comprehensive and immutable audit trail for forensic purposes and compliance.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that web crawling and data acquisition activities adhere to ethical guidelines and human values, monitoring for potential biases or unintended consequences in data collection.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors crawling activities for compliance with predefined safety constraints, detecting and mitigating risks such as malicious content interaction or platform policy violations.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all automated crawling interactions and data provenance, ensuring accountability and traceability in OSINT collection.

### 3.1 Installation

Add to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_crawler, in_umbrella: true}
  ]
end
```text

### 3.2 Command-Line Usage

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
```elixir

### 3.3 Programmatic API

#### Czech Registry Investigation

```elixir
# Start investigation
{:ok, investigation_id} =
  PrismaticCrawler.CzechRegistryCrawler.investigate("Target Name")

# Check all registries for matches
results = PrismaticCrawler.CzechRegistryCrawler.get_results(investigation_id)

# Results include structured data from ARES, Commercial Register, Property records, Insolvency proceedings, Court records, and cross-registry correlation analysis.
```text

#### Podnikatel.cz Search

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
```text

#### Multi-Strategy Search

```elixir
# Analyze complex natural language query for optimal search strategies
analysis = PrismaticCrawler.SearchStrategy.analyze_query(
  "John Smith, Company ABC, Prague"
)

# Generates multiple search strategies, e.g.:
# - Exact: "John Smith Company ABC Prague"
# - Person + location: "John Smith Prague"
# - Business + location: "Company ABC Prague"
# - With diacritics: "Praha", "Praga"
# - Individual components for maximum recall
IO.inspect(analysis.strategies)
```text

---

## 4. Architecture

### 4.1 High-Level Architecture

```mermaid
graph TD
    subgraph Client Applications
        A[Prismatic OSINT Core] --> B{Crawler Orchestrator};
        C[OSINT Agents] --> B;
    end

    subgraph "Prismatic Crawler (prismatic_crawler)"
        B -- Manages --> D[Crawling Session Supervisor];
        D -- Spawns/Supervises --> E[Specialized Source Adapters];
        E -- Uses --> F[HTTP Client Pool (Finch)];
        E -- Uses --> G[Headless Browser (prismatic_browser)];
        E -- Interacts With --> H[Target Web Sources];
        E -- Captures --> I[Evidence Manager];
        E -- Applies --> J[Rate Limiter & Compliance];
        K[State Manager (ETS)] <--> D;
        E -- Extracts & Transforms --> L[Data Extractor];
        L -- Stores To --> M[Prismatic Storage];
        I -- Stores To --> M;
    end

    subgraph External Services
        H --> N[robots.txt];
        H --> O[Website Content];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```text

### 4.2 Crawling Strategies

`prismatic_crawler` employs diverse and adaptive strategies to effectively acquire data from various web sources.

#### 4.2.1 Comprehensive Investigation (Czech Registry)

**Use Case**: Deep due diligence on Czech business entities or individuals.

**Strategy**:
-   Parallel search across all major Czech registries (ARES, Justice.cz, ČÚZK, ISIR).
-   Cross-registry correlation to link business ownership to property records, insolvency, and court cases.
-   Historical data tracking for changes in board membership, addresses, and financial statements.
-   Relationship mapping to identify associated persons and related companies.

#### 4.2.2 Business Directory Mining (e.g., Podnikatel.cz)

**Use Case**: Market research, competitive intelligence, lead generation.

**Strategy**:
-   Pagination with persistent state management for long-running extractions.
-   Semantic extraction for structured data suitable for search indexing (e.g., Meilisearch).
-   Duplicate detection across sessions to ensure data integrity.
-   Progressive enhancement: initially extract basic profiles, then follow links for detailed information.

#### 4.2.3 Multi-Strategy Search

**Use Case**: Handling fuzzy or incomplete natural language queries, maximizing recall.

**Strategy**:
-   Component extraction: Identifies key entities (names, companies, locations) from natural language input.
-   Variation generation: Creates search permutations (e.g., with/without diacritics, common misspellings).
-   Parallel execution: Launches searches across multiple strategies and aggregates results.
-   Confidence scoring and ranking: Orders results based on relevance and match quality.

### 4.3 Rate Limiting & Ethical Scraping

Adheres to strict ethical guidelines and legal compliance for web scraping:

1.  **Respect `robots.txt`**: Always checks and honors directives, using `PrismaticCrawler.RobotsParser`.
2.  **Identify Yourself**: Uses a clear `User-Agent` with contact information.
3.  **Adaptive Rate Limiting**: Never exceeds 1 request per second per domain by default, configurable for specific registries (e.g., Justice.cz: 1 req/2sec, ČÚZK: 1 req/3sec).
4.  **Exponential Backoff**: Implements exponential backoff on HTTP errors (e.g., 429 Too Many Requests, 503 Service Unavailable).
5.  **Legal Compliance**: Strictly collects publicly accessible data, respects copyright, and adheres to Czech data protection regulations (e.g., GDPR).

### 4.4 State Management

**Persistent Sessions** enable long-running investigations that can survive crashes and network interruptions:

```elixir
# Session state includes:
%PrismaticCrawler.StateManager{
  session_id: "czech_registry_abc123_1640995200", # Unique identifier
  start_time: ~U[2024-01-01 10:00:00Z],
  last_update: ~U[2024-01-01 10:15:30Z],
  total_urls_discovered: 1234,
  total_urls_processed: 856,
  total_urls_failed: 12,
  visited_urls: #MapSet<[...]>, # Track already processed URLs
  retry_queue: [...], # URLs to retry
  status: :in_progress # Current status
}

# Resume after crash
{:ok, state} = StateManager.get_state(session_id)
PrismaticCrawler.CzechRegistryCrawler.resume(session_id)
```text

### 4.5 HTTP Client Configuration

**Finch Connection Pooling**: Leverages Finch, a high-performance HTTP client, with configurable connection pools for efficient and concurrent requests.

**Intelligent Retry Logic**: Implements retry logic with exponential backoff and circuit breakers to handle transient network issues and API rate limits gracefully.

---

## 5. Supported Data Sources

`prismatic_crawler` specializes in comprehensive data acquisition from key Czech data sources, primarily government registries and business directories.

### 5.1 Czech Government Registries

| Registry | Description | Coverage | Update Frequency |
|----------|-------------|----------|------------------|
| **ARES** | Administativní registr ekonomických subjektů (Business Registry), providing company information, ownership, and financial data. | All registered businesses | Real-time |
| **Justice.cz (OR)** | Obchodní rejstřík (Commercial Register), containing data on corporations, board members, and legal entities. | All corporations | Daily |
| **ČÚZK** | Český úřad zeměměřický a katastrální (Czech Office for Surveying, Mapping and Cadastre), providing land and building ownership data. | All properties in CR | Real-time |
| **ISIR** | Insolvenční rejstřík (Insolvency Register), tracking bankruptcy and restructuring proceedings. | All insolvency cases | Daily |
| **Court System** | Judicial records from civil, commercial, and family courts (via InfoSoud.cz). | Wide range of court cases | Weekly |
| **RŽP** | Registr živnostenského podnikání (Trade Register), for sole proprietorships and trade licenses. | All sole proprietors | Real-time |

### 5.2 Business Directories

| Source | Description | Data Quality | Rate Limit |
|--------|-------------|--------------|------------|
| **Podnikatel.cz** | Large online business directory for Czech companies. | High | 1 req/sec (typical) |
| **Firmy.cz** | Another prominent company profile and listing service. | Medium | 2 req/sec (typical) |
| **CZSO** | Český statistický úřad (Czech Statistical Office), for authoritative statistical data. | Authoritative | 1 req/2sec (typical) |

---

## 6. Testing

### 6.1 Test Suite Overview

| Category | Description |
|----------|-------------|
| **Unit Tests** | Function-level correctness testing for all components (parsers, state managers, etc.). |
| **Integration Tests** | Cross-module interaction testing, validating data flow between components. |
| **End-to-End Tests** | Full crawling pipeline tests against mock or live (with `@tag :external`) web sources. |
| **Property-Based Tests** | Testing robustness of parsers and data extractors against varied HTML structures. |
| **Performance Tests** | Benchmarking crawling speed, resource usage, and rate limit adherence. |

### 6.2 Running Tests

```bash
# Run all tests
mix test

# Run specific crawler tests (e.g., Czech Registry Crawler)
mix test test/prismatic_crawler/czech_registry_crawler_test.exs

# Run with coverage
mix test --cover

# Run external API tests (requires API keys to be set)
mix test --include external
```text

---

## 7. Performance Characteristics

| Operation | Latency (p50) | Latency (p99) | Throughput |
|-----------|---------------|---------------|------------|
| **ARES Search** | 850ms | 2.1s | 30 req/min |
| **Justice.cz Search** | 1.2s | 3.5s | 20 req/min |
| **Podnikatel.cz Page** | 650ms | 1.8s | 50 req/min |
| **State Persistence** | 5ms | 15ms | 10k ops/sec |

---

## 8. Configuration

### Application Configuration (`config/config.exs`)

```elixir
config :prismatic_crawler,
  # HTTP client settings
  http_timeout: 30_000,           # Global HTTP request timeout in milliseconds
  max_retries: 3,                 # Maximum retries for transient HTTP errors

  # Global rate limiting (requests per minute)
  rate_limit: 30,                 # Default rate limit for domains without specific config

  # State persistence
  state_backup_enabled: true,     # Enable periodic state backup for resumable crawls
  state_backup_file: "crawler_state.backup", # File to store backup state

  # Czech registry specific settings
  czech_registry: [
    enabled_registries: [:ares, :justice_or, :cuzk, :isir], # List of active registries
    correlation_enabled: true,    # Enable cross-registry correlation analysis
    historical_data: true         # Enable collection of historical data (if available)
  ],

  # Storage integration defaults
  storage_adapter: :ecto,         # Default storage adapter for extracted data
  meilisearch_enabled: true       # Enable indexing to Meilisearch for searchability
```elixir

---

## 9. Compliance & Legal

### 9.1 Data Usage Policy

-   **Public Data Only**: Strictly scrapes publicly accessible data.
-   **No Authentication Bypass**: Never attempts to bypass login mechanisms, CAPTCHAs, or paywalls without explicit authorization.
-   **Respect Copyright**: Does not republish copyrighted content without proper licensing.
-   **Czech Law Compliance**: Adheres to all relevant Czech data protection regulations.
-   **GDPR Compliance**: Handles any personal data according to the General Data Protection Regulation (GDPR), focusing on anonymization and purpose limitation.

### 9.2 `robots.txt` Compliance

All crawlers are designed to strictly adhere to the `robots.txt` directives of target websites, using `PrismaticCrawler.RobotsParser` to interpret and enforce access rules.

```elixir
# Example of checking robots.txt before crawling
defp check_robots_txt(base_url) do
  robots_url = URI.merge(base_url, "/robots.txt")

  case HttpClient.get(robots_url) do
    {:ok, %{body: body}} ->
      PrismaticCrawler.RobotsParser.parse_and_respect(body) # Logic to parse and apply rules
    _ ->
      # Conservative approach: disallow if robots.txt is unavailable or unparseable
      {:error, :robots_txt_unavailable}
  end
end
```

---

## 10. Dependencies

-   **[Prismatic Core (`prismatic_core`)](#prismatic_core)**: Platform core utilities and types.
-   **[Prismatic Crawler Core (`prismatic_crawler_core`)](#prismatic_crawler_core)**: Foundational behaviors and infrastructure for crawling.
-   `finch` - High-performance HTTP client.
-   `floki` - HTML parsing library.
-   `ex_rated` - Rate limiting library.
-   `oban` - Background job processing for asynchronous tasks (e.g., large crawl campaigns).
-   `chromic_pdf` - PDF generation (for report generation).
-   `jason` - JSON encoding/decoding.
-   `telemetry` - Metrics and observability.

---

## 11. References

-   [Web Crawling - Wikipedia](https://en.wikipedia.org/wiki/Web_crawler)
-   [Open-Source Intelligence (OSINT) - Wikipedia](https://en.wikipedia.org/wiki/Open-source_intelligence)
-   [GDPR - Official Website](https://gdpr-info.eu/)
-   [NIS2 Directive - European Union](https://digital-strategy.ec.europa.eu/en/policies/nis2-directive)
-   **[Back to Apps Overview](../README.md)**

---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_web`](../prismatic_web/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — Crawler Family

- `prismatic_crawler` _(this app)_
- [`prismatic_crawler_core`](../prismatic_crawler_core/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.CzechRegistry`
- `Mix.Tasks.CzechRegistry.Investigate`
- `Mix.Tasks.CzechRegistry.List`
- `Mix.Tasks.CzechRegistry.Report`
- `Mix.Tasks.CzechRegistry.Status`
- `Mix.Tasks.Infodeska.Full`
- `Mix.Tasks.Infodeska.Incremental`
- `Mix.Tasks.Infodeska.OcrReprocess`
- `Mix.Tasks.Infodeska.Reset`
- `Mix.Tasks.Infodeska.Sync`
- `Mix.Tasks.Infodeska.Test`
- `Mix.Tasks.Test.Services`
- `PrismaticCrawler.Application`
- `PrismaticCrawler.CLI`
- `PrismaticCrawler.CzechRegistryCli`
- `PrismaticCrawler.CzechRegistryCrawler`
- `PrismaticCrawler.Examples.LLMExtractionExample`
- `PrismaticCrawler.ExtractionJob`
- `PrismaticCrawler.HttpClient`
- `PrismaticCrawler.InfodeskaJusticeCrawler`
- `PrismaticCrawler.InfodeskaJusticeCrawlerV2`
- `PrismaticCrawler.InfodeskaJusticePipeline`
- `PrismaticCrawler.InfodeskaJusticeProducer`
- `PrismaticCrawler.Ingestion`
- `PrismaticCrawler.LLMExtractor`
- `PrismaticCrawler.LLMValidator`
- `PrismaticCrawler.MeilisearchIndexJob`
- `PrismaticCrawler.PdfDownloadJob`
- `PrismaticCrawler.Pipeline.Fetch`
- `PrismaticCrawler.Pipeline.Parse`
- `PrismaticCrawler.Pipeline.Store`
- `PrismaticCrawler.Pipeline.Summarize`
- `PrismaticCrawler.PipelineOrchestrator`
- `PrismaticCrawler.PodnikatelCrawler`
- `PrismaticCrawler.SearchStrategy`
- `PrismaticCrawler.StateManager`
- `PrismaticCrawler.TokenBucketRateLimiter`
- `PrismaticCrawler.ZdenekSvobodaInvestigation`
<!-- /RDME:MODULE-INDEX -->
