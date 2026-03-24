# Prismatic Talent Acquisition (`prismatic_talent_acquisition`)

## Abstract

Prismatic Talent Acquisition is an intelligent recruitment and talent management platform within the Prismatic ecosystem. It provides OSINT-powered candidate discovery, multi-criteria assessment engines, retention prediction, pipeline management, and talent intelligence analytics. The system integrates with AI Drift for bias monitoring and competitive intelligence for market-aware talent strategies.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Modern talent acquisition requires data-driven approaches that go beyond traditional recruiting. By integrating OSINT capabilities, competitive intelligence, and AI-based assessment, the platform enables evidence-based hiring decisions while monitoring for bias through AI Drift integration.

### 1.2 Algorithmic Approach

- **Candidate Discovery**: OSINT-powered multi-source candidate identification
- **Assessment Engine**: Multi-criteria weighted evaluation with configurable rubrics
- **Retention Prediction**: Statistical modeling of candidate retention probability
- **Talent Intelligence**: Market-level talent availability and compensation analysis
- **Pipeline Management**: Stage-gated recruitment pipeline with configurable workflows

---

## 2. Architecture & Design

### 2.1 System Composition

```mermaid
graph TD
    A[Talent Acquisition Facade] --> B[Candidate Discovery]
    A --> C[Assessment Engine]
    A --> D[Retention Predictor]
    A --> E[Talent Intelligence]
    A --> F[Pipeline Store]
    A --> G[Candidate Store]
    B --> H[OSINT Core]
    A --> I[AI Drift - Bias Monitoring]
    E --> J[Competitive Intelligence]
    A --> K[Telemetry]
```

### 2.2 Supervision Tree

Candidate Discovery and Assessment Engine run as supervised GenServers. Pipeline Store and Candidate Store use ETS-backed storage with Ecto persistence.

### 2.3 Data Flow

1. Candidate Discovery sources potential candidates via OSINT adapters
2. Candidates enter the Pipeline Store at the initial stage
3. Assessment Engine evaluates candidates against configurable criteria
4. AI Drift monitors all assessments for bias and fairness
5. Retention Predictor scores long-term retention probability
6. Talent Intelligence provides market context for compensation and availability
7. Telemetry tracks all pipeline metrics

---

## 3. Implementation Details

### 3.1 Key Modules

- `PrismaticTalentAcquisition`: Main facade module
- `PrismaticTalentAcquisition.CandidateDiscovery`: OSINT-powered candidate sourcing
- `PrismaticTalentAcquisition.AssessmentEngine`: Multi-criteria candidate evaluation
- `PrismaticTalentAcquisition.RetentionPredictor`: Statistical retention modeling
- `PrismaticTalentAcquisition.TalentIntelligence`: Market-level talent analytics
- `PrismaticTalentAcquisition.PipelineStore`: Recruitment pipeline state management
- `PrismaticTalentAcquisition.CandidateStore`: Candidate data persistence
- `PrismaticTalentAcquisition.Telemetry`: Observability events

### 3.2 State Management

- **Pipeline State**: ETS-backed with Ecto persistence via Prismatic Storage
- **Candidate Data**: Structured candidate records with full audit trail
- **Assessment State**: Evaluation results linked to candidates and pipeline stages

---

## 4. API Specification

### 4.1 Public Interface

```elixir
@spec discover_candidates(criteria :: map()) :: {:ok, [candidate()]} | {:error, reason()}
@spec assess_candidate(candidate_id :: String.t(), rubric :: map()) :: {:ok, assessment()} | {:error, reason()}
@spec predict_retention(candidate_id :: String.t()) :: {:ok, prediction()} | {:error, reason()}
@spec pipeline_status(opts :: keyword()) :: {:ok, pipeline_report()} | {:error, reason()}
```

### 4.2 Events & Messages

- `[:talent_acquisition, :candidate, :discovered | :assessed | :hired]`
- `[:talent_acquisition, :pipeline, :stage_changed]`
- `[:talent_acquisition, :bias, :alert]`

---

## 5. Platform Integration

- **[Prismatic Competitive Intelligence](../prismatic_competitive_intelligence/README.md)**: Market talent intelligence
- **[AI Drift](../ai_drift/README.md)**: Bias monitoring for AI-driven assessments
- **[Prismatic OSINT Core](../prismatic_osint_core/README.md)**: Candidate discovery data sources
- **[Prismatic Storage Core](../prismatic_storage_core/README.md)**: Data persistence traits
- **[Prismatic Storage Ecto](../prismatic_storage_ecto/README.md)**: PostgreSQL persistence
- **[Prismatic API](/api)**: REST endpoints at `/api/v1/talent_acquisition/*`

---

## 6. Implementation & Usage

### 6.1 Installation

```elixir
{:prismatic_talent_acquisition, in_umbrella: true}
```

### 6.2 Configuration

```elixir
config :prismatic_talent_acquisition,
  discovery_sources: [:linkedin, :github, :internal],
  bias_monitoring: true,
  pipeline_stages: [:sourced, :screened, :interviewed, :offered, :hired]
```

---

## 7. References

- [People Analytics](https://en.wikipedia.org/wiki/People_analytics)
- [Algorithmic Fairness in Hiring](https://en.wikipedia.org/wiki/Algorithmic_fairness)

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)


---

[Back to Apps Overview](../README.md)
