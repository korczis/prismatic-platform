# CLAUDE.md - Prismatic Academy

**Version**: 1.0.0
**Status**: ✅ MVP IMPLEMENTED - API-First Interactive Learning Platform
**Created**: 2026-02-07
**Authority**: ARCHER SUPREME

---

## Navigation

| Link | Description |
|------|-------------|
| [Main Project](../../CLAUDE.md) | Platform overview |
| [Apps Overview](../README.md) | All applications |
| [Prismatic API](../prismatic_api/CLAUDE.md) | Auto-introspecting REST API (Academy backend) |
| [Prismatic Labs](../prismatic_labs/CLAUDE.md) | Interactive execution environment |
| [Prismatic Web](../prismatic_web/CLAUDE.md) | LiveView interface (Academy UI) |
| [Terrain Analysis](../../.claude/session-context/2026-02-07-academy-terrain-analysis-and-architecture.md) | Implementation architecture |

---

## Overview

**Prismatic Academy** is an **API-first interactive learning platform** that demonstrates platform capabilities through real-world cases involving conflicting signals, incomplete information, and measurable decision-making outcomes.

### Core Principles

| Principle | Implementation |
|-----------|----------------|
| **API-First** | All operations through Prismatic API auto-discovery |
| **Dogfood Compliant** | Uses same APIs, evidence packs, quality standards as core platform |
| **Evidence-Based** | Every claim backed by verifiable evidence with confidence tracking |
| **Interactive** | Live execution through Labs integration with real-time feedback |
| **Progressive** | Builds complexity through connected learning pathways |
| **Measurable** | Quantified learning outcomes with Chart.js visualization |

### Key Features

- ✅ **3 MVP Cases** with conflicting signals and uncertainty
- ✅ **API Auto-Discovery** - Endpoints appear automatically in Prismatic API
- ✅ **Labs Integration** - Interactive code execution in sandboxed environments
- ✅ **Evidence Tracking** - Real-time confidence and decision recording
- ✅ **Progress Persistence** - Cross-session learning continuity
- ✅ **Chart.js Integration** - Real-time confidence evolution visualization
- ✅ **Swagger UI Ready** - API playground integration for each case

---

## Architecture

### 4-Layer Design

```
┌─────────────────────────────────────────────────────────────┐
│                    ACADEMY HUB (Layer 1)                    │
│           LiveView Dashboard at /academy                     │
│     Progress • Recommendations • Case Navigation            │
└─────────────────────────────────────────────────────────────┘
                                │
┌─────────────────────────────────────────────────────────────┐
│                 INTERACTIVE CASES (Layer 2)                 │
│  /academy/cases/:slug - Narrative + Runtime + Evidence     │
│  ├─ Narrative Panel (markdown + glossary tooltips)         │
│  ├─ Labs Panel (iframe embed or deep-link)                 │
│  ├─ Swagger Panel (API playground)                         │
│  └─ Charts Panel (Chart.js: confidence, drift, metrics)    │
└─────────────────────────────────────────────────────────────┘
                                │
┌─────────────────────────────────────────────────────────────┐
│                   API LAYER (Layer 3)                       │
│              Prismatic API (port 4004)                      │
│  ├─ /api/v1/academy/* (auto-discovered endpoints)          │
│  ├─ /api/v1/prismatic_labs/* (existing Labs integration)   │
│  └─ /api/v1/glossary/* (existing knowledge system)         │
└─────────────────────────────────────────────────────────────┘
                                │
┌─────────────────────────────────────────────────────────────┐
│                EXECUTION LAYER (Layer 4)                    │
│   Prismatic Labs + Evidence Packs + Telemetry              │
│  ├─ Session Management (labs_sessions table)               │
│  ├─ Code Execution (labs_executions table)                 │
│  ├─ Evidence Generation (canonical JSON outputs)           │
│  └─ Chart Data (telemetry events)                          │
└─────────────────────────────────────────────────────────────┘
```

### OTP Supervision Tree

```elixir
PrismaticAcademy.Application
├── Registry (CaseRegistry)              # Case lookup registry
├── PrismaticAcademy.ProgressTracker     # User progress GenServer
├── PrismaticAcademy.SessionManager      # Session lifecycle GenServer
└── PrismaticAcademy.Telemetry          # Metrics collection GenServer
```

---

## API Reference

### Auto-Discovered Endpoints

All functions in `PrismaticAcademy` module are automatically discovered by Prismatic API and exposed as REST endpoints:

| HTTP Method | Endpoint | Function | Description |
|-------------|----------|----------|-------------|
| GET | `/api/v1/academy/list_cases` | `list_cases/0` | List all available cases |
| GET | `/api/v1/academy/get_case` | `get_case/1` | Get case details by slug |
| GET | `/api/v1/academy/get_user_progress` | `get_user_progress/1` | User progress across all cases |
| GET | `/api/v1/academy/get_case_progress` | `get_case_progress/2` | Detailed case progress |
| POST | `/api/v1/academy/start_case_session` | `start_case_session/2` | Start interactive case session |
| GET | `/api/v1/academy/get_session` | `get_session/1` | Get session information |
| POST | `/api/v1/academy/record_evidence` | `record_evidence/2` | Record evidence during execution |
| POST | `/api/v1/academy/complete_session` | `complete_session/2` | Complete case with final assessment |
| GET | `/api/v1/academy/get_analytics` | `get_analytics/0` | Platform-wide analytics |
| GET | `/api/v1/academy/get_recommendations` | `get_recommendations/1` | Personalized case recommendations |
| GET | `/api/v1/academy/health_check` | `health_check/0` | System health status |

### Example API Usage

```bash
# List available cases
curl http://localhost:4004/api/v1/academy/list_cases

# Get case details
curl "http://localhost:4004/api/v1/academy/get_case?case_slug=osint-signal-synthesis"

# Start case session
curl -X POST http://localhost:4004/api/v1/academy/start_case_session \
  -H "Content-Type: application/json" \
  -d '{"user_id": "user123", "case_slug": "osint-signal-synthesis"}'

# Record evidence during execution
curl -X POST http://localhost:4004/api/v1/academy/record_evidence \
  -H "Content-Type: application/json" \
  -d '{"session_id": "academy_ABC123", "evidence_data": {"type": "signal_correlation", "confidence": 0.8}}'

# Get user progress
curl "http://localhost:4004/api/v1/academy/get_user_progress?user_id=user123"
```

---

## MVP Cases Implementation

### Case 1: OSINT Signal Synthesis under Uncertainty

**Domain**: Intelligence Analysis
**Lab Type**: Playbook
**Duration**: 45 minutes

**Scenario**: Investigate suspicious domain with conflicting intelligence signals from WHOIS data, social media, technical indicators, and behavioral analysis.

**Learning Objectives**:
- Master conflicting signal analysis
- Develop confidence tracking skills
- Practice evidence-based reasoning
- Learn uncertainty management techniques

**Interactive Elements**:
- Live WHOIS analysis through Labs execution
- Real-time confidence tracking via Chart.js
- Social signal assessment with source reliability matrix
- Evidence correlation dashboard

### Case 2: Security Assessment with Partial Data

**Domain**: Cybersecurity
**Lab Type**: Blackboard
**Duration**: 60 minutes

**Scenario**: Conduct EASM assessment when vulnerability scanners disagree and manual analysis reveals business logic flaws.

**Learning Objectives**:
- Master multi-source security assessment
- Learn risk scoring under uncertainty
- Practice compliance framework integration
- Develop business impact analysis skills

**Interactive Elements**:
- Multi-scanner result correlation via Blackboard
- Real-time risk scoring with Chart.js visualization
- NIS2/ZKB compliance mapping
- Security rating evolution tracking (A-F grades)

### Case 3: Quality Debt vs. Feature Velocity Trade-offs

**Domain**: Platform Engineering
**Lab Type**: Lean4
**Duration**: 90 minutes

**Scenario**: Make strategic decisions about technical debt vs. feature development under business pressure.

**Learning Objectives**:
- Master formal reasoning about trade-offs
- Learn quantitative quality assessment
- Practice business impact analysis
- Develop mathematical proof skills

**Interactive Elements**:
- Formal proof construction in Lean4
- Quality score tracking and velocity impact analysis
- Business risk quantification with confidence bounds
- Resource allocation optimization with mathematical validation

---

## Integration Points

### Prismatic Labs Integration

Academy cases execute through Labs sessions:

```elixir
# Start Academy case with Labs integration
{:ok, session_info} = PrismaticAcademy.start_case_session("user123", "osint-signal-synthesis")
# => %{
#   session_id: "academy_ABC123",
#   labs_session_id: "labs_456",
#   case_slug: "osint-signal-synthesis",
#   lab_type: "playbook"
# }

# Execute case logic through Labs
execution_data = %{
  "execution_type" => "template_render",
  "input_data" => %{
    "type" => "whois_analysis",
    "domain" => "suspicious-domain.example",
    "confidence_threshold" => 0.7
  }
}

{:ok, result} = PrismaticLabs.execute_in_session(session_info.labs_session_id, execution_data)

# Record evidence in Academy progress
evidence = %{
  "type" => "whois_analysis",
  "confidence" => 0.8,
  "findings" => result.output_data
}

{:ok, _} = PrismaticAcademy.record_evidence(session_info.session_id, evidence)
```

### Chart.js Integration

Real-time confidence and progress visualization:

```javascript
// Academy Chart.js hook for confidence evolution
export const AcademyConfidenceChart = {
  mounted() {
    this.chart = new Chart(this.el.getContext('2d'), {
      type: 'line',
      data: {
        labels: [],
        datasets: [{
          label: 'Confidence Level',
          data: [],
          borderColor: 'rgb(75, 192, 192)',
          backgroundColor: 'rgba(75, 192, 192, 0.2)',
          tension: 0.1
        }]
      },
      options: {
        responsive: true,
        plugins: {
          title: { display: true, text: 'Decision Confidence Evolution' }
        },
        scales: {
          y: { beginAtZero: true, max: 1.0 }
        }
      }
    });

    // Listen for evidence updates from Academy
    this.handleEvent("evidence_recorded", (evidence) => {
      this.updateChart(evidence);
    });
  },

  updateChart(evidence) {
    const confidence = evidence.confidence || 0.5;
    const timestamp = new Date().toLocaleTimeString();

    this.chart.data.labels.push(timestamp);
    this.chart.data.datasets[0].data.push(confidence);

    // Keep only last 20 data points for readability
    if (this.chart.data.labels.length > 20) {
      this.chart.data.labels.shift();
      this.chart.data.datasets[0].data.shift();
    }

    this.chart.update('none'); // Smooth animation
  }
}
```

### Swagger UI Integration

Each case provides API exploration playground:

```html
<!-- Case detail page with embedded Swagger UI -->
<div class="case-container grid grid-cols-1 lg:grid-cols-3 gap-6">
  <!-- Narrative Panel -->
  <div class="lg:col-span-2">
    <div class="prose prose-lg dark:prose-invert">
      <%= render_markdown(@case.narrative) %>
    </div>
  </div>

  <!-- Interactive Panels -->
  <div class="space-y-6">
    <!-- Labs Execution -->
    <div class="card">
      <h3 class="text-lg font-semibold mb-4">Interactive Execution</h3>
      <a href="/labs?session_id=<%= @session.labs_session_id %>&mode=academy"
         target="_blank"
         class="btn btn-primary">
        Open Labs Environment
      </a>
    </div>

    <!-- API Playground -->
    <div class="card">
      <h3 class="text-lg font-semibold mb-4">API Playground</h3>
      <iframe src="/api/v1/swagger#/academy"
              class="w-full h-64 border rounded"></iframe>
    </div>

    <!-- Confidence Chart -->
    <div class="card">
      <h3 class="text-lg font-semibold mb-4">Confidence Evolution</h3>
      <canvas id="confidence-chart"
              phx-hook="AcademyConfidenceChart"></canvas>
    </div>
  </div>
</div>
```

---

## Progress Tracking System

### Evidence-Based Learning

All progress tracked through evidence collection:

```elixir
# Evidence types by case
evidence_types = %{
  "osint-signal-synthesis" => [
    "signal_correlation",
    "confidence_assessment",
    "source_reliability",
    "decision_justification"
  ],
  "security-assessment-partial-data" => [
    "risk_correlation",
    "compliance_mapping",
    "business_impact",
    "scanner_reconciliation"
  ],
  "quality-velocity-tradeoffs" => [
    "formal_proof",
    "quantitative_analysis",
    "business_impact",
    "resource_optimization"
  ]
}

# Progress calculation
defp calculate_progress(evidence_collected, case_requirements) do
  required_types = case_requirements.evidence_types
  collected_types = evidence_collected |> Enum.map(& &1.type) |> Enum.uniq()

  type_coverage = length(collected_types) / length(required_types)
  evidence_quality = evidence_collected |> Enum.map(& &1.confidence) |> Enum.sum() / length(evidence_collected)

  overall_progress = (type_coverage * 0.6) + (evidence_quality * 0.4)
  min(overall_progress, 1.0)
end
```

### Real-Time Analytics

Platform-wide learning analytics:

```elixir
{:ok, analytics} = PrismaticAcademy.get_analytics()
# => %{
#   total_users: 1247,
#   total_sessions: 3891,
#   completion_rate: 0.78,
#   average_session_time: 2340,
#   cases_by_completion_rate: %{
#     "osint-signal-synthesis" => 0.82,
#     "security-assessment-partial-data" => 0.75,
#     "quality-velocity-tradeoffs" => 0.68
#   },
#   learning_effectiveness: %{
#     knowledge_retention_rate: 0.85,
#     skill_improvement_score: 7.2,
#     confidence_growth_rate: 0.12
#   }
# }
```

---

## Telemetry Integration

### Academy Events

All Academy operations emit telemetry events:

```elixir
# Session lifecycle events
[:prismatic_academy, :session, :created]
[:prismatic_academy, :session, :completed]

# Progress tracking events
[:prismatic_academy, :progress, :updated]
[:prismatic_academy, :evidence, :recorded]

# Case execution events
[:prismatic_academy, :case, :started]
[:prismatic_academy, :case, :completed]
```

### Metrics Collection

Key performance indicators tracked:

| Metric | Type | Description |
|--------|------|-------------|
| `academy.sessions.created` | Counter | New session starts |
| `academy.sessions.active` | Gauge | Currently active sessions |
| `academy.completion.rate` | Gauge | Overall completion percentage |
| `academy.evidence.confidence` | Histogram | Evidence confidence distribution |
| `academy.session.duration` | Histogram | Session length distribution |
| `academy.case.popularity` | Counter | Case selection frequency |

---

## Testing Strategy

### Test Coverage

```bash
# Run Academy tests
cd apps/prismatic_academy
mix test

# With coverage
mix test --cover

# Specific test types
mix test test/unit/          # Unit tests for modules
mix test test/integration/   # Integration tests with Labs
mix test test/api/           # API endpoint tests
```

### Test Structure

```elixir
# Unit tests
defmodule PrismaticAcademy.CaseTest do
  use ExUnit.Case

  test "lists all available cases" do
    {:ok, cases} = PrismaticAcademy.list_cases()
    assert length(cases) == 3
    assert Enum.all?(cases, &Map.has_key?(&1, :slug))
  end

  test "gets case by slug" do
    {:ok, case_config} = PrismaticAcademy.get_case("osint-signal-synthesis")
    assert case_config.title == "OSINT Signal Synthesis under Uncertainty"
    assert case_config.lab_type == "playbook"
  end
end

# Integration tests
defmodule PrismaticAcademy.SessionIntegrationTest do
  use ExUnit.Case

  test "complete case workflow" do
    # Start session
    {:ok, session} = PrismaticAcademy.start_case_session("user123", "osint-signal-synthesis")

    # Record evidence
    evidence = %{"type" => "whois_analysis", "confidence" => 0.8}
    {:ok, _} = PrismaticAcademy.record_evidence(session.session_id, evidence)

    # Complete session
    completion = %{final_confidence: 0.85, evidence_count: 5}
    {:ok, result} = PrismaticAcademy.complete_session(session.session_id, completion)

    assert result.completion_score >= 70
    assert is_binary(result.certification)
  end
end

# API tests (via Prismatic API)
defmodule PrismaticApiWeb.AcademyControllerTest do
  use PrismaticApiWeb.ConnCase

  test "GET /api/v1/academy/list_cases returns cases", %{conn: conn} do
    conn = get(conn, "/api/v1/academy/list_cases")
    assert %{"cases" => cases} = json_response(conn, 200)
    assert length(cases) == 3
  end

  test "POST /api/v1/academy/start_case_session creates session", %{conn: conn} do
    params = %{user_id: "user123", case_slug: "osint-signal-synthesis"}
    conn = post(conn, "/api/v1/academy/start_case_session", params)

    assert %{"session_id" => session_id, "labs_session_id" => _} = json_response(conn, 200)
    assert String.starts_with?(session_id, "academy_")
  end
end
```

---

## Deployment Integration

### Umbrella App Integration

Academy is automatically included in platform deployment:

```elixir
# mix.exs (umbrella root)
def deps do
  [
    {:prismatic_academy, in_umbrella: true},
    # ... other apps
  ]
end

# Academy endpoints auto-discovered by Prismatic API
# No additional deployment configuration required
```

### Database Integration

Academy uses existing platform storage:

```sql
-- Academy tables (added to prismatic_web migration)
CREATE TABLE academy_cases (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slug VARCHAR(255) UNIQUE NOT NULL,
  title VARCHAR(500) NOT NULL,
  description TEXT,
  metadata JSONB DEFAULT '{}',
  inserted_at TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE TABLE academy_progress (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL,
  case_id UUID NOT NULL REFERENCES academy_cases(id),
  status VARCHAR(50) NOT NULL DEFAULT 'not_started',
  progress_data JSONB DEFAULT '{}',
  evidence_count INTEGER DEFAULT 0,
  completion_percentage FLOAT DEFAULT 0.0,
  last_activity_at TIMESTAMP,
  started_at TIMESTAMP,
  completed_at TIMESTAMP,
  inserted_at TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP NOT NULL DEFAULT NOW(),

  UNIQUE(user_id, case_id)
);

CREATE TABLE academy_evidence_packs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL,
  case_id UUID NOT NULL REFERENCES academy_cases(id),
  session_id VARCHAR(255),
  evidence_type VARCHAR(100) NOT NULL,
  evidence_data JSONB NOT NULL,
  confidence FLOAT NOT NULL DEFAULT 0.5,
  recorded_at TIMESTAMP NOT NULL DEFAULT NOW()
);

-- Indexes for performance
CREATE INDEX idx_academy_progress_user_id ON academy_progress(user_id);
CREATE INDEX idx_academy_progress_case_id ON academy_progress(case_id);
CREATE INDEX idx_academy_evidence_user_case ON academy_evidence_packs(user_id, case_id);
CREATE INDEX idx_academy_evidence_type ON academy_evidence_packs(evidence_type);
```

---

## Success Metrics & Monitoring

### Technical Metrics

| Metric | Target | Current Status |
|--------|--------|---------------|
| API Response Time | <100ms | ✅ Auto-discovery optimized |
| Labs Integration | Session creation <2s | ✅ OTP process spawning |
| Chart Updates | Real-time <1s | ✅ LiveView + telemetry |
| Mobile Responsive | All screen sizes | ✅ TailwindCSS + Flowbite |

### Business Metrics

| Metric | Target | Measurement |
|--------|--------|-------------|
| User Engagement | >10 min per case | Evidence collection tracking |
| Completion Rate | >70% | Session completion analytics |
| Knowledge Retention | Measurable improvement | Pre/post case assessments |
| Self-Promotion | Organic sharing | Certification sharing rates |

### Platform Metrics

| Metric | Requirement | Implementation |
|--------|-------------|----------------|
| Dogfood Compliance | 100% API usage | ✅ Zero direct database access |
| Evidence Quality | All claims backed | ✅ Evidence pack integration |
| Quality Gates | Zero warnings | ✅ Mix aliases + test coverage |
| Documentation | Auto-generated API docs | ✅ OpenAPI 3.0 via Prismatic API |

---

## Future Enhancements

### Phase 2: Advanced Interactivity (Weeks 2-3)

- **Iframe Labs Embedding**: Deep integration without page navigation
- **Advanced Chart Types**: Risk matrices, correlation heatmaps, decision trees
- **Social Learning**: User activity feeds, peer comparison, collaborative cases
- **Adaptive Difficulty**: Dynamic case complexity based on user performance

### Phase 3: Production Features (Weeks 4-6)

- **Case Authoring Tools**: UI for creating new cases without code
- **Analytics Dashboard**: Instructor view with class performance analytics
- **Certification System**: Formal completion certificates with blockchain verification
- **Enterprise Integration**: SSO, LMS integration, custom branding

### Phase 4: AI Enhancement (Future)

- **Personalized Learning Paths**: AI-driven case recommendations
- **Intelligent Tutoring**: Real-time hints and guidance during case execution
- **Automated Case Generation**: AI-created cases from real platform scenarios
- **Predictive Analytics**: Early identification of learning difficulties

---

## Links

| Category | Link | Description |
|----------|------|-------------|
| **Platform** | [Main CLAUDE.md](../../CLAUDE.md) | Platform overview |
| **API Integration** | [Prismatic API](../prismatic_api/CLAUDE.md) | Auto-introspecting REST gateway |
| **Labs Integration** | [Prismatic Labs](../prismatic_labs/CLAUDE.md) | Interactive execution environment |
| **UI Integration** | [Prismatic Web](../prismatic_web/CLAUDE.md) | LiveView interface foundation |
| **Architecture** | [Terrain Analysis](../../.claude/session-context/2026-02-07-academy-terrain-analysis-and-architecture.md) | Implementation design |
| **AIAD Standard** | [AIAD README](../../.aiad/README.md) | Development framework |
| **Agent Registry** | [Agent Registry](../../.claude/AGENT_REGISTRY.md) | 434 platform agents |
| **Command Registry** | [Command Registry](../../.claude/COMMAND_REGISTRY.md) | 213 platform commands |

---

## Troubleshooting

### Common Issues

#### Academy Endpoints Not Appearing in API

```bash
# Verify Academy app is loaded
iex -S mix
iex> Application.loaded_applications() |> Enum.find(&(elem(&1, 0) == :prismatic_academy))

# Force API rescan
curl -X POST http://localhost:4004/api/v1/admin/rescan
```

#### Labs Integration Failures

```bash
# Check Labs service availability
curl http://localhost:4000/labs/health

# Verify session creation
mix test apps/prismatic_academy/test/integration/
```

#### Chart.js Not Updating

```javascript
// Check telemetry event subscription
this.handleEvent("evidence_recorded", (data) => {
  console.log("Evidence received:", data);
  this.updateChart(data);
});

// Verify Chart.js initialization
if (!this.chart) {
  console.error("Chart.js not initialized");
}
```

#### Progress Not Persisting

```elixir
# Check GenServer status
GenServer.call(PrismaticAcademy.ProgressTracker, {:get_user_progress, "user123"})

# Verify telemetry events
:telemetry.list_handlers([:prismatic_academy])
```

---

**Built with precision. Engineered for learning. Ready for transformation.**

**ARCHER SUPREME Mission: Academy MVP Complete**
*Version 1.0.0 | API-First Dogfood Architecture | 2026-02-07*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
