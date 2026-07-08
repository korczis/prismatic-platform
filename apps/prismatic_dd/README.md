# Aplikace prismatic_dd — Due Diligence platforma (Prismatic DD)

[![Status](https://img.shields.io/badge/status-Production-green.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Domain](https://img.shields.io/badge/Domain-due%20diligence-blue.svg)]()

## 🇨🇿 Manažerské shrnutí

Aplikace `prismatic_dd` je core systém pro Due Diligence v rámci Prismatic Platform — komplexní platforma pro řízení DD vyšetřování zahrnující multi-source OSINT investigace, správu entit (osoby, společnosti, aktiva), case management workflow, deterministický scoring engine, hypothesis generation a recommendation engine. Modul slouží jako **hlavní wedge** platformy pro český DD trh, integruje 47 českých OSINT adaptérů (ARES, Justice.cz, ISIR, ČÚZK, beneficial ownership) a dodává auditovatelný evidence-based pipeline od vstupu ICO přes scoring až k finálnímu reportu (HTML/MD/JSON export).

Architektonicky kombinuje legacy ETS-based stores (Entity.Store, Graph.Store, Case.Store) s moderním Client/Loader pipeline (PostgreSQL fortress tables, content-hash diff detection, periodic Scheduler pro 10 source groups: forbes, parliament, senate, local_gov, isds, sanctions, pep, top_firms, ares_sweep, isir). Decision Engine implementuje 10-stage deterministic pipeline (normalize → signals → sources → anomalies → actors → score → uncertainty → hypotheses → recommend → explain) s CalibrationLoop uzavírající feedback smyčku přes Brier/ECE metriky. Seller-Side Dataroom poskytuje M&A deal lifecycle, document checklist, Q&A workflow s approval, RBAC role (admin/reviewer/contributor/observer) a immutable audit trail.

Typické use-cases: spuštění komplexního DD pro firmu (ICO 06853919) s automatickým paralelním fetchem ze všech českých registrů, generování "No Bullshit" DD Reportu pro investora, kalibrace risk modelu na historických outcomes, M&A dataroom Q&A workflow s role-based přístupem, Czech sanctions/PEP screening pro compliance. Modul integruje `prismatic_osint_core` (tool registry), `prismatic_osint_sources` (128 adaptérů), `prismatic_api` (auto-discovered REST endpoints na `/api/v1/dd/*`), `prismatic_web` (DD dashboard `/hub/dd/*`), `prismatic_compliance` (NIS2/ZKB), `prismatic_convergence` (cross-domain pipelines).

**Comprehensive Due Diligence platform -- multi-source OSINT investigations, entity management, case tracking, capital risk assessment, and deterministic frame engine.**

## Navigation

| Link | Description |
|------|-------------|
| [Apps Overview](../README.md) | All applications |
| [Platform Root](../../README.md) | Main documentation |
| [Prismatic OSINT Core](../prismatic_osint_core/README.md) | OSINT infrastructure |
| [Prismatic OSINT Sources](../prismatic_osint_sources/README.md) | Data source adapters |
| [Prismatic API](../prismatic_api/README.md) | REST API gateway |
| [Prismatic Web](../prismatic_web/README.md) | Web dashboard |
| [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development |

---

## Overview

`prismatic_dd` is the core Due Diligence platform within the Prismatic Platform. It provides comprehensive capabilities for orchestrating multi-source OSINT investigations, managing entities (persons, companies, assets), tracking investigation cases, and assessing capital risk. The module features a deterministic frame engine for structured risk assessment and integrates with Czech business registries and legal databases.

### Key Features

| Feature | Description | Status |
|---------|-------------|--------|
| Entity Management | Persons, companies, assets with JSON persistence | Implemented |
| Case Management | Investigation case lifecycle with entity collections | Implemented |
| Graph Store | Relationship graph between entities | Implemented |
| Investigation Sessions | Dynamic session processes via Registry/DynamicSupervisor | Implemented |
| Capital Risk Assessment | Deterministic frame engine with overrides | Implemented |
| Czech Sources Integration | Business registry, court records, beneficial ownership | Implemented |
| Target Resolution | Resolve investigation targets from identifiers | Implemented |
| Source Registry | Pluggable OSINT source registration | Implemented |
| **Seller-Side Dataroom** | M&A deal lifecycle, document checklist, Q&A with approval | **Implemented** |
| **Decision Engine** | Evidence-based decision support with scoring, hypotheses, recommendations, outcome tracking | **Implemented** |
| Intake Pipeline | Structured intake for new DD cases | Implemented |

## Architecture

```
lib/prismatic_dd/
├── application.ex          # OTP Application
├── intake.ex               # Intake pipeline
├── intake_case.ex          # Case intake processing
├── investigation.ex        # Investigation orchestration
├── persistence.ex          # JSON file persistence
├── session.ex              # Investigation session GenServer
├── session_supervisor.ex   # DynamicSupervisor for sessions
├── source_registry.ex      # OSINT source registration
├── target_resolver.ex      # Target identifier resolution
├── executive_frame.ex      # Executive summary framing
├── decision_engine.ex      # Decision support facade (create→score→recommend→outcome)
├── decision/
│   ├── scoring_engine.ex   # 4-dimension deterministic scoring
│   ├── hypothesis_engine.ex # Hypothesis generation + Bayesian evaluation
│   └── recommendation_engine.ex # Verdict derivation + explainability
├── capital/
│   ├── effective_frame.ex  # Computed effective risk frame
│   ├── frame.ex            # Capital risk frame definition
│   ├── frame_engine.ex     # Deterministic frame computation
│   ├── frame_store.ex      # Frame persistence
│   ├── intake.ex           # Capital risk intake
│   ├── override.ex         # Manual override definitions
│   └── override_store.ex   # Override persistence
├── case/
│   ├── case.ex             # Case data structure
│   └── store.ex            # Case GenServer store
├── entity/
│   ├── entity.ex           # Entity data structure
│   └── store.ex            # Entity GenServer store
├── graph/
│   ├── relationship.ex     # Relationship definition
│   └── store.ex            # Graph GenServer store
├── dataroom/
│   ├── deals.ex            # Deal lifecycle management
│   ├── documents.ex        # Document registration & tracking
│   ├── qa.ex               # Q&A workflow with approval
│   ├── checklist.ex        # Completion metrics & templates
│   ├── activity.ex         # Immutable audit trail
│   ├── roles.ex            # RBAC (admin/reviewer/contributor/observer)
│   └── telemetry.ex        # Instrumentation
├── schemas/
│   ├── case_record.ex      # Ecto schema for cases
│   ├── deal.ex             # Ecto schema for M&A deals
│   ├── dataroom_document.ex # Ecto schema for dataroom documents
│   ├── qa_question.ex      # Ecto schema for Q&A questions
│   ├── qa_answer_draft.ex  # Ecto schema for answer drafts
│   ├── dd_activity_event.ex # Ecto schema for audit events
│   ├── finding_record.ex   # Ecto schema for findings
│   └── investigation_record.ex # Ecto schema for investigations
└── sources/
    └── czech_sources.ex    # Czech registry adapters
```

### Supervision Tree

```
PrismaticDd.Application
└── PrismaticDd.Supervisor (:one_for_one)
    ├── PrismaticDd.Entity.Store       # GenServer: entity persistence
    ├── PrismaticDd.Graph.Store        # GenServer: relationship graph
    ├── PrismaticDd.Case.Store         # GenServer: case metadata
    ├── Registry (PrismaticDd.SessionRegistry)  # Process registry
    └── PrismaticDd.SessionSupervisor  # DynamicSupervisor: investigation sessions
```

## Quick Start

### Installation

```elixir
# In mix.exs
{:prismatic_dd, in_umbrella: true}
```

### Start an Investigation

```elixir
alias PrismaticDd.Investigation

# Start a comprehensive investigation
{:ok, investigation_id} = Investigation.start(%{
  target_type: :company,
  identifier: "06853919",  # Czech ICO
  scope: :comprehensive,
  requester_id: "user_alice",
  priority: :high
})

# Monitor progress
{:ok, status} = Investigation.get_status(investigation_id)
# => %{status: :in_progress, progress: 45, completed_tasks: 12, total_tasks: 28}
```

### Entity Management

```elixir
alias PrismaticDd.Entity

# Create an entity
{:ok, entity} = Entity.Store.create(%{
  type: :company,
  name: "Test Corp s.r.o.",
  identifiers: %{ico: "06853919"},
  metadata: %{country: "CZ"}
})

# Retrieve entity
{:ok, entity} = Entity.Store.get(entity_id)

# List entities by type
entities = Entity.Store.list_by_type(:company)
```

### Case Management

```elixir
alias PrismaticDd.Case

# Create a DD case
{:ok, case} = Case.Store.create(%{
  name: "M&A Due Diligence - Target Corp",
  case_type: :ma_acquisition,
  entities: [entity_id_1, entity_id_2],
  priority: :high
})

# Update case status
:ok = Case.Store.update_status(case.id, :in_progress)
```

### Capital Risk Assessment

```elixir
alias PrismaticDd.Capital.FrameEngine

# Compute effective risk frame for an entity
{:ok, frame} = FrameEngine.compute_effective_frame(entity_id)
# => %{risk_score: 0.35, risk_level: :medium, factors: [...], overrides: [...]}

# Apply manual override
{:ok, _} = FrameEngine.apply_override(entity_id, %{
  factor: :regulatory_risk,
  value: 0.8,
  reason: "Pending regulatory investigation",
  approved_by: "compliance_officer"
})
```

### Relationship Graph

```elixir
alias PrismaticDd.Graph

# Add relationship
:ok = Graph.Store.add_relationship(%{
  from: entity_a_id,
  to: entity_b_id,
  type: :beneficial_owner,
  metadata: %{ownership_pct: 25.0}
})

# Query relationships
relationships = Graph.Store.get_relationships(entity_id)
```

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticDd` | Main API facade |
| `PrismaticDd.Investigation` | Investigation orchestration and lifecycle |
| `PrismaticDd.Entity.Store` | Entity CRUD with JSON persistence |
| `PrismaticDd.Case.Store` | Case management with entity collections |
| `PrismaticDd.Graph.Store` | Relationship graph operations |
| `PrismaticDd.Capital.FrameEngine` | Deterministic risk frame computation |
| `PrismaticDd.Capital.Frame` | Risk frame data structure |
| `PrismaticDd.Session` | Investigation session GenServer |
| `PrismaticDd.SessionSupervisor` | DynamicSupervisor for sessions |
| `PrismaticDd.SourceRegistry` | OSINT source registration |
| `PrismaticDd.TargetResolver` | Identifier-to-entity resolution |
| `PrismaticDd.Sources.CzechSources` | Czech registry adapters |
| `PrismaticDd.Persistence` | JSON file persistence layer |

## Configuration

```elixir
config :prismatic_dd,
  # Data persistence directory
  data_dir: "priv/data",
  # Maximum concurrent investigation sessions
  max_sessions: 20,
  # Session timeout (ms)
  session_timeout: 3_600_000,
  # Czech source configuration
  czech_sources: [
    business_registry: true,
    court_records: true,
    beneficial_ownership: true
  ]
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `prismatic_osint_core` | OSINT infrastructure and behaviors (umbrella) |
| `prismatic_osint_sources` | Data source adapters (umbrella) |
| `jason` ~> 1.4 | JSON serialization |
| `ecto` ~> 3.11 | Data schemas |
| `phoenix_pubsub` ~> 2.1 | Event broadcasting |
| `stream_data` ~> 1.1 | Property-based testing (dev/test) |

## Testing

```bash
# Run all tests
mix test apps/prismatic_dd

# Run with coverage
mix test apps/prismatic_dd --cover

# Run specific test categories
mix test apps/prismatic_dd/test/unit/
mix test apps/prismatic_dd/test/integration/

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

### Test Coverage

Coverage threshold configured at 90% with `PrismaticDd.TestGenerators` excluded from coverage metrics.

## AIAD Integration

### Related Commands

| Command | Purpose |
|---------|---------|
| `/dd-run` | Due diligence investigation runner |
| `/investigate` | Comprehensive multi-domain investigation |
| `/person-investigate` | Individual due diligence |
| `/ma-analyze` | M&A due diligence analysis |
| `/ma-start-dd` | Initiate DD for M&A deal |

## Platform Integration

This application is integrated into the Prismatic Platform ecosystem:

- **[Prismatic OSINT Core](../prismatic_osint_core/README.md)** -- OSINT infrastructure, behaviors, and collection framework
- **[Prismatic OSINT Sources](../prismatic_osint_sources/README.md)** -- 120+ data source adapters
- **[Prismatic API](../prismatic_api/README.md)** -- DD endpoints auto-discovered and exposed via REST API
- **[Prismatic Web](../prismatic_web/README.md)** -- DD dashboard at `/dd` route
- **[Prismatic Convergence](../prismatic_convergence/README.md)** -- Cross-domain pipeline integration
- **[Prismatic Compliance](../prismatic_compliance/README.md)** -- Regulatory compliance assessment

## Doctrine Compliance

- **NO MERCY, NO DOUBTS** -- Universal execution doctrine enforced
- **Evidence-Based** -- All findings backed by evidence chains with provenance
- **Auditable** -- Complete audit trail for all investigation activities
- **Quality Gates** -- 100/100 quality score maintained

---

| Navigation | Link |
|------------|------|
| Platform Documentation | [../../CLAUDE.md](../../CLAUDE.md) |
| Agent Registry | [../../.claude/AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) |
| Command Registry | [../../.claude/COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) |
| AIAD Standard | [../../.aiad/README.md](../../.aiad/README.md) |

---

**Built with Elixir/OTP** | **Evidence-Based Intelligence** | **Production Ready**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_intelligence`](../prismatic_intelligence/README.md)
- [`prismatic_isds`](../prismatic_isds/README.md)
- [`prismatic_nabla`](../prismatic_nabla/README.md)
- [`prismatic_ollama`](../prismatic_ollama/README.md)
- [`prismatic_osint_core`](../prismatic_osint_core/README.md)
- [`prismatic_osint_sources`](../prismatic_osint_sources/README.md)
- [`prismatic_power_graph`](../prismatic_power_graph/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_api`](../prismatic_api/README.md)
- [`prismatic_intelligence_fusion`](../prismatic_intelligence_fusion/README.md)
- [`prismatic_meta_registry`](../prismatic_meta_registry/README.md)
- [`prismatic_web`](../prismatic_web/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Mix.Tasks.Dd.Cases.Validate`
- `Mix.Tasks.Dd.ParityDiff`
- `Mix.Tasks.Dd.Reconciliation.BackfillTraceId`
- `Mix.Tasks.Dd.RuntimePipeline`
- `Mix.Tasks.PrismaticDd.BimtechSummary`
- `Mix.Tasks.PrismaticDd.PersistBimtechCase`
- `PrismaticDd`
- `PrismaticDd.AcademyIntegration`
- `PrismaticDd.AiAnalysis`
- `PrismaticDd.Application`
- `PrismaticDd.Bulk.CheckpointStore`
- `PrismaticDd.Bulk.GroupProcessor`
- `PrismaticDd.Bulk.InfluenceScorer`
- `PrismaticDd.Bulk.Orchestrator`
- `PrismaticDd.Bulk.PowerGraphBridge`
- `PrismaticDd.CanonicalCase`
- `PrismaticDd.Capital.EffectiveFrame`
- `PrismaticDd.Capital.Frame`
- `PrismaticDd.Capital.FrameEngine`
- `PrismaticDd.Capital.FrameStore`
- `PrismaticDd.Capital.Intake`
- `PrismaticDd.Capital.Override`
- `PrismaticDd.Capital.OverrideStore`
- `PrismaticDd.Case`
- `PrismaticDd.Case.Store`
- `PrismaticDd.CfoDemo`
- `PrismaticDd.CfoDemo.Exporter`
- `PrismaticDd.CfoDemo.Summarizer`
- `PrismaticDd.Client`
- `PrismaticDd.Core.CalibrationEvent`
- `PrismaticDd.Core.Calibrator`
- `PrismaticDd.Core.Decision`
- `PrismaticDd.Core.DecisionInput`
- `PrismaticDd.Core.Evaluation`
- `PrismaticDd.Core.Hypothesis`
- `PrismaticDd.Core.HypothesisGenerator`
- `PrismaticDd.Core.Outcome`
- `PrismaticDd.Core.Scorer`
- `PrismaticDd.DDLevel`
- `PrismaticDd.DDLevel.Gate`
- `PrismaticDd.DDLevel.Runner`
- `PrismaticDd.Dataroom`
- `PrismaticDd.Dataroom.Activity`
- `PrismaticDd.Dataroom.Checklist`
- `PrismaticDd.Dataroom.CzechReChecklist`
- `PrismaticDd.Dataroom.Deals`
- `PrismaticDd.Dataroom.Documents`
- `PrismaticDd.Dataroom.QA`
- `PrismaticDd.Dataroom.Roles`
- `PrismaticDd.Dataroom.Telemetry`
- `PrismaticDd.Decision.AnomalyIntegration`
- `PrismaticDd.Decision.BehavioralModel`
- `PrismaticDd.Decision.CalibrationLoop`
- `PrismaticDd.Decision.CalibrationSeed`
- `PrismaticDd.Decision.Envelope`
- `PrismaticDd.Decision.EvidenceBundle`
- `PrismaticDd.Decision.Explanation`
- `PrismaticDd.Decision.HypothesisEngine`
- `PrismaticDd.Decision.InputNormalizer`
- `PrismaticDd.Decision.OutcomeProcessor`
- `PrismaticDd.Decision.Pipeline`
- `PrismaticDd.Decision.RecommendationEngine`
- `PrismaticDd.Decision.Reconciliation`
- `PrismaticDd.Decision.RuntimePipeline`
- `PrismaticDd.Decision.ScoringEngine`
- `PrismaticDd.Decision.SignalAnalyzer`
- `PrismaticDd.Decision.Simulation`
- `PrismaticDd.Decision.SourceReliability`
- `PrismaticDd.Decision.Strategies.DD`
- `PrismaticDd.Decision.Strategy`
- `PrismaticDd.Decision.UncertaintyEstimator`
- `PrismaticDd.Decision.WeightUpdater`
- `PrismaticDd.DecisionEngine`
- `PrismaticDd.Decisions`
- `PrismaticDd.Entity`
- `PrismaticDd.Entity.Store`
- `PrismaticDd.ExecutiveFrame`
- `PrismaticDd.Extraction.PropertyTracker`
- `PrismaticDd.Graph.Relationship`
- `PrismaticDd.Graph.Store`
- `PrismaticDd.Intake`
- `PrismaticDd.IntakeCase`
- `PrismaticDd.Investigation`
- `PrismaticDd.InvestigationWorkflow`
- `PrismaticDd.InvestigationWorkflow.FindingRecord`
- `PrismaticDd.InvestigationWorkflow.ReportGenerator`
- `PrismaticDd.KuzuSync`
- `PrismaticDd.Loader`
- `PrismaticDd.OsintBridge`
- `PrismaticDd.Persistence`
- `PrismaticDd.Persistence.WriteThrough`
- `PrismaticDd.QuickInvestigate`
- `PrismaticDd.Repo`
- `PrismaticDd.Report.Transformer`
- `PrismaticDd.Scheduler`
- `PrismaticDd.Schemas.CaseRecord`
- `PrismaticDd.Schemas.CfoAssessment`
- `PrismaticDd.Schemas.DataroomDocument`
- `PrismaticDd.Schemas.DdActivityEvent`
- `PrismaticDd.Schemas.Deal`
- `PrismaticDd.Schemas.DecisionCase`
- `PrismaticDd.Schemas.DecisionEnvelopeRecord`
- `PrismaticDd.Schemas.EntityAttribute`
- `PrismaticDd.Schemas.EntityRecord`
- `PrismaticDd.Schemas.EvidenceItem`
- `PrismaticDd.Schemas.FetchRecord`
- `PrismaticDd.Schemas.FindingRecord`
- `PrismaticDd.Schemas.HypothesisRecord`
- `PrismaticDd.Schemas.InvestigationRecord`
- `PrismaticDd.Schemas.LoadRun`
- `PrismaticDd.Schemas.OutcomeRecord`
- `PrismaticDd.Schemas.QAAnswerDraft`
- `PrismaticDd.Schemas.QAQuestion`
- `PrismaticDd.Schemas.Recommendation`
- `PrismaticDd.Schemas.ReconciliationRecord`
- `PrismaticDd.Schemas.ReconciliationReportRecord`
- `PrismaticDd.Schemas.RelationshipRecord`
- `PrismaticDd.Schemas.ScoreCard`
- `PrismaticDd.Schemas.ScoringWeightProfile`
- `PrismaticDd.Session`
- `PrismaticDd.SessionSupervisor`
- `PrismaticDd.Source`
- `PrismaticDd.SourceRegistry`
- `PrismaticDd.Sources.CzechSources`
- `PrismaticDd.Sources.ForbesCz`
- `PrismaticDd.Sources.Isds`
- `PrismaticDd.Sources.LocalGov`
- `PrismaticDd.Sources.Parliament`
- `PrismaticDd.Sources.Senate`
- `PrismaticDd.TargetResolver`
- `PrismaticDd.Validators.FormalChecker`
- `PrismaticDd.Validators.IcoValidator`
<!-- /RDME:MODULE-INDEX -->
