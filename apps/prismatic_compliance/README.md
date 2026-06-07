# Aplikace prismatic_compliance — Automatizovaný compliance framework (Prismatic Compliance)

## 🇨🇿 Manažerské shrnutí

`prismatic_compliance` je **automatizovaný framework regulační compliance** Prismatic Platformy, který transformuje výsledky OSINT vyšetřování (z IR/PVM systému) na strukturovaná hodnocení proti reálným regulačním rámcům — především **NIS2** (evropská kybernetická směrnice o bezpečnosti sítí a informací) a **ZKB** (česká povinná due diligence pro finanční služby, regulované entity a kritickou infrastrukturu, vč. AML/KYC podle zákona č. 253/2008 Sb.). Místo manuálních checklistů a tabulek se dodržování pravidel **kontinuálně vyhodnocuje proti aktuálním důkazům**: každé zjištění (analýza rizik, KYC výsledek, sanction screening) je důkaz se skóre důvěry, který se programaticky páruje s deklarativně definovanou kontrolou.

Architektura je úmyslně **read-only vůči existujícím systémům** (přes behaviour `IRContext`) — žádné modifikace zdrojových dat, jen čisté čtení a normalizace do struktury `Evidence`. Pravidla jsou data, nikoli kód: rámec NIS2 obsahuje 13 požadavků s 18 kontrolami, ZKB pokrývá ICO/ARES, identifikaci skutečného majitele (UBO), sankční seznamy, PEP a adverse media. Skóre compliance (`:compliant ≥ 0.9`, `:partial 0.3-0.9`, `:non_compliant < 0.3`, `:not_assessed`) se vypočítává agregací důkazů s konfigurovatelným prahem důvěry.

Modul vytváří „digitální dvojče compliance pozice" organizace — auditní stopa od surového důkazu přes kontrolu ke konečnému reportu (PDF/JSON/API), kterou ocení regulátor i interní governance. Fáze 2D přidala **stavové GenServery** pro životní cyklus assessmentů, registr rizik a incident management se vzájemnou křížovou vazbou (incident → riziko → compliance hodnocení). Pro české kritické subjekty (CER) je `prismatic_compliance` přímou cestou od OSINT vyšetřování k podepsanému compliance výstupu.

---

## Original English content

# Prismatic Compliance (`prismatic_compliance`) - Automated Regulatory Compliance Framework

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-compliance-blue.svg)]()

## Abstract

`prismatic_compliance` is an automated, declarative compliance assessment and reporting framework within the Prismatic Platform. It provides comprehensive capabilities for mapping Open-Source Intelligence (OSINT) investigation results (from IR/PVM systems) to complex regulatory frameworks such as NIS2 (EU Cybersecurity Directive) and ZKB (Czech Business Due Diligence). By leveraging declarative controls, evidence-based reasoning with confidence scoring, and automated report generation, this module is crucial for achieving continuous regulatory adherence, identifying compliance gaps proactively, and ensuring auditable governance for critical infrastructure operators and businesses operating in regulated domains.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

Navigating and adhering to an increasingly complex web of national and international regulations is a significant burden for organizations, particularly in critical sectors. Manually mapping real-world evidence to compliance controls is a time-consuming, error-prone, and inconsistent process. `prismatic_compliance` addresses these challenges by integrating principles from regulatory science, knowledge representation, and AI-driven governance:

-   **Regulatory Compliance Automation:** This module operationalizes the automation of compliance processes, moving beyond manual checklists to continuous, evidence-based assessment. It aims to reduce the human effort involved, increase consistency, and provide real-time visibility into an organization's compliance posture.
-   **Knowledge Representation for Compliance Controls:** Translates abstract regulatory requirements into formal, declarative control specifications. Compliance rules are represented as structured data (e.g., `Framework`, `Requirement`, `Control` schemas) that can be algorithmically evaluated against extracted evidence, enabling transparent and auditable reasoning.
-   **Evidence-Based Reasoning & Confidence Scoring:** Compliance assessment is inherently an epistemic process, relying on evidence to establish adherence. `prismatic_compliance` employs evidence-based reasoning, where extracted evidence (e.g., OSINT findings, internal audit results) is matched against controls with associated confidence scores, reflecting the certainty of the assessment. This addresses the challenge of assessing compliance based on potentially uncertain or incomplete information.
-   **Digital Twin for Compliance (Conceptual):** The continuous assessment of real-world evidence against a formal model of compliance controls conceptually creates a form of "digital twin" for an organization's compliance posture. This allows for simulating compliance scenarios, predicting future compliance risks, and optimizing resource allocation for remediation.
-   **Traceability & Auditability:** A core design principle is to ensure end-to-end traceability from raw evidence items (e.g., OSINT findings) through the control matching process to the final compliance report. This auditable chain is critical for regulatory scrutiny, internal governance, and demonstrating accountability.
-   **AI for Compliance (AI-GRC):** `prismatic_compliance` operates within the broader field of AI-driven Governance, Risk, and Compliance (GRC), leveraging AI to automate traditionally manual and labor-intensive processes. This improves efficiency, consistency, and the ability to handle large volumes of data for compliance assessments.

---

## 2. Architecture & Design

`prismatic_compliance` functions as a central, automated framework for continuous compliance assessment, integrating investigation results with regulatory controls and generating auditable reports.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Evidence Sources
        A[IR/PVM Investigation Results (OSINT)] -- Provides --> B{Evidence Extractor};
        C[Internal Audit Data (prismatic_audit)] -- Provides --> B;
        D[Platform Telemetry (prismatic_core)] -- Provides --> B;
        E[External Risk Data (prismatic_perimeter)] -- Provides --> B;
    end

    subgraph "Prismatic Compliance (prismatic_compliance)"
        B -- Normalizes --> F[Evidence Store];
        F -- Matched Against --> G[Frameworks & Controls Repository];
        G -- Rules Defined As --> H[Declarative Controls (NIS2, ZKB)];
        F & G -- Processed By --> I[Control Matcher & Assessment Engine];
        I -- Generates --> J[Findings & Assessment Results];
        J -- Aggregates --> K[Compliance Reporting Generator];
        K -- Outputs --> L[Compliance Reports (PDF, API)];
    end

    subgraph Prismatic Platform Services
        I -- Leverages --> M[Prismatic API (/api)];
        L -- Visualized In --> N[Prismatic Web (Dashboard)];
        I -- Audited By --> O[Prismatic Audit];
        I -- Guided By --> P[Prismatic AI Alignment Core];
        I -- Monitored By --> Q[App AI Transparency];
        I -- Informed By --> R[App AI Metacognitive];
        I -- Relies On --> S[Prismatic Core];
        I -- Used By --> T[Prismatic CER];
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
```elixir

### 2.2 Key Features

-   **Read-only Integration**: Designed for non-invasive integration with external systems like IR/PVM, ensuring no modifications to existing data sources.
-   **Declarative Controls**: Defines compliance rules and requirements as structured data (JSON/YAML), allowing for dynamic updates and extension without code changes.
-   **Extensible Frameworks**: Supports easy addition of new compliance frameworks (e.g., ISO27001, GDPR) through a modular architecture.
-   **Evidence-Based Evaluation**: Matches extracted evidence against declarative controls to determine compliance status, utilizing confidence scoring for robust assessment.
-   **Comprehensive Reporting**: Generates auditable reports with compliance status, identified gaps, and recommendations, supporting various output formats (PDF, JSON, API).
-   **Czech Compliance Focus**: Native support and pre-built frameworks for Czech regulations like NIS2 transposition and ZKB (Czech Business Due Diligence).
-   **Rich Telemetry**: Built-in observability for production monitoring of assessment performance and compliance trends.

---

## 3. Platform Integration & Usage

`prismatic_compliance` is a cornerstone for integrated Governance, Risk, and Compliance (GRC) within the Prismatic Platform, providing automated oversight of regulatory adherence.

-   **[Prismatic API (`/api`)]**: Compliance status, findings, and reports are exposed via the `prismatic_api`, enabling programmatic access for internal systems, external auditors, and integration with broader GRC platforms.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on regulatory frameworks (NIS2, ZKB), AI-driven GRC, compliance automation best practices, and the practical application of `prismatic_compliance`.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to define new compliance frameworks, create custom controls, and develop evidence matchers, integrating these into the automated assessment pipeline.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for simulating compliance scenarios, stress-testing evidence matching algorithms against diverse data sets, and validating reporting accuracy under various conditions.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_compliance` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Auth (`prismatic_auth`)]**: Integrates with `prismatic_auth` to provide role-based access to sensitive compliance reports and to track the originator of compliance-related actions.
-   **[Prismatic OSINT Core (`prismatic_osint_core`)]**: Leverages `prismatic_osint_core`'s behaviors and infrastructure for OSINT evidence generation, crucial for due diligence in supplier vetting and employee screening.
-   **[Prismatic OSINT Sources (`prismatic_osint_sources`)]**: Utilizes specific data sources for evidence, providing direct access to official Czech registries (e.g., ARES, Justice.cz) for compliance assessment.
-   **[Prismatic CER (`prismatic_cer`)]**: `prismatic_compliance` works in tandem with `prismatic_cer`, feeding its overarching compliance insights and reports for critical infrastructure operators.
-   **[Prismatic Audit (`prismatic_audit`)]**: All compliance assessment activities, findings, and report generations are meticulously logged by `prismatic_audit`, providing an immutable and verifiable audit trail for regulatory scrutiny.
-   **[Prismatic Storage (`prismatic_storage`)]**: Extracted OSINT data, assessment results, and generated compliance reports are securely stored and managed by `prismatic_storage`, ensuring data integrity and long-term accessibility.
-   **[Prismatic Web (`prismatic_web`)]**: The main web interface provides dashboards for visualizing compliance status, risk levels, and generating on-demand compliance reports for stakeholders and auditors.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that automated compliance processes adhere to ethical guidelines and human values, monitoring for potential biases in assessment algorithms or reporting.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for all compliance assessment decisions and evidence provenance, ensuring accountability and traceability in automated governance.

### 3.1 Quick Start

#### Basic Usage

```elixir
# Evaluate an investigation against NIS2 framework
{:ok, result} = PrismaticCompliance.evaluate_framework("inv-123", :nis2)

# Check compliance score
result.summary.compliance_score
#=> 0.72

# View non-compliant findings
result.assessment.findings
|> Enum.filter(&(&1.status == :non_compliant))
|> Enum.map(& &1.requirement_id)
#=> ["NIS2-RM-001", "NIS2-SC-001"]
```elixir

#### Full Evaluation Workflow

```elixir
# 1. Evaluate framework with a custom confidence threshold
{:ok, evaluation} = PrismaticCompliance.evaluate_framework(
  "investigation-12345",
  :nis2,
  confidence_threshold: 0.75
)

# 2. Get summary statistics
summary = evaluation.summary
IO.puts("Compliance Score: #{summary.compliance_score * 100}%")
IO.puts("Compliant: #{summary.compliant}/#{summary.total_requirements}")
IO.puts("Non-compliant: #{summary.non_compliant}")

# 3. List specific findings (e.g., critical and non-compliant)
{:ok, critical_findings} = PrismaticCompliance.list_findings(
  "investigation-12345",
  :nis2,
  status: :non_compliant,
  priority: :critical
)

# 4. Get details for a specific control result
{:ok, control_result} = PrismaticCompliance.get_control_result(
  "investigation-12345",
  :nis2,
  "NIS2-RM-001-C1"
)

IO.puts("Control Status: #{control_result.status}")
IO.puts("Confidence: #{control_result.confidence}")
IO.puts("Gaps: #{inspect(control_result.gaps)}")
```text

#### Working with ZKB (Czech Due Diligence)

```elixir
# Evaluate Czech business compliance (e.g., for an IČO)
{:ok, zkb_result} = PrismaticCompliance.evaluate_framework("ico-12345678", :zkb)

# Check specific control results, e.g., beneficial ownership compliance
{:ok, bo_result} = PrismaticCompliance.get_control_result(
  "ico-12345678",
  :zkb,
  "ZKB-BO-001-C1"
)

# Check sanctions screening compliance
{:ok, sanctions_result} = PrismaticCompliance.get_control_result(
  "ico-12345678",
  :zkb,
  "ZKB-SAN-001-C1"
)
```text

---

## 4. Core Concepts

### 4.1 Architecture

```mermaid
graph TD
    subgraph Evidence Layer
        A[Investigation Results (IR/PVM)] --> B{Evidence Extractor};
        C[Internal Audit Data] --> B;
    end

    subgraph "Prismatic Compliance (prismatic_compliance)"
        B -- Normalizes --> D[Evidence Store];
        D -- Matches --> E[Control Matcher];
        E -- Evaluates Against --> F[Frameworks Repository];
        F -- Contains --> G[Declarative Controls];
        E -- Generates --> H[Assessment Engine];
        H -- Produces --> I[Findings & Recommendations];
        I -- Aggregates --> J[Report Generator];
        J -- Outputs --> K[Compliance Reports];
    end

    subgraph Output Layer
        K --> L[Compliance Dashboard (prismatic_web)];
        K --> M[Prismatic API (/api)];
        I --> N[Audit Trail (prismatic_audit)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke-width:2px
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
```text

### 4.2 Data Flow

1.  **IRContext** (or similar evidence source) fetches investigation results or internal data.
2.  **EvidenceExtractor** normalizes raw data into structured `Evidence` structs.
3.  **ControlMatcher** evaluates the `Evidence` against controls defined in the `Frameworks Repository`.
4.  **Assessment Engine** aggregates findings and calculates the overall compliance status and score.
5.  **ReportGenerator** produces human-readable and machine-readable compliance reports.

### 4.3 Key Schemas

#### Framework

Represents a compliance framework (e.g., NIS2, ZKB) with its metadata and a list of requirements:

```elixir
%Framework{
  id: :nis2,
  name: "NIS2 Directive",
  version: "2.0.0",
  authority: "European Union",
  effective_date: ~D[2024-10-17],
  requirements: [%Requirement{}, ...] # List of compliance requirements
}
```text

#### Requirement

A single compliance requirement within a framework:

```elixir
%Requirement{
  id: "NIS2-RM-001",
  name: "Risk Analysis and Information System Security",
  category: "Risk Management",
  priority: :critical,
  controls: [%Control{}, ...], # List of controls to satisfy this requirement
  references: ["Article 21(2)(a)"] # Legal/regulatory references
}
```text

#### Control

A declarative assessment rule against which evidence is matched:

```elixir
%Control{
  id: "NIS2-RM-001-C1",
  name: "Risk Assessment Evidence",
  evidence_types: [:analysis, :risk_score], # Expected types of evidence
  evidence_matchers: [
    %{field: "artifact_type", value: :analysis}, # Match evidence artifact type
    %{field: "data.risk_level", exists: true} # Check if risk level data exists
  ],
  weight: 1.0, # Importance of this control
  automation_level: :fully_automated # Level of automation in assessment
}
```text

#### Evidence

Normalized data extracted from investigation results or internal systems:

```elixir
%Evidence{
  id: "ev-001",
  source_id: "ir-result-123", # ID of the original source document/result
  evidence_type: :analysis,    # Type of evidence (e.g., :osint_data, :analysis, :risk_score)
  data: %{risk_level: :medium, risk_score: 0.55}, # Structured evidence payload
  confidence: 0.87,             # Confidence score of the evidence
  agent_id: "risk-intelligence-commander", # Agent that provided the evidence
  timestamp: ~U[2025-01-15 10:30:00Z]
}
```text

#### Finding

The result of a compliance assessment against a single control or requirement:

```elixir
%Finding{
  id: "find-001",
  requirement_id: "NIS2-RM-001",
  status: :partial,  # :compliant | :partial | :non_compliant | :not_assessed
  confidence: 0.75, # Overall confidence in the finding
  supporting_evidence: [%Evidence{}, ...], # List of evidence items that support this finding
  gaps: ["Missing documented risk assessment procedure"], # Identified gaps
  recommendations: ["Implement formal risk assessment process"] # Recommendations for remediation
}
```text

### 4.4 Compliance Status Values

`prismatic_compliance` categorizes the compliance status of controls and requirements:

| Status | Score Range (Internal) | Description |
|--------|------------------------|-------------|
| `:compliant` | >= 0.9 | All required controls satisfied with sufficient evidence confidence. |
| `:partial` | 0.3 - 0.9 | Some controls satisfied, or evidence confidence is moderate. |
| `:non_compliant` | < 0.3 | Controls not satisfied, or critical gaps in evidence. |
| `:not_assessed` | N/A | Insufficient or no evidence available to make an assessment. |

---

## 5. Supported Frameworks

`prismatic_compliance` provides pre-built support for key regulatory frameworks, with an extensible architecture for adding more.

### 5.1 NIS2 Directive (`:nis2`)

The EU Network and Information Security Directive 2 (Directive (EU) 2022/2555), transposed into national law, sets stringent cybersecurity and resilience requirements for essential and important entities across the European Union.

**Scope**: Essential and important entities in the EU across various sectors (e.g., energy, transport, health, digital infrastructure).

**Categories**: Includes requirements spanning Risk Management, Incident Handling, Business Continuity, Supply Chain Security, Network Security, Vulnerability Management, Security Assessment, Cryptography, Access Control, Asset Management, Incident Reporting, Governance, and Awareness Training.

**Key Requirements**: Implements 13 high-level requirements with 18 underlying controls.

### 5.2 ZKB Czech Due Diligence (`:zkb`)

Comprehensive set of Czech business compliance requirements, primarily for Anti-Money Laundering (AML) and Know Your Customer (KYC) regulations.

**Scope**: Financial services, business services, and other regulated entities in the Czech Republic.

**Categories**: Business Identity (ICO, ARES, Justice Registry), [Beneficial Ownership](#beneficial-owner) (UBO identification), AML/KYC (Sanctions, PEP, Adverse Media), Risk Assessment, and Ongoing Monitoring.

**Legal References**: Czech AML Act (Act No. 253/2008 Coll.), EU AML Directives (AMLD4, AMLD5, AMLD6).

---

## 6. API Reference

### 6.1 High-Level Evaluation API

#### `evaluate_framework/3`

Evaluates a target (e.g., investigation ID, ICO) against a specified compliance framework.

```elixir
@spec evaluate_framework(target, framework_id, opts) ::
        {:ok, evaluation_result} | {:error, term}

# Options:
# - :confidence_threshold - Minimum evidence confidence for a control to be considered met (default: 0.7)
# - :include_partial - Include partially satisfied controls in reports (default: true)
# - :ir_context - Custom IRContext module to fetch investigation results
# - :timeout - Evaluation timeout in milliseconds (default: 30_000)

{:ok, result} = PrismaticCompliance.evaluate_framework("inv-123", :nis2)
```text

#### `list_findings/3`

Lists specific compliance findings for a target and framework, with filtering options.

```elixir
@spec list_findings(target, framework_id, opts) ::
        {:ok, [Finding.t()]} | {:error, term}

# Options:
# - :status - Filter by compliance status (:compliant, :partial, :non_compliant, :not_assessed)
# - :category - Filter by requirement category (e.g., "Risk Management")
# - :priority - Filter by requirement priority (:critical, :high, :medium, :low)

{:ok, findings} = PrismaticCompliance.list_findings("inv-123", :nis2,
  status: :non_compliant,
  category: "Risk Management"
)
```text

#### `get_control_result/4`

Retrieves the assessment result for a specific control within a framework.

```elixir
@spec get_control_result(target, framework_id, control_id, opts) ::
        {:ok, control_result} | {:error, term}

{:ok, result} = PrismaticCompliance.get_control_result(
  "inv-123",
  :nis2,
  "NIS2-RM-001-C1"
)
```text

### 6.2 Core Assessment API

#### `assess/3`

Directly assesses normalized IR results against a framework, bypassing IRContext fetch.

```elixir
@spec assess(ir_results, framework_id, opts) ::
        {:ok, Assessment.t()} | {:error, term}

{:ok, assessment} = PrismaticCompliance.assess(ir_results, :nis2,
  confidence_threshold: 0.85
)
```text

#### `summarize/1`

Generates a summary of an `Assessment` result.

```elixir
@spec summarize(Assessment.t()) :: map()

summary = PrismaticCompliance.summarize(assessment)
# => %{
#   framework: :nis2,
#   total_requirements: 13,
#   compliant: 8,
#   non_compliant: 2,
#   partial: 2,
#   not_assessed: 1,
#   compliance_score: 0.72
# }
```text

### 6.3 Framework Management API

```elixir
# List all available compliance frameworks
PrismaticCompliance.list_frameworks()
#=> [:nis2, :zkb, :iso27001, ...]

# Load a specific framework definition
{:ok, framework} = PrismaticCompliance.load_framework(:nis2)

# Find a specific requirement within a framework
{:ok, req} = PrismaticCompliance.Schema.Framework.find_requirement(
  framework,
  "NIS2-RM-001"
)
```text

---

## 7. Configuration

### 7.1 Application Configuration

```elixir
# config/config.exs
config :prismatic_compliance,
  # Default IR context implementation (abstracts external data sources)
  ir_context: PrismaticCompliance.Behaviours.IRContext.Default,

  # Default framework for operations if not explicitly specified
  default_framework: :nis2,

  # Minimum evidence confidence threshold for a control to be considered met
  evidence_confidence_threshold: 0.7,

  # Thresholds for classifying compliance status
  partial_threshold: 0.3,   # Score below which a control is :non_compliant
  compliant_threshold: 0.9  # Score above which a control is :compliant
```text

### 7.2 Environment-Specific Configuration

```elixir
# config/dev.exs - Example for development environment
config :prismatic_compliance,
  ir_context: PrismaticCompliance.Behaviours.IRContext.Mock, # Use mock for testing
  evidence_confidence_threshold: 0.5 # More lenient in dev

# config/prod.exs - Example for production environment
config :prismatic_compliance,
  ir_context: PrismaticCompliance.Behaviours.IRContext.Default,
  evidence_confidence_threshold: 0.8 # Stricter in production
```elixir

### 7.3 Runtime Configuration

Settings can be dynamically overridden at runtime for specific evaluations:

```elixir
{:ok, result} = PrismaticCompliance.evaluate_framework(
  "inv-123",
  :nis2,
  ir_context: MyApp.CustomIRContext, # Use a custom IRContext for this evaluation
  confidence_threshold: 0.9          # Override default confidence threshold
)
```text

---

## 8. Integration with IR/PVM

`prismatic_compliance` integrates seamlessly with IR/PVM (Intermediate Representation/Process Virtual Machine) investigation results via the `IRContext` behavior, providing an abstract interface for fetching investigation data.

### 8.1 IRContext Behaviour

The `IRContext` behavior defines the contract for any module that wishes to provide investigation results to `prismatic_compliance`:

```elixir
@callback fetch_investigation_results(investigation_id) ::
            {:ok, [ir_result]} | {:error, error}
@callback fetch_case(case_id) :: {:ok, case_data} | {:error, error}
@callback fetch_run(run_id) :: {:ok, run_data} | {:error, error}
@callback fetch_results_by_type(investigation_id, type) ::
            {:ok, [ir_result]} | {:error, error}
@callback fetch_results_by_agent(investigation_id, agent_id) ::
            {:ok, [ir_result]} | {:error, error}
@callback list_investigations(opts) ::
            {:ok, [investigation_id]} | {:error, error}
```text

### 8.2 Expected IR Result Structure

Investigation results from IR/PVM are expected to conform to a structured format for `prismatic_compliance` to extract evidence:

```elixir
%{
  agent_id: "email-intelligence-specialist", # Agent that generated the artifact
  artifact_type: :osint_data,  # Type of artifact (:osint_data, :analysis, :risk_score, :verification)
  data: %{
    # Agent-specific structured data (e.g., breaches: [...], reputation: %{score: 0.8})
    breaches: [...],
    reputation: %{score: 0.8}
  },
  confidence: 0.87,             # Confidence score of the artifact
  timestamp: ~U[2025-01-15 10:30:00Z] # Timestamp of artifact generation
}
```text

### 8.3 Implementing Custom IRContext

Organizations can implement their own `IRContext` modules to integrate with custom investigation or data sources:

```elixir
defmodule MyApp.CustomIRContext do
  @behaviour PrismaticCompliance.Behaviours.IRContext

  @impl true
  def fetch_investigation_results(investigation_id) do
    # Logic to fetch results from custom source
    case MyApp.Investigations.get_results(investigation_id) do
      nil -> {:error, :not_found}
      results -> {:ok, normalize_results(results)}
    end
  end

  # Implement other callbacks as required...

  defp normalize_results(results) do
    Enum.map(results, fn result ->
      %{
        agent_id: result.agent_name,
        artifact_type: result.type,
        data: result.payload,
        confidence: result.score,
        timestamp: result.created_at
      }
    end)
  end
end
```text

---

## 9. Extending the Framework

`prismatic_compliance` is designed for extensibility, allowing organizations to easily add new compliance frameworks and custom controls.

### 9.1 Adding a New Compliance Framework

A new compliance framework can be added by creating a module that returns a `Framework` schema definition.

**Quick Overview**:

1.  Create a framework module (e.g., `lib/prismatic_compliance/frameworks/iso27001.ex`):

```elixir
defmodule PrismaticCompliance.Frameworks.ISO27001 do
  alias PrismaticCompliance.Schema.{Framework, Requirement, Control}

  @spec definition() :: Framework.t()
  def definition do
    Framework.new(
      id: :iso27001,
      name: "ISO/IEC 27001:2022",
      version: "2022",
      description: "Information security management systems",
      authority: "ISO",
      effective_date: ~D[2022-10-25],
      requirements: requirements() # List of requirements
    )
  end

  defp requirements do
    [
      access_control_requirement(),
      cryptography_requirement(),
      # ... more requirements
    ]
  end

  defp access_control_requirement do
    Requirement.new(
      id: "ISO27001-A5",
      name: "Access Control",
      category: "A.5 Organizational Controls",
      priority: :high,
      controls: [
        Control.new(
          id: "ISO27001-A5-C1",
          name: "Access Control Policy",
          evidence_types: [:documentation, :analysis],
          evidence_matchers: [
            %{field: "data.access_control", exists: true}
          ]
        )
      ]
    )
  end
end
```elixir

2.  Register the new framework in `PrismaticCompliance.Frameworks.load/1` and `PrismaticCompliance.Frameworks.list_all/0`.

3.  Add comprehensive tests for the new framework.

### 9.2 Adding Custom Controls

Custom controls can be defined declaratively using a rich set of evidence matchers:

```elixir
Control.new(
  id: "CUSTOM-001-C1",
  name: "Custom Control",
  description: "Example custom control",
  evidence_types: [:osint_data, :analysis],
  evidence_matchers: [
    # Field exists check
    %{field: "data.custom_field", exists: true},

    # Exact value match
    %{field: "status", value: :verified},

    # Numeric range check
    %{field: "confidence", min: 0.8},
    %{field: "risk_score", max: 0.3},

    # String contains check
    %{field: "agent_id", contains: "risk"},

    # Value in list check
    %{field: "type", in: [:a, :b, :c]}
  ],
  weight: 1.0, # Importance of this control in overall assessment
  automation_level: :fully_automated # Level of automation in assessment
)
```text

---

## 10. Testing

```bash
cd apps/prismatic_compliance
mix test                    # Run all tests
mix test --cover            # Run tests with coverage report
```text

---

## 11. Production Deployment

### 11.1 Health Checks

```elixir
# Verify framework availability
case PrismaticCompliance.load_framework(:nis2) do
  {:ok, _} -> :ok
  {:error, reason} -> {:error, "Framework unavailable: #{reason}"}
end

# Verify IR context connectivity
ir_context = Application.get_env(:prismatic_compliance, :ir_context)
case ir_context.list_investigations(limit: 1) do
  {:ok, _} -> :ok
  {:error, reason} -> {:error, "IR context unavailable: #{reason}"}
end
```text

### 11.2 Telemetry Integration

`prismatic_compliance` emits comprehensive telemetry events for observability:

```elixir
# Attach a handler for compliance metrics (e.g., in application startup)
:telemetry.attach_many(
  "compliance-metrics",
  PrismaticCompliance.Telemetry.events(),
  &MyApp.TelemetryHandler.handle_event/4,
  %{}
)
```text

Emitted events include:
-   `[:compliance, :framework, :evaluated]` - Framework evaluation completed.
-   `[:compliance, :control, :evaluated]` - Individual control evaluation completed.
-   `[:compliance, :api, :called]` - High-level API function called.

### 11.3 Performance Considerations

-   **Evidence caching**: Cache frequently-used investigation results to reduce processing time.
-   **Parallel evaluation**: Controls are evaluated concurrently for performance.
-   **Confidence filtering**: Higher confidence thresholds can reduce processing for less reliable evidence.
-   **Framework caching**: Framework definitions are cached in a Registry for fast access.

---

## 12. Troubleshooting

### 12.1 Common Issues

#### "Unknown framework 'xxx'"

**Cause**: Requested framework is not registered or incorrectly referenced.

**Solution**: Check available frameworks with `PrismaticCompliance.list_frameworks/0` and verify configuration.

#### "IR/PVM fetch failed"

**Cause**: `IRContext` cannot retrieve investigation results from the underlying IR/PVM system.

**Solutions**:
1.  Verify the investigation ID exists.
2.  Check IRContext configuration.
3.  Ensure IR/PVM service is accessible and operational.

#### Low compliance scores despite available evidence

**Causes**:
1.  Evidence confidence is below the configured `confidence_threshold`.
2.  Evidence types do not match the controls' `evidence_types`.
3.  Evidence matchers are not correctly configured.

**Debug**:
```elixir
# Check evidence extraction for correct data
{:ok, evidence} = PrismaticCompliance.Mapping.EvidenceExtractor.extract(
  ir_results,
  include_low_confidence: true
)
IO.inspect(evidence, label: "Extracted Evidence")

# Check control matching details
details = PrismaticCompliance.Mapping.ControlMatcher.match_details(
  requirement, # Specific requirement to debug
  evidence
)
IO.inspect(details, label: "Match Details")
```

---

## 13. References

-   [NIS2 Directive - European Union](https://digital-strategy.ec.europa.eu/en/policies/nis2-directive)
-   [Regulatory Compliance Automation - Gartner](https://www.gartner.com/en/disciplines/legal-compliance-risk/regulatory-compliance-automation) (placeholder, link may vary)
-   [Third-Party Risk Management (TPRM) - NIST](https://csrc.nist.gov/publications/detail/sp/800-161/rev-1/final)
-   [Knowledge Representation in AI - Stanford Encyclopedia of Philosophy](https://plato.stanford.edu/entries/knowledge-representation-ai/)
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

- [`prismatic`](../prismatic/README.md)
- [`prismatic_ir_pvm`](../prismatic_ir_pvm/README.md)

### Used By

Apps that depend on this one:

- [`ai_compliance_audit`](../ai_compliance_audit/README.md)
- [`prismatic_perimeter`](../prismatic_perimeter/README.md)
- [`prismatic_perimeter_web`](../prismatic_perimeter_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `ApplicationAdapter`
- `ComplianceAssessment`
- `ComplianceFinding`
- `ControlEvaluationError`
- `CrossModuleLink`
- `DefaultAdapters`
- `HealthAdapter`
- `IRContextAdapter`
- `IRContextError`
- `Incident`
- `IncidentAction`
- `IncidentSeverity`
- `IncidentState`
- `InvalidTargetError`
- `MonitoringInsight`
- `MonitoringWorkflow`
- `PrismaticCompliance`
- `PrismaticCompliance.Application`
- `PrismaticCompliance.Assessment`
- `PrismaticCompliance.Behaviours.IRContext`
- `PrismaticCompliance.Behaviours.IRContext.Default`
- `PrismaticCompliance.Behaviours.IRContext.Mock`
- `PrismaticCompliance.ComplianceContext`
- `PrismaticCompliance.Controls.AssetInventory`
- `PrismaticCompliance.Controls.ContinuousMonitoring`
- `PrismaticCompliance.Controls.ControlBehaviour`
- `PrismaticCompliance.Controls.IncidentReporting`
- `PrismaticCompliance.Controls.LogManagement`
- `PrismaticCompliance.Controls.NetworkSecurity`
- `PrismaticCompliance.Engine.ControlEvaluator`
- `PrismaticCompliance.Errors`
- `PrismaticCompliance.Frameworks.NIS2`
- `PrismaticCompliance.Frameworks.ZKB`
- `PrismaticCompliance.Frameworks.ZKB264_2025`
- `PrismaticCompliance.IRContext`
- `PrismaticCompliance.IRContext.InMemoryImplementation`
- `PrismaticCompliance.IRContext.RealImplementation`
- `PrismaticCompliance.IncidentContext`
- `PrismaticCompliance.Mapping.ControlMatcher`
- `PrismaticCompliance.Mapping.EvidenceExtractor`
- `PrismaticCompliance.MonitoringContext`
- `PrismaticCompliance.MonitoringOrchestrator`
- `PrismaticCompliance.Reporting.ReportGenerator`
- `PrismaticCompliance.RiskContext`
- `PrismaticCompliance.Schema.Control`
- `PrismaticCompliance.Schema.Evidence`
- `PrismaticCompliance.Schema.Finding`
- `PrismaticCompliance.Schema.Framework`
- `PrismaticCompliance.Schema.Requirement`
- `PrismaticCompliance.SharedTypes`
- `PrismaticCompliance.Telemetry`
- `RegulatoryContext`
- `RiskAssessment`
- `RiskItem`
- `StatusTransition`
- `SystemResourcesAdapter`
- `TimestampedEvent`
- `UnknownFrameworkError`
- `ValidationError`
- `WorkflowAction`
- `WorkflowTrigger`
<!-- /RDME:MODULE-INDEX -->
