# Aplikace Prismatic Czech Courts — Právní intelligence a analýza judikatury (Prismatic Czech Courts - Legal Intelligence & Case Law Analysis)

## 🇨🇿 Manažerské shrnutí

`prismatic_czech_courts` je specializovaný modul pro sběr a analýzu právních informací z českých soudních systémů. Poskytuje real-time přístup k judiciálním záznamům, pokročilé vyhledávání v judikatuře, automatizovaný parsing soudních dokumentů a přesnou extrakci entit (účastníci řízení, soudci, výroky, typy případů, spisové značky) z právních textů. Modul využívá specializované techniky NLP pro češtinu — pojmenovaná entita (NER) přizpůsobená právní terminologii, sémantické vyhledávání precedentů přesahující prosté klíčové slovo, klasifikaci řízení (trestní, civilní, správní) a rekonstrukci časové osy soudních proceedings.

Pokrývá celou hierarchii české justice: Ústavní soud (ÚS), Nejvyšší soud (NS), Nejvyšší správní soud (NSS), vrchní soudy (VS), krajské soudy (KS) a okresní soudy (OS) — primárně přes portál InfoSoud (`https://infosoud.justice.cz`) a další veřejné rejstříky. Klíčové moduly zahrnují `APIClient` (komunikace s InfoSoud API), `CaseSearch` (pokročilé hledání precedentů), `DocumentParser` (extrakce textu ze soudních dokumentů), `EntityExtractor` (NER pro právní texty), `CaseClassifier` (klasifikace případů), `TimelineBuilder` (chronologické rekonstrukce) a `LegalNLP` (jádro NLP funkcí pro češtinu). Konfigurovatelná TTL cache (86 400 s default) zajišťuje efektivitu opakovaných dotazů.

Modul je klíčovou komponentou pro legal due diligence, compliance a OSINT investigace v českém právním prostředí. Přímo se integruje s `prismatic_cer` (právní rizika zaměstnanců a dodavatelů kritické infrastruktury), `prismatic_osint_core` (obohacení OSINT analýz judikaturou), `prismatic_crawler` (akvizice dat z dynamických soudních webů), `prismatic_browser` (headless automatizace) a `prismatic_3nl` (pokročilé NLP pro češtinu). Důraz na **provenanci dat a auditovatelnost** — všechny extrakce a přístupy jsou logovány v `prismatic_audit` s nezměnitelnou stopou, což je kritické pro právní integritu, defenzibilitu a regulatorní soulad.

### Hlavní schopnosti

- **Court Data Access**: robustní napojení na české soudní databáze (InfoSoud) s real-time nebo near-real-time akvizicí dat.
- **Case Law Search**: pokročilé vyhledávání zahrnující sémantickou search a fasetové filtrování pro nalezení relevantních precedentů, statutů a judiciálních výroků.
- **Document Analysis**: automatický parsing a strukturování soudních dokumentů (rozsudky, žaloby) s extrakcí klíčových informací z nestrukturovaného textu.
- **Entity Extraction**: NER pro českou právní terminologii — strany řízení, soudci, právní zástupci, soudní rozhodnutí, **spisová značka**.
- **Timeline Construction**: rekonstrukce průběhu případů a historických událostí pro chronologické pochopení proceedings.
- **Automated Risk Profiling**: identifikace vzorců sporů, insolvencí a porušení compliance asociovaných s entitami nebo osobami.
- **Multilingual Support**: NLP přizpůsobené českým právním textům s vysokou přesností v specializované lingvistické doméně.

### Pokrytí justice

Modul pokrývá kompletní hierarchii: Ústavní soud (US), Nejvyšší soud (NS), Nejvyšší správní soud (NSS), vrchní soudy (KS), krajské soudy (KSU), okresní soudy (OS) — všechny dostupné přes InfoSoud portál.

## Original English content

# Prismatic Czech Courts (`prismatic_czech_courts`) - Legal Intelligence & Case Law Analysis

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-legal%20intelligence-blue.svg)]()

## Abstract

`prismatic_czech_courts` is a specialized module providing comprehensive legal intelligence gathering and analysis from Czech court systems. It offers real-time access to judicial records, advanced case law search, automated document parsing, and precise entity extraction (parties, judges, outcomes, case types) from legal texts. By leveraging sophisticated Natural Language Processing (NLP) techniques tailored for Czech legal language, this module serves as a critical component for legal due diligence, compliance, and [Open-Source Intelligence (OSINT)](#osint-open-source-intelligence) investigations within the Czech legal landscape, enabling efficient and auditable access to judicial information.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

Accessing, understanding, and analyzing legal information from national court systems is often a complex and time-consuming process, requiring specialized legal knowledge and significant manual effort. The unstructured nature of judicial documents, the specificity of legal language (especially in non-English jurisdictions), and the sheer volume of case law pose significant challenges for automated legal intelligence. `prismatic_czech_courts` addresses these by integrating principles from legal information systems, natural language processing, and AI for legal reasoning:

-   **Legal Information Systems & Jurisprudence:** The module is built upon the principles of legal information systems, aiming to organize, store, and retrieve legal knowledge efficiently. It interacts with the structure of Czech jurisprudence, including different court hierarchies and types of legal proceedings, to provide contextualized search and analysis.
-   **Natural Language Processing (NLP) for Legal Texts:** Leverages specialized NLP techniques adapted for the nuances of Czech legal language. This includes advanced named entity recognition (NER) for identifying legal entities, judges, parties, and specific legal concepts; information extraction for structured data from unstructured text; and semantic search to find relevant legal precedents beyond keyword matching.
-   **Knowledge Representation in Legal AI:** Focuses on how legal precedents, case facts, arguments, and judicial outcomes can be effectively represented and analyzed. This enables the system to support sophisticated case law search, identify legal principles, and contribute to automated legal reasoning processes.
-   **Open-Source Intelligence (OSINT) in Legal Due Diligence:** Positioned as a key tool for OSINT collection in legal contexts. It automates the gathering of publicly available judicial information, which is critical for conducting legal due diligence, assessing an entity's or individual's litigation history, and evaluating legal risk profiles.
-   **Data Provenance & Auditability:** Emphasizes the importance of tracking the provenance of all legal information extracted from court systems and maintaining immutable audit trails of access and analysis. This is crucial for ensuring the legal integrity, verifiability, and defensibility of intelligence products, particularly for compliance and regulatory purposes.

---

## 2. Architecture & Design

`prismatic_czech_courts` functions as a specialized legal intelligence engine, providing structured access and advanced analytical capabilities for Czech judicial data.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Czech Court Databases (External)
        A[InfoSoud.cz] -- Data Feeds --> B{Crawler/Extractor Module};
        C[Justice.cz] -- Data Feeds --> B;
        D[Other Public Registers] -- Data Feeds --> B;
    end

    subgraph "Prismatic Czech Courts (prismatic_czech_courts)"
        B -- Extracts Raw Data --> E[Document Parser & Preprocessor];
        E -- Processes --> F[Legal NLP Engine (Czech-specific)];
        F -- Identifies --> G[Entity Extraction (Parties, Judges, Spisová Značka)];
        F -- Classifies --> H[Case Type Classification (Criminal, Civil, Admin)];
        F -- Analyzes --> I[Case Law Search & Analysis Engine];
        G & H & I -- Stores --> J[Structured Legal Data & Entities];
    end

    subgraph Prismatic Platform Services
        J -- Indexed For --> K[Prismatic Storage (e.g., Meilisearch)];
        J -- Consumed By --> L[Prismatic OSINT Core];
        J -- Exposed Via --> M[Prismatic API (/api)];
        J -- Audited By --> N[Prismatic Audit];
        B -- Leverages --> O[Prismatic Crawler (Data Acquisition)];
        O -- Utilizes --> P[Prismatic Browser (Headless Automation)];
        F -- Uses --> Q[Prismatic 3NL (Advanced NLP)];
        J -- Relies On --> R[Prismatic Core (Utilities)];
        J -- Used By --> S[Prismatic Agents (Legal Analysts)];
        J -- Guided By --> T[Prismatic AI Alignment Core];
        J -- Checked By --> U[App AI Safety];
        J -- Traced By --> V[App AI Transparency];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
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
    style P fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
```

### 2.2 Key Features

-   **Court Data Access**: Establishes robust connections to Czech court databases (e.g., InfoSoud.cz), enabling real-time or near real-time data acquisition for legal intelligence.
-   **Case Law Search**: Advanced search capabilities, including semantic search and faceted filtering, to find relevant legal precedents, statutes, and judicial opinions based on complex queries.
-   **Document Analysis**: Automated parsing and structuring of judicial documents (e.g., court rulings, petitions) to extract key information from unstructured text.
-   **Entity Extraction**: Utilizes specialized Natural Language Processing (NLP) models for Czech legal language to identify and extract critical entities such as parties involved, judges, legal representatives, court decisions, and [spisová značka](#spisov%C3%A1-zna%C4%8Dka) (case file number).
-   **Timeline Construction**: Reconstructs case progression and historical events from judicial records, enabling a clear chronological understanding of legal proceedings.
-   **Automated Risk Profiling**: Contributes to legal risk assessment by identifying patterns of litigation, insolvency, or compliance violations associated with entities or individuals.
-   **Multilingual Support**: Tailored NLP capabilities specifically for Czech legal texts, ensuring high accuracy in a specialized linguistic domain.

---

## 3. Platform Integration & Usage

`prismatic_czech_courts` is a foundational component for legal intelligence, compliance, and due diligence workflows within the Prismatic Platform, providing unparalleled access to Czech judicial data.

-   **[Prismatic API (`/api`)]**: Legal intelligence services (e.g., case search, entity extraction from legal texts, case details retrieval) are exposed via the `prismatic_api`, enabling programmatic access for legal tech applications and internal systems.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on legal NLP, OSINT for legal due diligence, Czech legal information systems, and the application of AI in legal research, using `prismatic_czech_courts` for practical exercises.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to refine legal NLP models, customize entity extraction rules for new types of judicial documents, and develop new legal reasoning algorithms.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for simulating legal case scenarios, stress-testing case law search algorithms, benchmarking legal document analysis performance, and validating the accuracy of entity extraction.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_czech_courts` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: Specialized `prismatic_agents` (e.g., `legal-research-agent`, `due-diligence-agent`) leverage court data for investigations, risk assessments, and compliance checks.
-   **[Prismatic OSINT Core (`prismatic_osint_core`)]**: The legal intelligence gathered serves as critical input for `prismatic_osint_core`, enriching the platform's broader OSINT capabilities with structured judicial data.
-   **[Prismatic OSINT Sources (`prismatic_osint_sources`)]**: Provides the specific source adapters for Czech court systems (e.g., InfoSoud, Justice.cz) that `prismatic_czech_courts` utilizes for data acquisition.
-   **[Prismatic Crawler (`prismatic_crawler`)]**: This module directly integrates with `prismatic_crawler` to acquire data from dynamic court websites and online judicial registers.
-   **[Prismatic Browser (`prismatic_browser`)]**: Utilizes `prismatic_browser` for robust headless browser automation, essential for interacting with complex web interfaces of court systems.
-   **[Prismatic 3NL (`prismatic_3nl`)]**: Leverages `prismatic_3nl` for advanced Natural Language Processing (NLP) capabilities tailored for Czech legal texts, enhancing document analysis and entity extraction accuracy.
-   **[Prismatic Storage (`prismatic_storage`)]**: Legal documents, case data, and extracted entities are securely stored and managed by `prismatic_storage`, ensuring data integrity and long-term accessibility.
-   **[Prismatic Audit (`prismatic_audit`)]**: All data acquisition, analysis, and access to legal information are meticulously logged by `prismatic_audit`, providing a comprehensive and immutable audit trail for legal integrity and compliance.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that legal intelligence analysis and AI-driven recommendations derived from court data adhere to ethical guidelines and human values, preventing biased interpretations or outcomes.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors legal AI decisions for safety-critical implications, detecting and mitigating risks related to compliance violations or unintended legal consequences.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all legal AI decisions and data provenance, ensuring accountability and traceability in automated legal analysis.
-   **[Prismatic CER (`prismatic_cer`)]**: Integrates directly with `prismatic_cer` for compliance assessment for critical infrastructure operators, providing crucial data on legal risks of employees and suppliers.

### 3.1 Installation

Add to your `mix.exs` dependencies:

```elixir
def deps do
  [
    {:prismatic_czech_courts, in_umbrella: true}
  ]
end
```

### 3.2 Basic Usage

#### Search Cases

```elixir
# Search for cases in the Constitutional Court related to "svoboda projevu" (freedom of speech)
{:ok, cases} = PrismaticCzechCourts.search(
  court: :constitutional,
  query: "svoboda projevu",
  from_date: ~D[2020-01-01]
)
```

#### Get Case Details

```elixir
# Retrieve detailed information for a specific case using its unique identifier
{:ok, case} = PrismaticCzechCourts.get_case("US", "I. US 123/24") # US = Constitutional Court
```

#### Extract Entities from Legal Text

```elixir
# Automatically identify and extract entities (persons, organizations, case numbers, etc.) from a legal document's text
{:ok, entities} = PrismaticCzechCourts.extract_entities(case.text)
```

---

## 4. Key Modules

-   `PrismaticCzechCourts.APIClient`: Handles secure communication with Czech court databases (e.g., InfoSoud API).
-   `PrismaticCzechCourts.CaseSearch`: Implements advanced search functionalities for legal precedents and judicial records.
-   `PrismaticCzechCourts.DocumentParser`: Parses and extracts raw text from various judicial document formats.
-   `PrismaticCzechCourts.EntityExtractor`: Utilizes specialized NLP models for named entity recognition in legal texts.
-   `PrismaticCzechCourts.CaseClassifier`: Classifies legal cases by type (criminal, civil, administrative, etc.).
-   `PrismaticCzechCourts.TimelineBuilder`: Constructs chronological timelines of legal proceedings from extracted data.
-   `PrismaticCzechCourts.LegalNLP`: Core NLP functionalities tailored for Czech legal language.

---

## 5. Supported Courts

`prismatic_czech_courts` provides integrated access to various levels of the Czech judicial system, primarily through the InfoSoud portal and other public registers.

| Court | Code | Data Source | Description |
|-------|------|-------------|-------------|
| **Constitutional Court** | US | InfoSoud | Ústavní soud ČR (Constitutional Court of the Czech Republic). |
| **Supreme Court** | NS | InfoSoud | Nejvyšší soud ČR (Supreme Court of the Czech Republic). |
| **Supreme Administrative Court** | NSS | InfoSoud | Nejvyšší správní soud ČR (Supreme Administrative Court of the Czech Republic). |
| **High Courts** | KS | InfoSoud | Vrchní soudy (High Courts, regional appellate courts). |
| **Regional Courts** | KSU | InfoSoud | Krajské soudy (Regional Courts, main trial courts). |
| **District Courts** | OS | InfoSoud | Okresní soudy (District Courts, local trial courts). |

---

## 6. Configuration

```elixir
config :prismatic_czech_courts,
  infosoud_url: "https://infosoud.justice.cz", # Base URL for InfoSoud API
  timeout: 30_000,                            # Default timeout for API requests in ms
  cache_ttl: 86_400,                          # Time-to-live for cached court data in seconds
  language: :cs                               # Default language for NLP processing
```

---

## 7. Testing

```bash
cd apps/prismatic_czech_courts
mix test                    # Run all tests
mix test --cover            # Run tests with coverage report
```

---

## 8. Dependencies

### Internal

-   **[Prismatic Core (`prismatic_core`)](#prismatic_core)**: Core platform utilities and types.
-   **[Prismatic OSINT Core (`prismatic_osint_core`)](#prismatic_osint_core)**: OSINT behaviors and infrastructure.
-   **[Prismatic OSINT Sources (`prismatic_osint_sources`)](#prismatic_osint_sources)**: Specific Czech legal data source adapters.
-   **[Prismatic Crawler (`prismatic_crawler`)](#prismatic_crawler)**: For web crawling and data acquisition from court websites.
-   **[Prismatic Browser (`prismatic_browser`)](#prismatic_browser)**: Headless browser automation for dynamic web interfaces.
-   **[Prismatic 3NL (`prismatic_3nl`)](#prismatic_3nl)**: Advanced Natural Language Processing capabilities for Czech legal texts.
-   **[Prismatic Storage (`prismatic_storage`)](#prismatic_storage)**: Storage abstraction for legal documents and extracted data.

### External

-   `req` - HTTP client for API interactions.
-   `floki` - HTML parsing for web scraping.
-   `ex_cldr` - Localization for Czech language processing.
-   `ex_nlp` - General NLP utilities.

---

## 9. References

-   [Czech Legal Information Systems - Justice.cz](https://www.justice.cz/)
-   [Natural Language Processing in Legal Domain - Stanford Law Review](https://www.stanfordlawreview.org/article/natural-language-processing-in-the-legal-domain/) (conceptual link)
-   [OSINT for Legal Due Diligence - SANS Institute](https://www.sans.org/white-papers/37905/) (placeholder, link may vary)
-   [Court System Hierarchy in the Czech Republic - Wikipedia](https://en.wikipedia.org/wiki/Courts_of_the_Czech_Republic)
-   **[Back to Apps Overview](../README.md)**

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
- [`prismatic_property_intelligence`](../prismatic_property_intelligence/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_cer`](../prismatic_cer/README.md)

### Sibling Apps — OSINT Ecosystem

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
- `prismatic_czech_courts` _(this app)_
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

- `PrismaticCzechCourts`
- `PrismaticCzechCourts.Application`
- `PrismaticCzechCourts.Clients.InfoDeskaClient`
- `PrismaticCzechCourts.Clients.ReqClient`
- `PrismaticCzechCourts.Extraction.EntityExtractor`
- `PrismaticCzechCourts.Extraction.LLMEntityExtractor`
- `PrismaticCzechCourts.Extraction.LocalNERExtractor`
- `PrismaticCzechCourts.Extraction.PdfExtractor`
- `PrismaticCzechCourts.Jobs.InfoDeskaCrawlerJob`
- `PrismaticCzechCourts.Telemetry`
<!-- /RDME:MODULE-INDEX -->
