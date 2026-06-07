# Aplikace prismatic_cer — Odolnost kritických subjektů (Critical Entity Resilience Compliance Platform)

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-compliance-blue.svg)]()

## 🇨🇿 Manažerské shrnutí

`prismatic_cer` je produkčně připravená compliance platforma pro provozovatele české kritické infrastruktury (CIO), která operacionalizuje povinnosti vyplývající ze **zákona č. 266/2025 Sb. (ochrana kritické infrastruktury)** a **zákona č. 264/2025 Sb. (transpozice směrnice NIS2 do českého práva)**. Modul automatizuje screening zaměstnanců, kontinuální prověřování dodavatelů (včetně analýzy skutečných majitelů — beneficial owners), reálné posuzování rizik s konfigurovatelnými prahy a generování auditovatelných compliance reportů. Cílový trh tvoří 500–6 000 českých subjektů s mandatorní compliance povinností (konzervativní odhad ARR potenciálu ~123 mil. Kč).

Architektura kombinuje OSINT z autoritativních českých registrů — **ARES** (administrativní registr ekonomických subjektů), **ISIR** (insolvenční rejstřík), **Obchodní rejstřík**, **InfoSoud**, **Exekuce** a **ČÚZK** (katastr nemovitostí) — s výpočetním rizikovým enginem využívajícím prioritně-založené skórování (kritické podmínky jako likvidace nebo aktivní insolvence vždy přebijí základní skóre přes `max()` logiku). Klíčové výkonové cíle: screening pod 5 sekund, vetting pod 30 sekund, detekce změn registrů do 24 hodin. ETS cache (5 specializovaných tabulek) zajišťuje sub-milisekundový přístup k opakovaně dotazovaným entitám.

Modul je integrován s `prismatic_osint_core`, `prismatic_osint_sources`, `prismatic_storage`, `prismatic_audit` a `prismatic_compliance` — tvoří specializovanou compliance vrstvu nad obecnou OSINT infrastrukturou platformy. Výstupem jsou strojově čitelné reporty (JSON/HTML/PDF) s plnou traceabilitou ke zdrojovým datům, použitelné jak pro interní governance, tak pro audity NÚKIB a sektorových regulátorů.

## Original English content

## Abstract

`prismatic_cer` is a specialized, production-grade compliance platform enabling Critical Infrastructure Operators (CIOs) in the Czech Republic to achieve and maintain adherence to national legislation, specifically Law 266/2025 Sb. (Critical Infrastructure Protection) and Law 264/2025 Sb. (transposing NIS2 Directive). It provides comprehensive capabilities for automated employee screening, continuous supplier vetting (including [beneficial owner](#beneficial-owner) analysis), real-time risk assessment with configurable thresholds, and automated compliance reporting. By integrating [OSINT](#osint-open-source-intelligence) for due diligence and leveraging continuous monitoring, `prismatic_cer` proactively safeguards CIOs against regulatory penalties and operational vulnerabilities through a robust, auditable, and intelligent risk management framework.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Critical Infrastructure Operators (CIOs) face escalating threats and complex regulatory landscapes that demand stringent security and resilience measures. Non-compliance can lead to severe financial penalties, reputational damage, and operational disruptions with national security implications. `prismatic_cer` addresses these challenges by integrating principles from regulatory science, risk management, and Open-Source Intelligence (OSINT):

-   **Critical Infrastructure Protection (CIP) & NIS2 Directive:** The module is directly driven by the imperative of CIP, a multi-sectoral approach to reducing vulnerabilities of national critical assets. It specifically operationalizes the requirements of the [NIS2 Directive](#nis2) (Network and Information Systems Security Directive), transposed into Czech law, which mandates robust cybersecurity and resilience measures for essential and important entities.
-   **Regulatory Compliance & Governance:** Focuses on the challenges of translating abstract legal frameworks into concrete, actionable, and continuously verifiable compliance processes. It employs automated systems to ensure ongoing adherence to regulations, moving beyond periodic audits to continuous governance and risk management.
-   **Third-Party Risk Management (TPRM) & Due Diligence:** Frames supplier vetting within the context of TPRM, a systematic approach to identifying, assessing, and mitigating risks associated with third-party relationships. Comprehensive due diligence, empowered by OSINT, is crucial for evaluating a supplier's financial health, legal standing, and beneficial ownership structures.
-   **OSINT for Due Diligence & Vetting:** Leverages [Open-Source Intelligence (OSINT)](#osint-open-source-intelligence) as a critical tool for conducting non-intrusive yet comprehensive due diligence. By systematically collecting and analyzing publicly available information (e.g., commercial registers, court records, insolvency data), it provides granular insights for employee screening and supplier vetting, adhering to the [Triple-Verification Protocol](#triple-verification-protocol).
-   **Continuous Monitoring & Anomaly Detection:** Advocates for a shift from static, point-in-time compliance checks to continuous, real-time monitoring. This involves leveraging data streams, [anomaly detection](#anomaly-detection) algorithms, and configurable thresholds to proactively identify deviations from compliance baselines or emerging risk indicators.

---

## Navigation

- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[benchmark/](./benchmark/)** - Performance benchmarks (API, load, memory)
- **[sales/](./sales/)** - Case study templates and sales materials
- **[Platform Root](../../README.md)** - Main documentation

---

## 2. Architecture & Design

`prismatic_cer` functions as a central compliance engine, integrating OSINT data, risk assessment logic, and reporting capabilities to ensure adherence to critical infrastructure regulations.

### 2.1 System Composition

```mermaid
graph TD
    subgraph External & Internal Data Sources
        A[Czech Commercial Registers (ARES, OR)] -- Data Feeds --> B{Data Ingest & Normalization};
        C[Czech Legal Registers (Justice.cz, InfoSoud)] -- Data Feeds --> B;
        D[Internal HR/Supplier Systems] -- Data Feeds --> B;
    end

    subgraph "Prismatic CER (prismatic_cer)"
        B -- Processes --> E[Screening & Vetting Module];
        E -- Conducts --> F[Beneficial Owner Analysis];
        E -- Uses --> G[Risk Assessment Engine];
        G -- Continuously Monitors --> H[Registry Change Detector];
        H -- Triggers --> I[Alerting & Event Management];
        G -- Feeds --> J[Compliance Reporting Generator];
        J -- Outputs --> K[CER/NIS2 Reports (PDF/API)];
    end

    subgraph Prismatic Platform Services
        B -- Leverages --> L[Prismatic OSINT Core];
        L -- Connects To --> M[Prismatic OSINT Sources];
        G -- Interacts With --> N[Prismatic Core (Utilities)];
        I -- Relies On --> O[Prismatic Web (Dashboard)];
        I -- Notifies Via --> P[Prismatic API (/api)];
        G -- Audited By --> Q[Prismatic Audit];
        G -- Guided By --> R[Prismatic AI Alignment Core];
        G -- Informed By --> S[Prismatic Compliance];
        G -- Assessed By --> T[Prismatic Perimeter];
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
    style Q fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **Employee Screening**: Comprehensive identity verification, criminal background checks, and [OSINT](#osint-open-source-intelligence) profiling to ensure personnel compliance with security requirements for CIOs.
-   **Supplier Vetting**: Automated and continuous analysis of third-party suppliers, including [beneficial owner](#beneficial-owner) analysis, financial health assessments, and legal status verification to mitigate supply chain risks.
-   **Risk Assessment Engine**: Real-time compliance tracking and risk scoring with configurable thresholds, providing a continuous quantitative and qualitative overview of regulatory adherence.
-   **Continuous Monitoring**: Detects changes in public registries (commercial, legal, insolvency) that may impact compliance status, triggering alerts and re-assessments.
-   **Compliance Reporting**: Generates automated, auditable CER/NIS2 compliant reports (e.g., PDF export) with full traceability to data sources and risk findings.
-   **API Access**: Provides a REST API for seamless integration with internal HR, procurement, and risk management systems.
-   **Multi-Source OSINT Integration**: Leverages 250+ [Czech Sources](#czech-republic-sources) for comprehensive data collection across various domains.

---

## 3. Platform Integration & Usage

`prismatic_cer` is critical for operationalizing regulatory adherence and proactive risk management for Critical Infrastructure Operators within the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: All CER compliance services (employee screening, supplier vetting, risk assessments, and report generation) are exposed via the `prismatic_api`, enabling programmatic access for internal systems (HR, Procurement) and external auditors.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on CER/NIS2 compliance frameworks, OSINT methodologies for due diligence, third-party risk management, and the practical application of `prismatic_cer`.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to define new screening rules, customize vetting parameters, and develop advanced risk assessment models, with real-time feedback on compliance impact.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for simulating compliance scenarios, stress-testing risk assessment models against diverse data sets, and validating the efficacy of continuous monitoring systems under various conditions.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_cer` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic OSINT Core (`prismatic_osint_core`)]**: This module is a direct consumer of `prismatic_osint_core`'s behaviors and infrastructure for OSINT collection and processing, enabling comprehensive due diligence.
-   **[Prismatic OSINT Sources (`prismatic_osint_sources`)]**: Provides the specific Czech registry adapters (ARES, Justice.cz, ČÚZK) that `prismatic_cer` utilizes for its data collection needs.
-   **[Prismatic Compliance (`prismatic_compliance`)]**: As a sibling module, `prismatic_cer` feeds its compliance findings and reports into `prismatic_compliance` for holistic regulatory oversight and policy enforcement.
-   **[Prismatic Perimeter (`prismatic_perimeter`)]**: Integrates with `prismatic_perimeter` for insights into the organization's attack surface, informing comprehensive risk assessments for suppliers and internal entities.
-   **[Prismatic Audit (`prismatic_audit`)]**: All screening, vetting, risk assessment decisions, and report generations are meticulously logged by `prismatic_audit`, providing an immutable and verifiable audit trail for regulatory scrutiny.
-   **[Prismatic Storage (`prismatic_storage`)]**: Extracted OSINT data, vetting results, and generated compliance reports are securely stored and managed by `prismatic_storage`, ensuring data integrity and long-term accessibility.
-   **[Prismatic Web (`prismatic_web`)]**: The main web interface provides dashboards for visualizing compliance status, risk levels, and generating on-demand compliance reports for stakeholders.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that automated compliance processes adhere to ethical guidelines and human values, monitoring for potential biases in risk assessment or screening algorithms.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors compliance-critical processes for safety violations, triggering alerts or interventions if potential risks to critical infrastructure are detected.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all compliance activities, ensuring accountability and traceability in automated vetting and risk assessment decisions.

### 3.1 Quick Start

#### Employee Screening

```elixir
{:ok, result} = PrismaticCer.screen_employee(%{
  name: "Jan Novak",
  birth_date: ~D[1985-03-15],
  position: "IT Administrator",
  access_level: :critical
})

# Example result structure:
# result.risk_level    # => :low
# result.compliant     # => true
# result.findings      # => [%{source: :isir, type: :insolvency, ...}]
```text

#### Supplier Vetting

```elixir
{:ok, result} = PrismaticCer.vet_supplier("12345678", # Supplier IČO
  depth: :comprehensive,
  include_subsidiaries: true
)

# Example result structure:
# result.risk_level        # => :medium
# result.compliant         # => true
# result.beneficial_owners # => [%{name: "...", share: 75.0}]
```text

#### Risk Assessment

```elixir
{:ok, assessment} = PrismaticCer.assess_risk("12345678", :supplier)

# Example assessment structure:
# assessment.score         # => 0.35
# assessment.level         # => :medium
# assessment.compliant     # => true
```text

#### Continuous Monitoring

```elixir
{:ok, monitor_id} = PrismaticCer.start_monitoring("12345678", # Supplier IČO
  alert_threshold: :medium,
  check_interval: 60, # Check every 60 seconds
  webhook_url: "https://example.com/webhooks/cer"
)
```text

#### Compliance Reports

```elixir
{:ok, report_path} = PrismaticCer.generate_report("12345678", :cer_annual,
  format: :pdf,
  period: {~D[2025-01-01], ~D[2025-12-31]}
)
# report_path => "/path/to/generated_report.pdf"
```text

---

## 4. Data Sources

`prismatic_cer` integrates with a variety of authoritative Czech data sources through [prismatic_osint_sources](#prismatic_osint_sources) to perform comprehensive due diligence:

| Source | Purpose |
|--------|---------|
| **ARES** | Administativní registr ekonomických subjektů (Business Registry), providing company information, ownership, and financial data. |
| **ISIR** | Insolvenční rejstřík (Insolvency Register), tracking insolvency proceedings. |
| **OR** | Obchodní rejstřík (Commercial Register), official company registration data. |
| **InfoSoud** | Justice Portal, providing access to court cases and legal proceedings. |
| **Exekuce** | Register of Enforcement Proceedings, tracking active enforcement actions against entities. |
| **ČÚZK** | Český úřad zeměměřický a katastrální (Czech Office for Surveying, Mapping and Cadastre), for property ownership data. |

---

## 5. Risk Levels

`prismatic_cer` categorizes risk into a hierarchical system with corresponding compliance statuses:

| Level | Score Range | Compliance Status |
|-------|-------------|-------------------|
| `:minimal` | 0.0-0.1 | Compliant |
| `:low` | 0.1-0.3 | Compliant |
| `:medium` | 0.3-0.5 | Compliant |
| `:high` | 0.5-0.7 | Non-Compliant (requires immediate action) |
| `:critical` | 0.7-1.0 | Non-Compliant (requires immediate action and potential halt) |

---

## 6. Testing

```bash
cd apps/prismatic_cer
mix test                    # Run all tests
mix test --cover            # Run tests with coverage report
```text

---

## 7. Configuration

```elixir
config :prismatic_cer,
  cache_ttl: :timer.hours(1),          # Time-to-live for cached OSINT data
  screening_timeout: 30_000,           # Timeout for comprehensive screening operations in ms
  default_check_interval: 60,          # Default interval for continuous monitoring in seconds
  risk_thresholds: %{                  # Configurable thresholds for risk levels
    low: 0.1,
    medium: 0.3,
    high: 0.5,
    critical: 0.7
  }
```

---

## 8. Dependencies

### Internal

-   **[Prismatic Core (`prismatic_core`)](#prismatic_core)**: Core platform utilities and types.
-   **[Prismatic OSINT Core (`prismatic_osint_core`)](#prismatic_osint_core)**: OSINT behaviors and infrastructure.
-   **[Prismatic OSINT Sources (`prismatic_osint_sources`)](#prismatic_osint_sources)**: Specific Czech registry adapters.
-   **[Prismatic Storage (`prismatic_storage`)](#prismatic_storage)**: Storage abstraction for data management.

### External

-   `req` - HTTP client for external API interactions.
-   `floki` - HTML parsing for web scraping.
-   `oban` - Background job processing for asynchronous tasks (e.g., report generation).
-   `chromic_pdf` - PDF generation for compliance reports.

---

## 9. References

-   [NIS2 Directive - European Union](https://digital-strategy.ec.europa.eu/en/policies/nis2-directive)
-   [Critical Infrastructure Protection - CISA](https://www.cisa.gov/critical-infrastructure-security-resilience)
-   [Third-Party Risk Management (TPRM) - NIST](https://csrc.nist.gov/publications/detail/sp/800-161/rev-1/final)
-   [Open-Source Intelligence (OSINT) - Wikipedia](https://en.wikipedia.org/wiki/Open-source_intelligence)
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

- [`prismatic_czech_courts`](../prismatic_czech_courts/README.md)
- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_osint_czech_legal`](../prismatic_osint_czech_legal/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_storage`](../prismatic_storage/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)

### Used By

Apps that depend on this one:

- [`prismatic_web`](../prismatic_web/README.md)

### Sibling Apps — OSINT Ecosystem

- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- `prismatic_cer` _(this app)_
- [`prismatic_czech_autocrawler`](../prismatic_czech_autocrawler/README.md)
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

- `Mix.Tasks.Cer.Audit`
- `Mix.Tasks.Cer.Benchmark`
- `Mix.Tasks.Cer.Demo`
- `Mix.Tasks.Cer.Demo.Playbook`
- `Mix.Tasks.Cer.List`
- `Mix.Tasks.Cer.Open`
- `Mix.Tasks.Cer.Report`
- `Mix.Tasks.Cer.Screen`
- `Mix.Tasks.Cer.Show`
- `Mix.Tasks.Cer.Upload`
- `Mix.Tasks.Cer.UploadReports`
- `Mix.Tasks.Cer.Vet`
- `PrismaticCer`
- `PrismaticCer.Application`
- `PrismaticCer.Benchmark.TelemetryReporter`
- `PrismaticCer.BeneficialOwnership`
- `PrismaticCer.Cache`
- `PrismaticCer.ComplianceConfig`
- `PrismaticCer.Demo`
- `PrismaticCer.Demo.Playbook`
- `PrismaticCer.DemoData`
- `PrismaticCer.Intelligence.EpistemicEngine`
- `PrismaticCer.Intelligence.EvidenceNode`
- `PrismaticCer.LegalForms`
- `PrismaticCer.MinimalVetting`
- `PrismaticCer.Monitoring`
- `PrismaticCer.Monitoring.AlertAggregator`
- `PrismaticCer.Monitoring.Health`
- `PrismaticCer.Monitoring.Jobs.RegistryCheckJob`
- `PrismaticCer.Monitoring.Jobs.RiskAssessmentJob`
- `PrismaticCer.Monitoring.RegistryPoller`
- `PrismaticCer.Monitoring.Supervisor`
- `PrismaticCer.Monitoring.WebhookDelivery`
- `PrismaticCer.Monitoring.Worker`
- `PrismaticCer.NomineeRisk`
- `PrismaticCer.OSINT.DigitalProfile`
- `PrismaticCer.OSINT.LegalEconomicRisk`
- `PrismaticCer.OSINT.SupplierRisk`
- `PrismaticCer.OSINT.TechnicalSecurity`
- `PrismaticCer.Repo`
- `PrismaticCer.Report`
- `PrismaticCer.ReportBuilder`
- `PrismaticCer.ReportBuilderMVP`
- `PrismaticCer.ReportUploader`
- `PrismaticCer.Reporting`
- `PrismaticCer.Reports`
- `PrismaticCer.Risk`
- `PrismaticCer.Risk.Calculator`
- `PrismaticCer.SalesPitch`
- `PrismaticCer.Sanctions`
- `PrismaticCer.SanctionsV2`
- `PrismaticCer.Schema.ScreeningResult`
- `PrismaticCer.Schema.VettingResult`
- `PrismaticCer.Screening`
- `PrismaticCer.Storage.GraphIntelligence`
- `PrismaticCer.Storage.SearchIntelligence`
- `PrismaticCer.TaxAuthority`
- `PrismaticCer.Telemetry`
- `PrismaticCer.UboIntelligence`
- `PrismaticCer.Vetting`
- `State`
<!-- /RDME:MODULE-INDEX -->
