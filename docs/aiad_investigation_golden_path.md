# AIAD Investigation Golden Path - Design Note

**Status**: Phase 1 Complete - Ready for Implementation
**Date**: 2025-12-08
**Mission**: Single monetizable Golden Path use-case

## Vision

**Epistemic Investigation**: One subject in, full intelligence report out
(email / domain / company / person → OSINT + reasoning → structured report)

This is **PRODUCT WORK** - a complete end-to-end solution that demonstrates the platform's commercial value.

## Input Types

**Subject Identifiers** (what users can provide):
- **Email address**: `user@example.com`
- **Domain name**: `example.com`
- **Company ICO**: `12345678` (Czech business identifier)
- **Person name**: `Jan Novak`
- **IP address**: `192.168.1.1`
- **Phone number**: `+420123456789`

## Output Structure

**Structured Intelligence Report** with:
- **Entity Summary**: Basic identification and categorization
- **Key Risks/Flags**: Risk level assessment with specific factors
- **Evidence Sources**: OSINT data with confidence scores
- **Epistemic Confidence**: Overall assessment reliability
- **Export Formats**: HTML, PDF, JSON for consumption

## Existing Building Blocks (VERIFIED)

### Investigation Foundation (✅ COMPLETE)
- `Prismatic.Investigations` - Context module with 19 CRUD functions
- `Prismatic.Investigations.Case` - Target entity schema
- `Prismatic.Investigations.EpistemicRun` - Execution state machine
- `Prismatic.Investigations.IRResult` - Agent artifact storage
- `Prismatic.Investigations.EpistemicReport` - Final report synthesis

### IR 2.0 Engine (✅ AVAILABLE)
- `IR.Case` - Declarative DAG workflow definition
- `IR.Node` / `IR.Edge` - Execution steps and dependencies
- `IRPipeline` - Orchestration engine with validation
- `IRPipeline.BlackboardAdapter` - Knowledge integration

### LLM Runtime (✅ PRODUCTION-READY)
- `Prismatic.LLM.RuntimeAdapter` - Unified LLM coordination
- Provider support: OpenAI, Claude, Ollama, LMStudio
- Session management, circuit breaker, telemetry
- Blackboard integration for knowledge persistence

### Storage & Knowledge (✅ OPERATIONAL)
- `PrismaticStorage` - Multi-backend unified API
- `Prismatic.Blackboard` - Knowledge persistence system
- PostgreSQL, ETS, Meilisearch, KuzuDB adapters

### AIAD Agent Ecosystem (✅ 251 AGENTS)
- OSINT agents: email-intelligence, osint-engines, czech-business
- Reasoning agents: risk-intelligence, identity-intelligence
- Report synthesis: Multiple report builders available

### Web Interface (✅ FOUNDATION)
- Phoenix LiveView infrastructure
- Real-time PubSub for progress updates
- Investigation dashboard and case management

## Missing Pieces (GAPS)

### TODO: Golden Path Orchestrator
**Need**: Single entry point function that coordinates entire pipeline
- **Function**: `Prismatic.GoldenPath.investigate(subject, opts)`
- **Role**: E2E orchestration from input validation → report export
- **Implementation**: ~200 LOC wrapper around existing components

### TODO: Subject Input Normalization
**Need**: Validate and categorize different input types
- **Module**: `Prismatic.GoldenPath.InputNormalizer`
- **Role**: Email validation, domain parsing, ICO lookup, etc.
- **Implementation**: Pattern matching + validation functions

### TODO: Agent Selection Logic
**Need**: Choose appropriate agents based on subject type
- **Module**: `Prismatic.GoldenPath.AgentSelector`
- **Role**: Map input type → relevant OSINT agents
- **Implementation**: Configuration-driven agent mapping

### TODO: Report Export Pipeline
**Need**: Export final reports to HTML/PDF/JSON
- **Module**: `Prismatic.GoldenPath.ReportExporter`
- **Role**: Transform EpistemicReport → multiple formats
- **Implementation**: Template engine + PDF generation

### TODO: CLI Task Interface
**Need**: Command-line interface for Golden Path
- **Task**: `mix investigate.golden_path`
- **Role**: Developer and demo interface
- **Implementation**: Mix task calling orchestrator

## Logical Pipeline Stages

### Stage 1: Input Normalization & Validation
**Components**: New `InputNormalizer` module
- Parse and validate subject identifier
- Determine investigation type (:email, :domain, :ico, :person, etc.)
- Extract metadata for context

### Stage 2: Case Construction (IR/AIAD)
**Components**: Existing `Prismatic.Investigations.create_case/1`
- Create Investigation Case record
- Initialize EpistemicRun for execution tracking
- Set up Blackboard context for agent coordination

### Stage 3: LLM Runtime Orchestration
**Components**: Existing `Prismatic.LLM.RuntimeAdapter`
- Route requests through unified LLM interface
- Handle provider selection and fallbacks
- Maintain session context and telemetry

### Stage 4: Epistemic/Reasoning Application
**Components**: Existing AIAD agents + new selection logic
- **OSINT Collection**: Email-intelligence, OSINT-engines agents
- **Risk Analysis**: Risk-intelligence-commander
- **Identity Verification**: Identity-intelligence-commander
- Store all results as IRResult artifacts

### Stage 5: Report Assembly & Synthesis
**Components**: Existing `EpistemicReport` + new exporter
- Aggregate all IRResult artifacts
- Apply report templates and confidence scoring
- Generate structured intelligence report

### Stage 6: Persistence (Blackboard/Knowledge/Storage)
**Components**: Existing storage infrastructure
- Store complete case with all artifacts
- Index for search and retrieval
- Enable cross-case knowledge correlation

### Stage 7: Export & Delivery
**Components**: New export pipeline
- Generate HTML, PDF, JSON formats
- Apply branding and formatting
- Provide download/email delivery options

## Implementation Architecture

### API Design

```elixir
# Main Golden Path API
{:ok, result} = Prismatic.GoldenPath.investigate("user@example.com",
  format: :complete,
  export: [:html, :json],
  async: false
)

# Result structure
%Prismatic.GoldenPath.Result{
  case_id: "case-uuid",
  run_id: "run-uuid",
  subject: %{type: :email, value: "user@example.com"},
  report: %Prismatic.Investigations.EpistemicReport{...},
  exports: %{
    html: "/path/to/report.html",
    json: "/path/to/report.json"
  },
  duration_ms: 15_000,
  confidence: 0.87
}
```

### CLI Interface

```bash
# Investigate email address
mix investigate.golden_path --subject user@example.com --export html,json

# Investigate Czech company
mix investigate.golden_path --subject 12345678 --type ico --output /tmp/reports/

# Batch investigation
mix investigate.golden_path --batch subjects.txt --parallel 3
```

### LiveView Integration

```elixir
# Real-time progress tracking
PubSub.subscribe(Prismatic.PubSub, "golden_path:#{case_id}")

# Progress messages
{:golden_path_progress, case_id, %{stage: :osint_collection, progress: 45}}
{:golden_path_complete, case_id, %{report_id: report_id, exports: exports}}
```

## Success Criteria

### Technical Requirements
1. **Single Function Call**: Complete investigation via one API call
2. **5-Minute Runtime**: End-to-end execution under 5 minutes
3. **Multi-Format Export**: HTML, PDF, JSON output support
4. **Real-time Progress**: LiveView updates during execution
5. **Error Recovery**: Graceful handling of agent failures

### Business Requirements
1. **Demo Ready**: Complete end-to-end demonstration capability
2. **Customer Facing**: Production-quality report formatting
3. **Scalable**: Handle 10+ concurrent investigations
4. **Auditable**: Complete execution traces and logs
5. **Monetizable**: Clear value proposition for customers

## Next Steps

### Phase 2: Golden Path Specification (Complete specification)
### Phase 3: Implementation Plan (Detailed step-by-step plan)
### Phase 4: Implementation with Tests (Code + comprehensive tests)
### Phase 5: Documentation & Demo (User guide + walkthrough)

---

**This Golden Path represents the minimal viable commercial product that demonstrates the full platform value through a single, complete use case.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
