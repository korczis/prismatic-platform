# Aplikace Auditu AI Souladu — Regulatorní Compliance Engine (AI Compliance Audit)

## 🇨🇿 Manažerské shrnutí

Aplikace `ai_compliance_audit` představuje automatizovaný regulatorní auditní systém pro AI nasazení v rámci Prismatic Platform. Její primární rolí je převést právní a etické požadavky regulatorních rámců (EU AI Act, NIST AI RMF, NIS2, GDPR, interní governance politiky) do strojově vyhodnotitelných pravidel a kontinuálně proti nim posuzovat všechny AI komponenty platformy. Manuální audit je drahý, pomalý, a v rychle se vyvíjejícím prostředí AI prakticky nemožný — tato aplikace celý proces orchestruje, paralelizuje napříč rámci, a generuje evidence-based zprávy s tamper-evident záznamy.

Architektonicky je `ai_compliance_audit` koordinátorem napojeným na sesterské aplikace `app_ai_safety`, `app_ai_value_align`, `app_ai_evo_monitor` a `app_ai_transparency` — agreguje jejich výstupy, provádí gap analýzu (rozdíl mezi aktuálním stavem a regulatorním požadavkem), počítá vícerozměrné stability scores a generuje prioritizované remediation roadmapy. Každé hodnocení je podloženo kryptograficky podepsaným audit trailem ve smyslu doktríny NCLB (No Claim Left Behind), což umožňuje použití výstupů jako důkazního materiálu vůči regulátorům.

V kontextu platformy je tato aplikace pojistkou důvěryhodnosti — bez automatizovaného compliance auditu nelze garantovat, že AI agenti nasazení v citlivých doménách (Czech DD, OSINT, finanční rozhodování, kritická infrastruktura dle CER/NIS2) splňují právní a etické standardy. Compliance Audit je tedy jak technickým nástrojem, tak právním štítem, který provozovatele platformy chrání před regulatorním rizikem.

## Original English content

# AI Compliance Audit (`ai_compliance_audit`)

## Abstract

AI Compliance Audit provides automated regulatory compliance assessment for AI systems within the Prismatic Platform. It orchestrates comprehensive audits covering AI safety, transparency, value alignment, and evolution monitoring. The system performs gap analysis against regulatory frameworks, generates remediation roadmaps, and produces stability scores to ensure AI deployments meet governance requirements.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

AI systems operating in regulated environments must demonstrate compliance with frameworks such as the EU AI Act, NIST AI RMF, and organizational governance policies. Manual compliance auditing is expensive, error-prone, and cannot keep pace with rapidly evolving AI systems. This application automates the audit process with evidence-based assessment.

### 1.2 Algorithmic Approach

- **Compliance Assessment**: Rule-engine-based evaluation against regulatory frameworks
- **Gap Analysis**: Differential analysis between current state and compliance requirements
- **Stability Scoring**: Multi-dimensional scoring of AI system reliability and predictability
- **Remediation Planning**: Priority-ranked roadmap generation for compliance gaps

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Audit Orchestrator] --> B[Compliance Assessors]
    A --> C[Gap Analysis]
    A --> D[Stability Scorer]
    A --> E[Remediation Roadmap]
    B --> F[AI Safety]
    B --> G[AI Transparency]
    B --> H[AI Value Alignment]
    B --> I[AI Evo Monitor]
```

### 2.2 Supervision Tree

The Audit Orchestrator supervises assessment workers with a one-for-one strategy, ensuring individual assessment failures don't block the overall audit.

### 2.3 Data Flow

1. Audit Orchestrator initiates a compliance audit for a target AI system
2. Compliance Assessors evaluate against each registered framework
3. Gap Analysis identifies discrepancies between requirements and current state
4. Stability Scorer produces a composite reliability score
5. Remediation Roadmap generates a prioritized action plan
6. Results aggregated into a comprehensive audit report

---

## 3. Implementation Details

### 3.1 Key Modules

- `AiComplianceAudit`: Main facade module
- `AiComplianceAudit.Application`: OTP application supervisor
- `AiComplianceAudit.AuditOrchestrator`: Coordinates multi-framework audits
- `AiComplianceAudit.ComplianceAssessors`: Framework-specific assessment logic
- `AiComplianceAudit.GapAnalysis`: Compliance gap identification
- `AiComplianceAudit.StabilityScorer`: AI system stability assessment
- `AiComplianceAudit.RemediationRoadmap`: Prioritized remediation planning

### 3.2 State Management

- **Audit State**: GenServer tracking active audit sessions and progress
- **Assessment Cache**: ETS-cached compliance rules for fast evaluation

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec run_audit(target :: module(), frameworks :: [atom()]) :: {:ok, audit_report()} | {:error, reason()}
@spec gap_analysis(target :: module()) :: {:ok, gaps()} | {:error, reason()}
@spec stability_score(target :: module()) :: {:ok, score()} | {:error, reason()}
```

---

## 5. Platform Integration

- **[Prismatic Core](../prismatic_core/README.md)**: Core utilities
- **[App AI Safety](../app_ai_safety/README.md)**: AI safety framework assessment
- **[App AI Transparency](../app_ai_transparency/README.md)**: Transparency compliance
- **[App AI Value Align](../app_ai_value_align/README.md)**: Value alignment assessment
- **[App AI Evo Monitor](../app_ai_evo_monitor/README.md)**: Evolution monitoring integration
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/ai_compliance_audit/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:ai_compliance_audit, in_umbrella: true}
```

### 6.2 Examples

```elixir
{:ok, report} = AiComplianceAudit.run_audit(MyAISystem, [:eu_ai_act, :nist_rmf])
{:ok, gaps} = AiComplianceAudit.gap_analysis(MyAISystem)
```

---

## 7. References

- [EU AI Act](https://artificialintelligenceact.eu/)
- [NIST AI Risk Management Framework](https://www.nist.gov/itl/ai-risk-management-framework)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`app_ai_evo_monitor`](../app_ai_evo_monitor/README.md)
- [`app_ai_safety`](../app_ai_safety/README.md)
- [`app_ai_transparency`](../app_ai_transparency/README.md)
- [`app_ai_value_align`](../app_ai_value_align/README.md)
- [`prismatic_algorithms`](../prismatic_algorithms/README.md)
- [`prismatic_audit`](../prismatic_audit/README.md)
- [`prismatic_compliance`](../prismatic_compliance/README.md)
- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)

### Sibling Apps — AI Safety & Alignment

- [`prismatic_ai_alignment_core`](../prismatic_ai_alignment_core/README.md)
- `ai_compliance_audit` _(this app)_
- [`ai_drift`](../ai_drift/README.md)
- [`app_ai_evo_monitor`](../app_ai_evo_monitor/README.md)
- [`app_ai_interpretability`](../app_ai_interpretability/README.md)
- [`app_ai_metacognitive`](../app_ai_metacognitive/README.md)
- [`app_ai_safety`](../app_ai_safety/README.md)
- [`app_ai_transparency`](../app_ai_transparency/README.md)
- [`app_ai_value_align`](../app_ai_value_align/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `AiComplianceAudit`
- `AiComplianceAudit.Application`
- `AiComplianceAudit.AuditOrchestrator`
- `AiComplianceAudit.ComplianceAssessors`
- `AiComplianceAudit.GapAnalysis`
- `AiComplianceAudit.RemediationRoadmap`
- `AiComplianceAudit.ReportGenerator`
- `AiComplianceAudit.StabilityScorer`
<!-- /RDME:MODULE-INDEX -->
