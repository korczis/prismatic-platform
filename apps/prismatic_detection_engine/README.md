# Aplikace Prismatic Detection Engine — Univerzální vícevektorové detekční jádro (Prismatic Detection Engine)

## 🇨🇿 Manažerské shrnutí

### Co je `prismatic_detection_engine`

`prismatic_detection_engine` je univerzální, vícevektorová detekční a srovnávací platforma pro pokročilé white-hat zpravodajské operace v rámci Prismatic Platformy. Sjednocuje pět specializovaných detekčních vektorů — korelaci entit (OSINT), bezpečnostní analýzu hrozeb, validaci kvality dat, detekci vzorů (ML) a konkurenční zpravodajství — pod jednotné, vysoce výkonné API. Klíčovou vlastností je cross-vector korelace, která spojuje slabé signály z jednotlivých domén do silných indikátorů a odhaluje souvislosti, jež izolovaná analýza nezachytí. Hlavním vstupním bodem je `UniversalDetector`, který paralelně provádí detekci napříč všemi vektory a generuje sjednocenou rizikovou skóre s rekomendacemi.

### Pět detekčních vektorů

Vektor A (Entity Correlation) provádí korelaci entit napříč 33 a více OSINT zdroji s pokročilými algoritmy: přesné shody identifikátorů (IČO, LEI, VAT), fuzzy matching jmen s mezinárodními variantami, normalizace adres, geografická korelace a temporální analýza. Vektor B (Threat Analysis) analyzuje indikátory kompromitace (IP adresy, domény, hashe, URL, e-maily), behaviorální vzorce (C2 komunikace, exfiltrace, laterální pohyb) a rozpoznává APT skupiny, ransomware a malwarové rodiny. Vektor C (Quality Validation) hodnotí kvalitu dat ve čtyřech dimenzích — úplnost, přesnost, konzistence a aktuálnost — s váženým skóre a klasifikací A+ až F. Vektor D (Pattern Detection) využívá strojové učení (Isolation Forest, clustering, neuronové sítě) a statistické metody (Z-score, IQR) pro detekci anomálií a podvodů. Vektor E (Competitive Intelligence) provádí strategickou analýzu trhu pomocí rámců SWOT a Porterových pěti sil, sleduje patenty, finanční reporty a inovační aktivity konkurence.

### Strojové učení a výkon

Engine je postaven na knihovnách Nx (numerické výpočty), Scholar (ML algoritmy), Explorer (datová analýza) a Flow (paralelní pipeline). Pro warm-cache dosahuje latence pod 200 ms pro univerzální detekci napříč všemi pěti vektory, pod 50 ms pro jednovektorovou analýzu a pod 100 ms pro cross-vector korelaci. Propustnost paralelních detekcí se pohybuje od 2 000 entit za sekundu (Entity Correlation) až po 40 000 záznamů za sekundu (Quality Validation) na čtyřjádrovém systému. ETS cache, lazy loading ML modelů a konfigurovatelná hloubka analýzy (light, standard, deep) umožňují přizpůsobení výkonu konkrétnímu use-case.

### Praktické nasazení a integrace

V provozu `prismatic_detection_engine` napájí scénáře jako due diligence a KYC ověření právnických osob, fraud detection v bankovních transakcích, security assessment síťových logů, tržní analýzu konkurence a strategický monitoring inovací. Latence a propustnost jej činí vhodným pro real-time security operation centra (SOC), kontinuální monitorování compliance i strategické rozhodování v M&A operacích. Všechny detekce jsou auditovány přes `prismatic_audit`, vystaveny přes `prismatic_api` a vizualizovány v dashboardech `prismatic_web`. Telemetrie skrze `:telemetry` event handlery umožňuje real-time monitoring a metriky. Ethické usuzování garantuje `prismatic_ai_alignment_core` a bezpečnost dat dohledá `app_ai_safety` s plnou trasovatelností v `app_ai_transparency`.

## Original English content

# Prismatic Detection Engine (`prismatic_detection_engine`) - Universal Multi-Vector Intelligence Detection

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-intelligence%20analysis-blue.svg)]()

## Abstract

`prismatic_detection_engine` is a universal, multi-vector detection and comparison platform engineered for advanced white-hat intelligence operations within the Prismatic Platform. It unifies five specialized detection vectors—Entity Correlation, Threat Analysis, Quality Validation, Pattern Detection, and Competitive Intelligence—into a single, high-performance API. Leveraging advanced Machine Learning (ML) powered analysis and sophisticated cross-vector correlation techniques, this module identifies, analyzes, and compares complex intelligence artifacts with high precision and low latency. It is critical for advanced Open-Source Intelligence (OSINT), cybersecurity, data quality assurance, and strategic intelligence applications, ensuring a robust and proactive defense against emerging threats and insights into complex data landscapes.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

In the era of information overload, identifying critical signals amidst noise and discerning complex patterns across disparate data streams is a major challenge for intelligence professionals. Traditional single-vector analysis methods often miss subtle correlations or emergent threats. `prismatic_detection_engine` addresses these by integrating principles from multi-source intelligence fusion, advanced pattern recognition, and decision theory:

-   **Multi-Vector Intelligence Fusion:** This module addresses the theoretical challenges and practical benefits of fusing intelligence from disparate sources and modalities (e.g., structured OSINT data, behavioral patterns, network telemetry, financial information). It aims to create a more coherent and comprehensive understanding of complex situations by combining weak signals into strong indicators through cross-vector correlation.
-   **Pattern Recognition & Anomaly Detection:** At its core, the engine applies fundamental principles of pattern recognition (both statistical and ML-based) and anomaly detection. It uses algorithms like Isolation Forest, clustering methods, and various statistical tests (e.g., Z-score, IQR) to identify deviations from normal behavior, expected patterns, or baseline metrics, thereby flagging potential threats or anomalies.
-   **Epistemology of Evidence & Confidence Scoring:** The "Quality Validation" vector and the emphasis on "Source Reliability" and "Confidence Scoring" are rooted in epistemic considerations for intelligence gathering. The engine continuously assesses the reliability, validity, and completeness of evidence, quantifying the certainty of findings and supporting robust evidential reasoning.
-   **Competitive Intelligence & Strategic Analysis:** Detection within the context of competitive intelligence draws upon established frameworks like SWOT (Strengths, Weaknesses, Opportunities, Threats) and Porter's Five Forces. It automates the collection and analysis of market, innovation, and financial data to provide strategic insights for decision-makers.
-   **White Hat Operations & Defensive Security:** The platform is explicitly designed for "white hat" operations, meaning ethical, authorized activities aimed at identifying vulnerabilities, threats (e.g., IOCs, APTs), and risks to enhance defensive security postures. It functions as a proactive defense mechanism against cyber threats and information warfare.
-   **AI for Intelligence Analysis:** Positioned as a key example of AI-driven intelligence analysis, `prismatic_detection_engine` leverages advanced ML algorithms to enhance human capabilities in complex investigative tasks, automate threat hunting, and accelerate decision-making processes by processing and correlating vast amounts of data at machine speed.

---

## 2. Architecture & Design

`prismatic_detection_engine` functions as a central, high-performance hub for multi-vector intelligence detection and comparison, unifying diverse analytical capabilities.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Intelligence Inputs
        A[OSINT Data (prismatic_osint_core)] --> B{Universal Detector};
        C[Network Telemetry (e.g., IDS/IPS)] --> B;
        D[Financial Transactions] --> B;
        E[Competitive Data (Web Crawlers)] --> B;
        F[Internal System Logs] --> B;
    end

    subgraph "Prismatic Detection Engine (prismatic_detection_engine)"
        B -- Routes/Processes --> G[Vector A: Entity Correlator];
        B -- Routes/Processes --> H[Vector B: Threat Analyzer];
        B -- Routes/Processes --> I[Vector C: Quality Validator];
        B -- Routes/Processes --> J[Vector D: Pattern Detector];
        B -- Routes/Processes --> K[Vector E: Competitive Analyzer];
        G & H & I & J & K -- Feed Into --> L[Cross-Vector Correlation Engine];
        L -- Generates --> M[Findings & Intelligence Reports];
        L -- Applies --> N[ML-Powered Analysis (prismatic_algorithms)];
    end

    subgraph Prismatic Platform Services
        M -- Stored In --> O[Prismatic Storage];
        M -- Audited By --> P[Prismatic Audit];
        M -- Exposed Via --> Q[Prismatic API (/api)];
        M -- Visualized In --> R[Prismatic Web (Dashboard)];
        M -- Guided By --> S[Prismatic AI Alignment Core];
        M -- Monitored By --> T[App AI Safety];
        M -- Traced By --> U[App AI Transparency];
        M -- Used By --> V[Prismatic Agents];
        N -- Utilizes --> W[Prismatic Core (Utilities)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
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
    style U fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style W fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```

### 2.2 Key Features

-   **Universal Detector API**: Unifies 5 specialized detection vectors—Entity Correlation, Threat Analysis, Quality Validation, Pattern Detection, and Competitive Intelligence—under a single, extensible API.
-   **Multi-Vector Intelligence Fusion**: Automatically correlates findings across different detection vectors, uncovering subtle relationships and emergent insights not visible through isolated analysis.
-   **ML-Powered Analysis**: Leverages advanced Machine Learning algorithms (e.g., Isolation Forest, clustering, statistical methods from [prismatic_algorithms](#prismatic_algorithms)) for robust anomaly detection and pattern identification.
-   **High Performance & Low Latency**: Optimized for real-time operation, achieving sub-100ms latency for cross-vector correlation and supporting high throughput.
-   **Configurable Detection Rules**: Supports declarative definition and dynamic loading of detection rules and thresholds, allowing for adaptive threat intelligence and evolving analytical needs.
-   **White Hat Use Cases**: Specifically designed for ethical intelligence gathering and defensive security applications, aiding in due diligence, fraud detection, security assessment, and market analysis.

### 2.3 Detection Vectors (Specialized Capabilities)

#### Vector A: Entity Correlation
-   **Purpose**: OSINT entity detection and disambiguation across diverse sources.
-   **Key Capabilities**: Identifier matching (IČO, LEI, VAT), fuzzy name matching (international variants), address normalization, geographic correlation, and confidence scoring.

#### Vector B: Threat Analysis
-   **Purpose**: Cybersecurity threat detection and identification of malicious activities.
-   **Key Capabilities**: Indicators of Compromise (IOC) analysis (IPs, domains, hashes, URLs), behavioral pattern recognition (C2, exfiltration, lateral movement), Advanced Persistent Threat (APT) recognition, and risk assessment.

#### Vector C: Quality Validation
-   **Purpose**: Data quality assessment and source reliability evaluation.
-   **Key Capabilities**: Four-dimension scoring (Completeness, Accuracy, Consistency, Timeliness), cross-source validation, historical quality trend analysis, and source reliability ranking.

#### Vector D: Pattern Detection
-   **Purpose**: ML-powered anomaly and behavioral pattern detection.
-   **Key Capabilities**: Statistical methods (Z-score, IQR), machine learning algorithms (Isolation Forest, clustering), fraud detection (transaction patterns), and network analysis (community detection, centrality).

#### Vector E: Competitive Intelligence
-   **Purpose**: Market analysis and strategic competitive assessment.
-   **Key Capabilities**: Competitor identification and positioning, innovation tracking (patent analysis, R&D monitoring), SWOT/Porter's Five Forces analysis, and financial intelligence (revenue, funding).

---

## 3. Platform Integration & Usage

`prismatic_detection_engine` is a pivotal component for augmenting human intelligence analysis capabilities, providing a robust foundation for proactive threat identification and strategic insight generation across the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: All detection services (universal detection, specific vector analysis, querying findings, generating reports) are exposed via the `prismatic_api`, enabling programmatic access for various platform components and external security operation centers (SOCs).
-   **[Prismatic Academy (`/academy`)]**: The Academy offers advanced modules on OSINT, threat intelligence, data quality assurance, ML for anomaly detection, and competitive intelligence, utilizing `prismatic_detection_engine` for practical case studies.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to define new detection algorithms, refine cross-vector correlation rules, integrate new data sources, and visualize complex intelligence findings.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for simulating attack scenarios, stress-testing detection algorithms against adversarial inputs, benchmarking performance across vectors, and validating the efficacy of correlation rules.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_detection_engine` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: Specialized `prismatic_agents` (e.g., `risk-intelligence-commander`, `threat-hunter-agent`, `market-analyst-agent`) utilize these detection services for their operations, receiving alerts and intelligence artifacts.
-   **[Prismatic OSINT Core (`prismatic_osint_core`)]**: This module is a primary consumer of `prismatic_osint_core`'s foundational OSINT data and processing capabilities, leveraging it for entity correlation and other OSINT-driven vectors.
-   **[Prismatic OSINT Sources (`prismatic_osint_sources`)]**: Provides specific data source adapters (e.g., for commercial registries, threat intelligence feeds, news archives) essential for evidence collection across detection vectors.
-   **[Prismatic Algorithms (`prismatic_algorithms`)]**: `prismatic_detection_engine` extensively utilizes algorithms from `prismatic_algorithms` for ML-powered analysis, statistical methods, clustering, and numerical computing.
-   **[Prismatic Storage (`prismatic_storage`)]**: Raw intelligence data, detection results, and generated reports are securely stored and managed by `prismatic_storage`, ensuring data integrity and long-term accessibility.
-   **[Prismatic Audit (`prismatic_audit`)]**: All detection activities, findings, and correlation events are meticulously logged by `prismatic_audit`, providing a comprehensive and immutable audit trail for compliance and forensic analysis.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that intelligence analysis and threat detection processes adhere to ethical guidelines and human values, monitoring for potential biases in pattern recognition or risk assessment.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors for safety-critical threats identified by the detection engine, triggering alerts or interventions if potential risks to platform operations or external entities are detected.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all detection actions and intelligence findings, ensuring accountability and traceability in complex investigations.
-   **[Prismatic Web (`prismatic_web`)]**: The main web interface provides dashboards for visualizing detection results, threat landscapes, data quality metrics, and competitive intelligence reports.

### 3.1 Quick Start

#### Basic Usage

```elixir
# Run comprehensive detection across all vectors for a target entity
{:ok, results} = PrismaticDetectionEngine.UniversalDetector.detect_all(
  target_entity_data, # E.g., %{name: "Acme Corp", ico: "12345678", ip: "192.168.1.1"}
  vectors: [:entity, :threat, :quality, :pattern, :competitive],
  analysis_depth: :standard # :light, :standard, :deep
)

# Individual vector detection
{:ok, entities} = PrismaticDetectionEngine.detect_entities(%{name: "John Doe"})
{:ok, threats} = PrismaticDetectionEngine.detect_threats(%{ip: "1.2.3.4", domain: "bad.com"})
{:ok, quality} = PrismaticDetectionEngine.validate_quality(dataset_sample)
{:ok, patterns} = PrismaticDetectionEngine.detect_patterns(time_series_data)
{:ok, intel} = PrismaticDetectionEngine.analyze_competitive_landscape(%{company_name: "Competitor A"})
```

#### White Hat Use Cases

##### Due Diligence & KYC
```elixir
{:ok, results} = PrismaticDetectionEngine.UniversalDetector.detect_all(company_profile,
  vectors: [:entity, :quality, :competitive],
  analysis_depth: :deep
)
# Results include: correlated entities, data quality score, market position insights.
```

##### Security Assessment
```elixir
{:ok, security_results} = PrismaticDetectionEngine.UniversalDetector.detect_all(network_logs,
  vectors: [:threat, :pattern, :quality],
  threat_options: %{severity_threshold: :low, include_behavioral: true}
)
# Results include: IOCs, identified attack patterns, data quality of logs.
```

---

## 4. Key Modules

-   `PrismaticDetectionEngine.UniversalDetector`: The main API facade for orchestrating multi-vector detection and correlation.
-   `PrismaticDetectionEngine.EntityCorrelator`: Implements logic for OSINT entity correlation across sources.
-   `PrismaticDetectionEngine.ThreatAnalyzer`: Specialized module for cybersecurity threat detection and IOC analysis.
-   `PrismaticDetectionEngine.QualityValidator`: Assesses data quality across four dimensions (Completeness, Accuracy, Consistency, Timeliness).
-   `PrismaticDetectionEngine.PatternDetector`: Applies ML-powered algorithms for anomaly and behavioral pattern detection.
-   `PrismaticDetectionEngine.CompetitiveAnalyzer`: Conducts market analysis and strategic competitive intelligence.
-   `PrismaticDetectionEngine.CrossVectorCorrelator`: Engine for fusing and correlating findings across different detection vectors.

---

## 5. Performance

### 5.1 Throughput (per second)

| Vector | Single Detection | Batch (100) | Parallel (4 cores) |
|--------|------------------|-------------|---------------------|
| Entity Correlation | ~50 ops/s | ~2,000 | ~8,000 |
| Threat Detection | ~100 ops/s | ~5,000 | ~20,000 |
| Quality Validation | ~200 ops/s | ~10,000 | ~40,000 |
| Pattern Detection | ~30 ops/s | ~1,500 | ~6,000 |

### 5.2 Latency (99th percentile)

| Operation | Cold Start | Warm Cache |
|-----------|------------|------------|
| Universal Detection | <2s | <200ms |
| Single Vector | <500ms | <50ms |
| Cross-Vector Correlation | <800ms | <100ms |

---

## 6. Configuration

```elixir
config :prismatic_detection_engine,
  entity_correlation: %{
    default_threshold: 0.7,    # Minimum confidence for entity correlation
    max_results: 100,          # Max correlated entities to return
    cache_ttl: :timer.hours(1) # Cache time-to-live for entity lookups
  },
  threat_detection: %{
    severity_threshold: :medium, # Minimum severity to flag a threat
    analysis_depth: :standard,   # :light, :standard, :deep
    cache_ttl: :timer.minutes(15)
  },
  quality_validation: %{
    dimensions: [:completeness, :accuracy, :consistency, :timeliness], # Active quality dimensions
    weights: %{completeness: 0.3, accuracy: 0.3, consistency: 0.2, timeliness: 0.2} # Weighting for quality score
  },
  pattern_detection: %{
    algorithms: [:statistical, :isolation_forest, :clustering], # Enabled algorithms
    anomaly_threshold: 0.8 # Anomaly score threshold (0.0-1.0)
  }
```

---

## 7. Testing

```bash
cd apps/prismatic_detection_engine
mix test                            # Run all tests
mix test test/prismatic_detection_engine/entity_correlator_test.exs # Test specific vectors
```

---

## 8. Dependencies

### Internal

-   **[Prismatic OSINT Core (`prismatic_osint_core`)](#prismatic_osint_core)**: OSINT foundation for data acquisition and initial processing.
-   **[Prismatic OSINT Sources (`prismatic_osint_sources`)](#prismatic_osint_sources)**: Specific source adapters for OSINT data feeds.
-   **[Prismatic Algorithms (`prismatic_algorithms`)](#prismatic_algorithms)**: Comprehensive library for ML algorithms, numerical computing, and statistical methods.
-   **[Prismatic Storage (`prismatic_storage`)](#prismatic_storage)**: For persistence of raw data, detection results, and reports.
-   **[Prismatic Core (`prismatic_core`)](#prismatic_core)**: Core platform utilities and types.

### External

-   `nx` - Numerical computing library for Elixir.
-   `scholar` - Machine learning algorithms in Elixir.
-   `explorer` - Data analysis and manipulation for Elixir.
-   `flow` - Parallel processing pipelines.

---

## 9. References

-   [Multi-Source Information Fusion - IEEE Xplore](https://ieeexplore.ieee.org/document/8667634) (conceptual link)
-   [Anomaly Detection - Wikipedia](https://en.wikipedia.org/wiki/Anomaly_detection)
-   [Competitive Intelligence - SCIP](https://www.scip.org/page/What_is_CI) (placeholder, link may vary)
-   [White Hat Hacking - Wikipedia](https://en.wikipedia.org/wiki/White_hat_hacker)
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

- [`prismatic_osint_business_financial`](../prismatic_osint_business_financial/README.md)
- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- [`prismatic_osint_eu_institutions`](../prismatic_osint_eu_institutions/README.md)
- [`prismatic_osint_social_media`](../prismatic_osint_social_media/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticDetectionEngine`
- `PrismaticDetectionEngine.Application`
- `PrismaticDetectionEngine.CompetitiveAnalyzer`
- `PrismaticDetectionEngine.EntityCorrelator`
- `PrismaticDetectionEngine.PatternDetector`
- `PrismaticDetectionEngine.QualityValidator`
- `PrismaticDetectionEngine.Telemetry`
- `PrismaticDetectionEngine.ThreatAnalyzer`
- `PrismaticDetectionEngine.UniversalDetector`
<!-- /RDME:MODULE-INDEX -->
