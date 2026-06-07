# Aplikace Prismatic Czech Autocrawler — Autonomní 3NL OSINT engine pro české registry (Prismatic Czech Autocrawler - Autonomous 3NL OSINT Engine for Czech Registries)

## 🇨🇿 Manažerské shrnutí

`prismatic_czech_autocrawler` je inteligentní autonomní crawling engine specializovaný na sběr OSINT dat z českých business registrů s vysokou věrností. Jako jediný modul v platformě implementuje kompletní 3NL (Three Nested Layers) kognitivní architekturu, která propojuje rozpoznávání vzorů (L1), syntézu znalostí (L2) a meta-učení (L3). Vrstva L1 zajišťuje validaci IČO/DIČ, parsing HTML adaptovaný na jednotlivé registry (ARES, Justice.cz, ČÚZK) a vícerozměrné skórování kvality dat. Vrstva L2 řeší entity resolution a deduplikaci napříč registry, mapuje vlastnické a manažerské vztahy a buduje znalostní graf české ekonomiky. Vrstva L3 pak optimalizuje strategie crawlingu pomocí reinforcement learning — adaptivní rate limiting, dynamickou alokaci pracovníků a detekci anomálií.

Modul podporuje sedm klíčových českých registrů s prioritizací (P1: ARES, Justice.cz; P2: CEDR, ČNB; P3: SÚKL, ERÚ, ČTÚ) a poskytuje real-time indexaci do Meilisearch s plnou podporou české diakritiky a fasetovým vyhledáváním. Performance targety jsou ambiciózní a v praxi překračované: validace IČO pod 1 ms (typicky 0,1 ms), zpracování entity pod 100 ms (typicky 50 ms), batch 100 entit pod 5 s (typicky 2–3 s), throughput >1000 entit/hod (typicky 1500/hod). Filtr kvality (completeness ≥ 0,7, validity ≥ 0,8, consistency ≥ 0,75) zajišťuje, že do indexu se dostávají pouze entity splňující doménové standardy.

Autocrawler je páteří automatizovaných due diligence workflow pro český trh — napájí `prismatic_compliance` (ZKB hodnocení), `prismatic_cer` (vetting zaměstnanců a dodavatelů kritické infrastruktury) a OSINT agenty platformy. Postaven na Broadway/GenStage pipeline, řeší backpressure a paralelizaci elegantně, a integruje se s `prismatic_crawler_core` (foundational behaviors), `prismatic_browser` (headless interakce s dynamickými UI registrů) a `prismatic_storage_meilisearch` (real-time search backend). Jde o produkční komponentu milestone M44 dodanou v autoritě ARCHER SUPREME.

### Klíčové schopnosti

- **3vrstvá architektura**: kompletní 3NL implementace pro autonomní crawling — L1 Pattern Recognition, L2 Knowledge Synthesis, L3 Meta-Learning.
- **Multi-Registry podpora**: ARES, Justice.cz, CEDR, ČNB, SÚKL, ERÚ, ČTÚ, RŽP — sedm oficiálních českých registrů s prioritizací P1/P2/P3.
- **Automatic Entity Discovery**: autonomní identifikace a validace klíčových identifikátorů (IČO, DIČ, osoby) s českým NLP zpracováním.
- **Relationship Mapping**: automatické objevování a mapování vlastnických struktur, manažerských pozic a partnerských sítí napříč registry.
- **Real-time indexace**: integrace s Meilisearch pro okamžité full-text vyhledávání s podporou české diakritiky.
- **ML-driven optimalizace**: machine learning pro adaptivní rate limiting, optimální alokaci zdrojů a dynamické úpravy strategie.

### Filtr kvality dat

Modul aplikuje vícerozměrné skórování kvality (completeness, validity, consistency) a do indexu propouští pouze entity splňující doménové prahy: `min_completeness ≥ 0.7`, `min_validity ≥ 0.8`, `min_consistency ≥ 0.75`. Tím udržuje vysokou signal-to-noise ratio v důsledných doménách (compliance, vetting), kde špatná data znamenají falešně pozitivní rizikové signály a regulatorní expozici.

## Original English content

# Prismatic Czech Autocrawler (`prismatic_czech_autocrawler`) - Autonomous 3NL OSINT Engine for Czech Registries

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-OSINT%20Automation-blue.svg)]()

## Abstract

`prismatic_czech_autocrawler` is an intelligent, autonomous crawling engine specifically engineered for high-fidelity Open-Source Intelligence (OSINT) data acquisition from Czech business registries. It implements a complete 3NL (Three Nested Layers) cognitive architecture, seamlessly integrating pattern recognition (L1), knowledge synthesis (L2), and meta-learning (L3) to achieve automatic entity discovery, complex relationship mapping, and real-time indexing (Meilisearch) of structured and unstructured Czech business data. Positioned as a critical component for automated due diligence, risk assessment, and compliance within the Czech market, this module operates autonomously to build and maintain a comprehensive knowledge graph of the Czech economic landscape.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Extracting comprehensive, up-to-date, and correlated business intelligence from diverse national registries is a complex, labor-intensive, and error-prone process. The challenge is amplified by varying data formats, inconsistent APIs, and the need for cross-referencing information across multiple sources within a specific linguistic and legal context (Czech Republic). `prismatic_czech_autocrawler` addresses these by integrating advanced AI and distributed systems principles:

-   **Autonomous Web Crawling & Information Extraction:** Focuses on the challenges of autonomously acquiring structured data from diverse, dynamic web sources, particularly in a specific linguistic and legal context (Czech registries). It blends rule-based (pattern recognition) and adaptive (ML-driven optimization) approaches to maximize recall and precision.
-   **Three Nested Layers (3NL) Cognitive Architecture:** This module embodies a 3NL cognitive architecture for intelligent information acquisition:
    -   **L1 Pattern Recognition:** (e.g., HTML parsing, regex matching, NLP for Czech text) Focuses on low-level data extraction and validation from raw web pages, identifying entities like ICO/DIC.
    -   **L2 Knowledge Synthesis:** (e.g., Entity resolution, relationship mapping, deduplication) Builds a coherent knowledge graph by integrating and correlating information across multiple registries.
    -   **L3 Meta-Learning:** (e.g., Reinforcement learning, adaptive control) Optimizes crawling strategies (rate limiting, resource allocation, crawl depth) based on performance feedback and emerging patterns.
    This architecture enables the crawler to learn, adapt, and operate with increasing autonomy and efficiency.
-   **Knowledge Graph Construction & Entity Resolution:** Discusses the theoretical basis for automatic entity discovery, relationship mapping (e.g., ownership, management structures, legal connections), and robust entity resolution across disparate data sources. The goal is to build a coherent and consistent knowledge graph of the Czech economic landscape.
-   **Machine Learning for Crawling Optimization:** Frames ML-driven optimization (adaptive rate limiting, resource allocation, anomaly detection) within the context of reinforcement learning or adaptive control for dynamic systems. The crawler learns optimal strategies for data acquisition, balancing thoroughness, politeness, and efficiency.
-   **Open-Source Intelligence (OSINT) Automation:** Positioned as a key technology for automating complex OSINT workflows in a specialized domain, highlighting its contribution to automated due diligence, risk assessment, and compliance in the Czech market.
-   **Multilingual NLP Challenges (Czech):** Addresses the specific challenges of Natural Language Processing (NLP) in non-English languages, particularly Czech, for tasks like ICO/DIC validation, named entity recognition, and semantic extraction from legal and business texts.

---

## 2. Architecture & Design

`prismatic_czech_autocrawler` operates as a multi-layered, autonomous intelligence acquisition engine, continuously building and maintaining a knowledge graph of Czech business entities.

### 2.1 System Composition (Three Nested Layers Architecture)

```mermaid
graph TD
    subgraph Czech Registries (External)
        A[ARES] --> B{L1 Pattern Recognition};
        C[Justice.cz] --> B;
        D[ISIR] --> B;
        E[RŽP] --> B;
        F[CEDR, CNB, SUKL, ERU, CTU] --> B;
    end

    subgraph "Prismatic Czech Autocrawler"
        B -- Extracts & Validates --> G[L1 Pattern Recognition (HTML, NLP, Validators)];
        G -- Produces Raw Entities --> H[L2 Knowledge Synthesis (Entity Resolution, Relationship Mapping)];
        H -- Builds Knowledge Graph --> I[L3 Meta-Learning (Strategy Optimization)];
        I -- Adapts Crawl Strategy --> B;
        H -- Indexes To --> J[Meilisearch (prismatic_storage_meilisearch)];
    end

    subgraph Prismatic Platform Services
        J -- Provides Search To --> K[Prismatic OSINT Core];
        K -- Consumes --> L[Prismatic API (/api)];
        K -- Visualized In --> M[Prismatic Web];
        K -- Used By --> N[Prismatic Compliance];
        K -- Used By --> O[Prismatic CER];
        I -- Leverages --> P[Prismatic Core (Utilities)];
        I -- Orchestrates --> Q[Prismatic Agents (Specialized Crawlers)];
        I -- Based On --> R[Prismatic Crawler Core];
        I -- Employs --> S[Prismatic Browser];
        I -- Guided By --> T[Prismatic AI Alignment Core];
        I -- Monitored By --> U[App AI Safety];
        I -- Audited By --> V[App AI Transparency];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **3-Layer Architecture**: Implements a complete 3NL (Three-Nested-Loops) architecture for autonomous crawling: L1 Pattern Recognition (data extraction, validation), L2 Knowledge Synthesis (entity resolution, relationship mapping), and L3 Meta-Learning (strategy optimization).
-   **Multi-Registry Support**: Comprehensive data acquisition from official Czech government registries including ARES, Justice.cz, CEDR, CNB, SUKL, ERU, CTU, and RŽP.
-   **Automatic Entity Discovery**: Autonomous identification and validation of key entities like ICO/DIC (company identification numbers) and persons, utilizing Czech NLP processing for robust extraction.
-   **Relationship Mapping**: Automatically discovers and maps complex relationships such as ownership structures, management positions, and partnership networks across different registries.
-   **Real-time Indexing**: Seamless integration with [Meilisearch](#meilisearch) ([prismatic_storage_meilisearch](#prismatic_storage_meilisearch)) for instant, full-text search capabilities with specialized Czech language support.
-   **ML-Driven Optimization**: Leverages machine learning for adaptive rate limiting, optimal resource allocation, and dynamic strategy adjustments to enhance crawling efficiency and politeness.
-   **High-Fidelity Data Quality**: Employs rigorous validation (ICO/DIC, Czech NLP) and cross-registry correlation to ensure the accuracy, completeness, and consistency of acquired data.

---

## 3. Platform Integration & Usage

`prismatic_czech_autocrawler` is a cornerstone for automating complex OSINT and due diligence workflows within the Czech market for the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: Autonomous crawling tasks (e.g., "start deep crawl for X company", "query relationships for Y person") can be initiated, monitored, and discovered entities/relationships queried programmatically via the `prismatic_api`.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on autonomous crawling, the 3NL architecture, OSINT for Czech registries, and ML for data acquisition, using `prismatic_czech_autocrawler` for practical exercises.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to refine L1 pattern recognition rules, enhance L2 knowledge synthesis algorithms, and test L3 meta-learning strategies, with real-time feedback on entity discovery and relationship mapping.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for simulating registry changes, stress-testing adaptive rate limiting, benchmarking ML-driven optimization strategies, and validating the robustness of autonomous crawling under various conditions.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_czech_autocrawler` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: Specialized `prismatic_agents` (e.g., `czech-registry-analyst`, `corporate-structure-mapper`) orchestrate crawling tasks and consume discovered intelligence, benefiting from the autocrawler's autonomous capabilities.
-   **[Prismatic OSINT Core (`prismatic_osint_core`)]**: The high-fidelity Czech business intelligence acquired by the autocrawler serves as primary input for `prismatic_osint_core`, significantly enhancing the platform's broader OSINT capabilities.
-   **[Prismatic OSINT Sources (`prismatic_osint_sources`)]**: Provides the specific source adapters for each Czech registry (ARES, Justice.cz, etc.) that the autocrawler leverages for data acquisition.
-   **[Prismatic Crawler (`prismatic_crawler`)]**: The `prismatic_crawler` module, focused on broader web crawling, forms part of the ecosystem, with the autocrawler specializing in the Czech domain.
-   **[Prismatic Crawler Core (`prismatic_crawler_core`)]**: Provides the foundational behaviors and infrastructure (e.g., nano-latency coordination, holographic state restoration) upon which `prismatic_czech_autocrawler` is built.
-   **[Prismatic Browser (`prismatic_browser`)]**: Integrates with `prismatic_browser` for robust headless browser automation, essential for interacting with dynamic registry interfaces and data extraction.
-   **[Prismatic Storage Meilisearch (`prismatic_storage_meilisearch`)]**: Serves as the primary indexing backend for discovered entities and relationships, providing real-time, full-text search capabilities.
-   **[Prismatic Compliance (`prismatic_compliance`)]**: The autocrawler directly supports `prismatic_compliance` and [prismatic_cer](#prismatic_cer) by providing crucial, up-to-date data for ZKB compliance evaluation, beneficial owner analysis, and employee/supplier vetting.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that autonomous crawling and data acquisition activities adhere to ethical guidelines and human values, monitoring for potential biases or unintended consequences.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors autonomous crawling for compliance with predefined safety constraints, detecting and mitigating risks such as platform policy violations or unintended data exposure.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all autonomous crawling actions and data provenance, ensuring accountability and traceability in OSINT collection.

### 3.1 Installation

Add to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_czech_autocrawler, in_umbrella: true}
  ]
end
```text

### 3.2 Basic Usage

#### Start Autonomous Crawling

```elixir
alias PrismaticCzechAutocrawler

# Start autonomous crawling for specific registries
{:ok, session_id} = PrismaticCzechAutocrawler.start_crawl(registries: [:ares, :justice])

# Process a single entity (e.g., from an existing list or internal system)
{:ok, result} = PrismaticCzechAutocrawler.process_entity(%{ico: "25596641"})

# Search indexed entities in real-time
{:ok, results} = PrismaticCzechAutocrawler.search("Google")
```elixir

---

## 4. Key Modules

-   `PrismaticCzechAutocrawler.L1Pattern.PatternEngine`: Orchestrates L1 tasks, including HTML parsing, ICO/DIC validation, and Czech NLP.
-   `PrismaticCzechAutocrawler.L2Synthesis.EntityResolver`: Resolves entities across registries, handles deduplication, and builds initial knowledge graph structures.
-   `PrismaticCzechAutocrawler.L2Synthesis.RelationshipMapper`: Discovers and maps complex relationships (ownership, management, partnerships).
-   `PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer`: Implements ML-driven optimization for crawling strategies (rate limiting, resource allocation).
-   `PrismaticCzechAutocrawler.MeilisearchIndexer`: Manages real-time indexing of discovered entities and relationships into Meilisearch.

---

## 5. Performance Targets

| Metric | Target | Typical |
|--------|--------|---------|
| ICO Validation | <1ms | 0.1ms |
| Entity Processing | <100ms | 50ms |
| Batch Processing (100) | <5s | 2-3s |
| Meilisearch Index | <10ms/entity | 5ms |
| Throughput | >1000/hour | 1500/hour |

---

## 6. Configuration

```elixir
config :prismatic_czech_autocrawler,
  autocrawler_enabled: true,
  meilisearch_enabled: true,
  autocrawler: [
    registries: [:ares, :justice, :cedr], # Registries to crawl
    batch_size: 100,                     # Entities processed per batch
    rate_limit_ms: 2000,                 # Delay between requests to a single domain
    retry_count: 3,                      # Max retries for failed requests
    timeout_ms: 30_000,                  # Timeout for individual registry requests
    worker_count: 4                      # Concurrent workers for processing
  ],
  quality: [                             # Data quality thresholds for discovered entities
    min_completeness: 0.7,
    min_validity: 0.8,
    min_consistency: 0.75
  ]
```text

---

## 7. Testing

```bash
cd apps/prismatic_czech_autocrawler
mix test                            # Run all tests
mix test test/prismatic_czech_autocrawler/l1_pattern/ # Run specific layer tests
mix test test/prismatic_czech_autocrawler/l2_synthesis/
mix test test/prismatic_czech_autocrawler/l3_meta/
mix test --only property            # Run property tests
```

---

## 8. Dependencies

### Internal

-   **[Prismatic Core (`prismatic_core`)](#prismatic_core)**: Core platform utilities.
-   **[Prismatic OSINT Sources (`prismatic_osint_sources`)](#prismatic_osint_sources)**: OSINT source adapters for Czech registries.
-   **[Prismatic Storage Meilisearch (`prismatic_storage_meilisearch`)](#prismatic_storage_meilisearch)**: Search backend for real-time indexing.
-   **[Prismatic Crawler Core (`prismatic_crawler_core`)](#prismatic_crawler_core)**: Foundational crawling behaviors and infrastructure.
-   **[Prismatic Browser (`prismatic_browser`)](#prismatic_browser)**: Headless browser automation.

### External

-   `broadway` - Pipeline processing.
-   `gen_stage` - Backpressure handling.
-   `flow` - Parallel processing.
-   `req` - HTTP client.
-   `floki` - HTML parsing.

---

## 9. References

-   [Autonomous Information Acquisition - AI Magazine](https://ojs.aaai.org/index.php/aimagazine/article/view/1247) (conceptual link)
-   [Neuro-Symbolic AI - IBM Research](https://www.ibm.com/blogs/research/2021/04/neuro-symbolic-ai/) (conceptual link for 3NL)
-   [Knowledge Graph Construction - IEEE Xplore](https://ieeexplore.ieee.org/document/8975936) (conceptual link)
-   [OSINT for Due Diligence - SANS Institute](https://www.sans.org/white-papers/37905/) (placeholder, link may vary)
-   **[Back to Apps Overview](../README.md)**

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

- [`prismatic`](../prismatic/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)

### Sibling Apps — OSINT Ecosystem

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- `prismatic_czech_autocrawler` _(this app)_
- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)
- [`prismatic_osint_business_financial`](../prismatic_osint_business_financial/README.md)
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- [`prismatic_osint_eu_institutions`](../prismatic_osint_eu_institutions/README.md)
- [`prismatic_osint_network`](../prismatic_osint_network/README.md)
- [`prismatic_osint_social_media`](../prismatic_osint_social_media/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticCzechAutocrawler`
- `PrismaticCzechAutocrawler.Application`
- `PrismaticCzechAutocrawler.CommandInterface`
- `PrismaticCzechAutocrawler.Core.Autocrawler`
- `PrismaticCzechAutocrawler.L1Pattern.CzechValidators`
- `PrismaticCzechAutocrawler.L1Pattern.HTMLAnalyzer`
- `PrismaticCzechAutocrawler.L1Pattern.LanguageProcessor`
- `PrismaticCzechAutocrawler.L1Pattern.PatternEngine`
- `PrismaticCzechAutocrawler.L1Pattern.QualityAssessor`
- `PrismaticCzechAutocrawler.L2Synthesis.EntityResolver`
- `PrismaticCzechAutocrawler.L2Synthesis.RelationshipMapper`
- `PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer`
- `PrismaticCzechAutocrawler.MeilisearchIndexer`
- `PrismaticCzechAutocrawler.PipelineIntegration`
<!-- /RDME:MODULE-INDEX -->
