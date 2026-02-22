# Prismatic CER Product Pipelines

**Version**: 1.0.0
**Classification**: ARCHER SUPREME Strategic Product Architecture
**Date**: 2025-12-08

---

## Executive Summary

This document defines the three revenue-generating product pipelines for the Prismatic CER platform, each leveraging 80-95% of existing infrastructure while delivering unique market value.

| Product | Target Market | Pricing | Implementation |
|---------|---------------|---------|----------------|
| **OSINT Deep Dossier** | Investigators, Law, Security | 2,500-15,000 CZK | 2-3 weeks |
| **Corporate DD** | PE/VC, M&A, Banks | 5,000-50,000 CZK | 1-2 weeks |
| **CER-lite HR** | HR, Recruitment | 250-1,500 CZK | 1 week |

---

## Pipeline Overview

```
                           PRISMATIC CER PRODUCT ARCHITECTURE
    ================================================================================

    +------------------+     +------------------+     +------------------+
    | OSINT DEEP       |     | CORPORATE DD     |     | CER-LITE HR      |
    | DOSSIER          |     |                  |     | SCREENING        |
    +------------------+     +------------------+     +------------------+
    | - Person/Email   |     | - Company ICO    |     | - Candidate      |
    | - Domain         |     | - Foreign Reg    |     | - Position       |
    | - Phone          |     | - Company Name   |     | - Access Level   |
    +------------------+     +------------------+     +------------------+
            |                        |                        |
            v                        v                        v
    +------------------------------------------------------------------+
    |                    SHARED INFRASTRUCTURE                          |
    +------------------------------------------------------------------+
    | +-------------+  +-------------+  +-------------+  +------------+ |
    | | Czech       |  | OSINT       |  | Risk        |  | PDF        | |
    | | Registries  |  | Adapters    |  | Calculator  |  | Generator  | |
    | +-------------+  +-------------+  +-------------+  +------------+ |
    | | - ARES      |  | - HIBP      |  | - Priority  |  | - ChromicPDF| |
    | | - ISIR      |  | - Digital   |  |   Floors    |  | - Templates| |
    | | - OR        |  |   Profile   |  | - Weighted  |  | - Czech    | |
    | | - Justice   |  | - Sanctions |  |   Scoring   |  |   Support  | |
    | | - Court     |  | - Social    |  | - LLM       |  | - Branding | |
    | | - Executors |  | - Dark Web  |  |   Analysis  |  |            | |
    | +-------------+  +-------------+  +-------------+  +------------+ |
    +------------------------------------------------------------------+
            |                        |                        |
            v                        v                        v
    +------------------+     +------------------+     +------------------+
    | PDF DOSSIER      |     | DD REPORT        |     | SCREENING REPORT |
    | 50-100 pages     |     | 30-80 pages      |     | 5-15 pages       |
    | Risk: 0-100      |     | DD Score: 0-100  |     | Risk Level       |
    +------------------+     +------------------+     +------------------+
```

---

## Pipeline Specifications

### 1. OSINT Deep Dossier (`pipeline_osint.md`)

**Purpose**: Comprehensive intelligence dossier on individuals/entities

**Flow**:
```
Input (Person/Email/Domain)
  -> Intake Validation
  -> Parallel OSINT Collection (16+ sources)
  -> Entity Linking & Fusion (KuzuDB graph)
  -> Risk Analysis (LLM-enhanced)
  -> Evidence Compilation
  -> PDF Dossier Generation
```

**Key Features**:
- 16+ OSINT data sources
- Breach exposure detection (HIBP)
- Dark web intelligence
- Social media mining
- Risk score 0-100 with reasoning chain
- Professional PDF dossier (50-100 pages)

**Infrastructure Leverage**: 80%

---

### 2. Corporate DD (`pipeline_dd.md`)

**Purpose**: Investment/supplier due diligence reports

**Flow**:
```
Input (ICO/Company Name/Foreign Reg)
  -> Company Resolution (ARES)
  -> Registry Mining (8 sources)
  -> Ownership Analysis (6-source verification)
  -> Compliance Screening (Sanctions/PEP/AML)
  -> Financial Health Analysis
  -> Legal Issues Analysis
  -> LLM Risk Synthesis
  -> DD Report Generation
```

**Key Features**:
- Multi-source beneficial ownership verification
- Cross-border structure analysis (EBR)
- Nominee risk detection
- Sanctions/PEP screening
- AML red flag detection
- DD Score 0-100
- Professional DD report (30-80 pages)

**Infrastructure Leverage**: 90%

---

### 3. CER-lite HR Screening (`pipeline_cer.md`)

**Purpose**: Automated background checks for hiring

**Flow**:
```
Input (Candidate + Position + Employer)
  -> Input Validation
  -> Employer Context Loading
  -> Criminal Record Check
  -> Insolvency Check (ISIR)
  -> Execution Check
  -> Digital Profile Screening
  -> Sanctions/PEP Check (if elevated/critical)
  -> Risk Assessment
  -> Recommendation Generation
  -> Screening Report
```

**Key Features**:
- Access-level-based screening depth
- CER compliance for critical infrastructure
- Breach exposure detection
- Clear hiring recommendations
- Batch processing support (500/hour)
- Compact screening report (5-15 pages)

**Infrastructure Leverage**: 85%

---

## Shared Infrastructure Components

### Czech Registry Adapters

| Module | Location | Purpose |
|--------|----------|---------|
| `Ares` | `PrismaticOsintSources.Adapters.Czech.Ares` | Company registration |
| `ISIR` | `PrismaticOsintSources.Adapters.Czech.ISIR` | Insolvency registry |
| `CommercialRegister` | `PrismaticOsintSources.Adapters.Czech.CommercialRegister` | OR extract |
| `Justice` | `PrismaticOsintSources.Adapters.Czech.Justice` | Ownership structure |
| `CourtCases` | `PrismaticOsintSources.Adapters.Czech.CourtCases` | Civil/criminal cases |
| `Executors` | `PrismaticOsintSources.Adapters.Czech.Executors` | Execution proceedings |
| `RejstrikFirem` | `PrismaticOsintSources.Adapters.Czech.RejstrikFirem` | Commercial aggregator |

### CER Modules

| Module | Location | Purpose |
|--------|----------|---------|
| `Screening` | `PrismaticCer.Screening` | Employee screening |
| `Vetting` | `PrismaticCer.Vetting` | Supplier vetting |
| `BeneficialOwnership` | `PrismaticCer.BeneficialOwnership` | 6-source ownership |
| `Sanctions` | `PrismaticCer.Sanctions` | EU/OFAC/UN screening |
| `TaxAuthority` | `PrismaticCer.TaxAuthority` | VAT/unreliable payer |
| `NomineeRisk` | `PrismaticCer.NomineeRisk` | Nominee detection |
| `Risk.Calculator` | `PrismaticCer.Risk.Calculator` | Risk scoring |
| `Reporting` | `PrismaticCer.Reporting` | PDF generation |

### OSINT Modules

| Module | Location | Purpose |
|--------|----------|---------|
| `DigitalProfile` | `PrismaticCer.OSINT.DigitalProfile` | Email/breach intel |
| `TechnicalSecurity` | `PrismaticCer.OSINT.TechnicalSecurity` | Security signals |
| `LegalEconomicRisk` | `PrismaticCer.OSINT.LegalEconomicRisk` | Legal risk |
| `EmailIntelligence` | `Prismatic.Agents.Osint.EmailIntelligence` | HIBP integration |

### Cross-Border

| Module | Location | Purpose |
|--------|----------|---------|
| `EBR` | `PrismaticOsintSources.Adapters.EU.EBR` | European Business Register |

---

## Risk Scoring Framework

### Universal Risk Score (0-100)

All three products use a consistent risk scoring framework:

```elixir
# Risk Level Mapping
0-19:   :minimal   # Green - No significant concerns
20-39:  :low       # Blue - Minor issues
40-59:  :medium    # Yellow - Moderate concerns
60-79:  :high      # Orange - Significant concerns
80-100: :critical  # Red - Major issues, deal breakers
```

### Priority Floor Pattern

Critical conditions override base scores:

```elixir
def apply_priority_floors(base_score, findings) do
  critical_floor = if has_critical_condition?(findings), do: 0.85, else: 0.0
  high_floor = if has_high_risk_condition?(findings), do: 0.65, else: 0.0

  max(base_score, max(critical_floor, high_floor))
end
```

### Weighted Category Scoring

```elixir
# Product-specific weights
@osint_weights %{
  legal_exposure: 0.25,
  financial_risk: 0.20,
  digital_exposure: 0.20,
  compliance_risk: 0.15,
  reputational_risk: 0.10,
  security_risk: 0.10
}

@dd_weights %{
  compliance: 0.25,
  financial: 0.25,
  legal: 0.20,
  ownership: 0.15,
  operational: 0.15
}

@hr_weights %{
  criminal: 0.30,
  insolvency: 0.20,
  execution: 0.15,
  osint: 0.15,
  sanctions: 0.15,
  other: 0.05
}
```

---

## Report Generation

### ChromicPDF Configuration

```elixir
@pdf_options [
  print_to_pdf: %{
    paperWidth: 8.27,      # A4
    paperHeight: 11.69,
    marginTop: 0.5,
    marginBottom: 0.5,
    marginLeft: 0.5,
    marginRight: 0.5,
    printBackground: true,
    preferCSSPageSize: false,
    scale: 1.0
  }
]
```

### Report Templates

| Product | Template | Pages |
|---------|----------|-------|
| OSINT Dossier | `dossier_person.html.eex` | 50-100 |
| Corporate DD | `dd_report.html.eex` | 30-80 |
| HR Screening | `screening_report.html.eex` | 5-15 |

### Branding Support

Templates support white-labeling:
- Company logo
- Color scheme
- Contact information
- Custom disclaimer

---

## Performance Targets

| Product | Basic | Standard | Comprehensive |
|---------|-------|----------|---------------|
| **OSINT Dossier** | <30s | <90s | <5min |
| **Corporate DD** | <30s | <90s | <5min |
| **HR Screening** | <15s | <30s | <60s |

### Throughput

| Product | Capacity | Notes |
|---------|----------|-------|
| OSINT Dossier | 100/hour | With LLM analysis |
| Corporate DD | 50/hour | Full registry mining |
| HR Screening | 500/hour | Batch processing |

---

## Implementation Roadmap

### Week 1: Foundation
- [ ] Create shared pipeline infrastructure
- [ ] Set up product module structure
- [ ] Implement common risk scoring

### Week 2: HR Screening (CER-lite)
- [ ] Input validation
- [ ] Check orchestration
- [ ] Risk assessment
- [ ] Report generation
- [ ] Batch processing

### Week 3: Corporate DD
- [ ] Company resolution
- [ ] Ownership analysis enhancement
- [ ] LLM synthesis
- [ ] Report generation

### Week 4: OSINT Dossier
- [ ] Entity fusion engine
- [ ] Evidence compilation
- [ ] Advanced LLM analysis
- [ ] Dossier templates

### Week 5: Polish & Launch
- [ ] API documentation
- [ ] White-label templates
- [ ] Performance optimization
- [ ] Production deployment

---

## File Structure

```
apps/prismatic_cer/
├── lib/prismatic_cer/
│   ├── products/
│   │   ├── osint_dossier/
│   │   │   ├── pipeline.ex
│   │   │   ├── intake_validator.ex
│   │   │   ├── data_collector.ex
│   │   │   ├── fusion_engine.ex
│   │   │   ├── risk_analyzer.ex
│   │   │   ├── evidence_compiler.ex
│   │   │   └── report_generator.ex
│   │   ├── corporate_dd/
│   │   │   ├── pipeline.ex
│   │   │   ├── company_resolver.ex
│   │   │   ├── registry_miner.ex
│   │   │   ├── ownership_analyzer.ex
│   │   │   ├── compliance_screener.ex
│   │   │   ├── financial_analyzer.ex
│   │   │   ├── legal_analyzer.ex
│   │   │   ├── risk_synthesizer.ex
│   │   │   └── report_generator.ex
│   │   └── cer_lite/
│   │       ├── pipeline.ex
│   │       ├── input_validator.ex
│   │       ├── employer_context.ex
│   │       ├── checks/
│   │       │   ├── criminal_check.ex
│   │       │   ├── insolvency_check.ex
│   │       │   ├── execution_check.ex
│   │       │   ├── digital_screening.ex
│   │       │   └── sanctions_check.ex
│   │       ├── risk_assessor.ex
│   │       └── report_generator.ex
│   └── shared/
│       ├── risk_framework.ex
│       ├── report_templates.ex
│       └── pdf_generator.ex
└── docs/
    └── pipelines/
        ├── README.md (this file)
        ├── pipeline_osint.md
        ├── pipeline_dd.md
        └── pipeline_cer.md
```

---

## Revenue Projections

### Conservative Estimates (Year 1)

| Product | Volume/Month | Avg Price | Monthly Revenue |
|---------|--------------|-----------|-----------------|
| OSINT Dossier | 50 | 7,500 CZK | 375,000 CZK |
| Corporate DD | 100 | 15,000 CZK | 1,500,000 CZK |
| HR Screening | 2,000 | 500 CZK | 1,000,000 CZK |
| **Total** | | | **2,875,000 CZK/month** |

**Annual Revenue Potential**: 34.5M CZK (~1.4M EUR)

---

**ARCHER SUPREME MISSION COMPLETE**

All three product pipeline definitions delivered with:
- Complete technical specifications
- Data flow diagrams
- Risk scoring algorithms
- Output format specifications
- Compliance considerations
- Performance targets
- Integration points with existing infrastructure
- Implementation timeline

**Total Infrastructure Reuse**: 85%+ across all products
**New Development Required**: 4-5 weeks for full implementation

---

*Document prepared by ARCHER SUPREME - Elite Tactical Commander*
*Mission: Product Pipeline Definitions (Day 3)*
*Status: COMPLETE*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
