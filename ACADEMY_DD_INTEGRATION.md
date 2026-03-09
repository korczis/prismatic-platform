# Academy-DD Integration Bridge

**Built to create exponential learning value by connecting Academy learning topics with DD investigation workflows.**

---

## Overview

The Academy-DD Integration Bridge connects Prismatic Academy's interactive learning platform with DD (Due Diligence) investigation workflows, creating exponential learning value through bidirectional correlation and unified progress tracking.

### Key Integration Points

| Academy System | DD System | Integration Value |
|----------------|-----------|-------------------|
| **OSINT Topics** | **Person/Domain Investigations** | Academy OSINT skills → DD investigation effectiveness |
| **Security Topics** | **Threat Assessment Cases** | Academy threat hunting → DD security analysis |
| **Decision Science** | **Case Methodology** | Academy frameworks → DD structured decision making |
| **Progress Tracking** | **Investigation Success** | Unified learning-to-investigation correlation |

### Created Modules

| Module | Location | Purpose |
|--------|----------|---------|
| `PrismaticAcademy.DdIntegration` | `apps/prismatic_academy/lib/prismatic_academy/dd_integration.ex` | Academy → DD integration logic |
| `PrismaticDd.AcademyIntegration` | `apps/prismatic_dd/lib/prismatic_dd/academy_integration.ex` | DD → Academy integration logic |
| `PrismaticAcademy.UnifiedProgressTracker` | `apps/prismatic_academy/lib/prismatic_academy/unified_progress_tracker.ex` | Cross-system progress tracking |
| `PrismaticWeb.Academy.IntegrationLive` | `apps/prismatic_web/lib/prismatic_web/live/academy/integration_live.ex` | Integration dashboard UI |

---

## Integration Architecture

### Bidirectional Flow

```
Academy Learning ←→ DD Integration Bridge ←→ DD Investigation
     ↓                        ↓                       ↓
  Topic Progress      Unified Progress         Case Progress
     ↓                        ↓                       ↓
  Evidence Collection  Cross-System Evidence   Investigation Findings
     ↓                        ↓                       ↓
  Skill Development    Learning Correlation    Investigation Success
```

### Core Integration Functions

#### Academy → DD Integration (`PrismaticAcademy.DdIntegration`)

```elixir
# Get DD cases relevant to Academy topic
{:ok, cases} = DdIntegration.get_relevant_cases("osint-signal-synthesis")

# Get unified progress across both systems
{:ok, progress} = DdIntegration.get_unified_progress(user_id)

# Start integrated learning-investigation session
{:ok, session} = DdIntegration.start_integrated_session(user_id, topic_slug, case_id)

# Record cross-system evidence
{:ok, insights} = DdIntegration.record_cross_system_evidence(session_id, evidence, :academy)
```

#### DD → Academy Integration (`PrismaticDd.AcademyIntegration`)

```elixir
# Get Academy recommendations for DD case
{:ok, topics} = AcademyIntegration.get_learning_recommendations(case_id)

# Analyze skill gaps from investigation challenges
{:ok, analysis} = AcademyIntegration.analyze_skill_gaps(case_id, user_id)

# Create learning path for investigation type
{:ok, path} = AcademyIntegration.create_learning_path(:person_investigation, :intermediate)

# Get effectiveness metrics
{:ok, metrics} = AcademyIntegration.get_effectiveness_metrics(user_id)
```

#### Unified Progress Tracking (`PrismaticAcademy.UnifiedProgressTracker`)

```elixir
# Comprehensive unified progress
{:ok, progress} = UnifiedProgressTracker.get_unified_progress(user_id, detail_level: :comprehensive)

# Learning effectiveness analysis
{:ok, effectiveness} = UnifiedProgressTracker.analyze_learning_effectiveness(user_id)

# Adaptive recommendations
{:ok, recommendations} = UnifiedProgressTracker.get_adaptive_recommendations(user_id)

# Create unified session
{:ok, session} = UnifiedProgressTracker.create_unified_session(user_id, options)
```

---

## Topic-Case Mapping System

### Investigation Type Mappings

| DD Investigation Type | Relevant Academy Categories | Specific Topics |
|----------------------|---------------------------|-----------------|
| **Person Investigation** | `:osint`, `:security` | `osint-signal-synthesis`, `social-media-osint`, `network-intelligence-gathering` |
| **Company Investigation** | `:osint`, `:compliance`, `:formal_methods` | `osint-signal-synthesis`, `compliance-automation-framework`, `multi-criteria-aggregation` |
| **Domain Investigation** | `:osint`, `:security`, `:engineering` | `osint-signal-synthesis`, `advanced-threat-hunting`, `api-security-analysis` |
| **Threat Assessment** | `:security`, `:ai` | `advanced-threat-hunting`, `ai-ml-security-defense`, `uncertainty-quantification` |
| **Compliance Audit** | `:compliance`, `:formal_methods` | `compliance-automation-framework`, `decision-integrity`, `multi-criteria-aggregation` |

### Skill Transfer Matrix

| Academy Skill Category | DD Investigation Capabilities |
|------------------------|------------------------------|
| `source_correlation` | `:osint_effectiveness`, `:evidence_quality` |
| `identity_verification` | `:entity_accuracy`, `:false_positive_reduction` |
| `social_network_analysis` | `:relationship_discovery`, `:influence_assessment` |
| `regulatory_analysis` | `:compliance_accuracy`, `:risk_assessment` |
| `financial_investigation` | `:transaction_analysis`, `:asset_discovery` |
| `technical_analysis` | `:infrastructure_understanding`, `:vulnerability_assessment` |
| `threat_modeling` | `:risk_prediction`, `:attack_vector_identification` |
| `behavioral_analysis` | `:pattern_recognition`, `:anomaly_detection` |

---

## Enhanced Academy Topics

Updated Academy topics now include DD case references:

### OSINT Signal Synthesis

```elixir
interconnections: %{
  # ... existing interconnections ...
  dd_cases: [
    "person-investigation-conflicting-sources",
    "domain-threat-assessment",
    "multi-source-entity-correlation"
  ],
  dd_investigation_types: [
    :person_investigation,
    :domain_investigation,
    :threat_assessment
  ]
}
```

### Advanced Threat Hunting

```elixir
interconnections: %{
  # ... existing interconnections ...
  dd_cases: [
    "apt-threat-assessment",
    "insider-threat-investigation",
    "nation-state-attribution-case",
    "advanced-persistent-threat-hunting"
  ],
  dd_investigation_types: [
    :threat_assessment,
    :security_audit,
    :incident_investigation,
    :attribution_analysis
  ]
}
```

---

## Integration Dashboard

**Route**: `/academy/integration`

### Dashboard Features

#### Unified Progress View

- **Integration Score**: Overall learning-to-investigation correlation (0-100%)
- **Academy Progress**: Completed topics, in-progress learning, total evidence
- **DD Progress**: Total cases, completed investigations, active cases
- **Performance Metrics**: Learning velocity, investigation efficiency

#### Topic-Case Mapping

- **Academy Topics**: Interactive list with category/difficulty/duration
- **Related DD Cases**: Dynamic case suggestions based on topic selection
- **Relevance Scoring**: Learning value and case relevance indicators

#### Adaptive Recommendations

- **Personalized Suggestions**: Academy topics, DD cases, skill focus areas
- **Priority Levels**: High/medium/low priority with benefit estimates
- **Time Investment**: Estimated duration and success probability
- **Prerequisites**: Automated prerequisite checking and progress filtering

#### Active Integration Sessions

- **Session Management**: Create and monitor integrated learning-investigation sessions
- **Cross-System Evidence**: Record evidence that applies to both Academy and DD
- **Real-Time Correlation**: Live metrics showing Academy-DD performance correlation
- **Evidence Tracking**: Cross-reference evidence between learning and investigation

### Dashboard Components

```elixir
# Overview View
<.render_overview assigns={assigns} />

# Correlations View (future)
<.render_correlations assigns={assigns} />

# Sessions View (future)
<.render_sessions assigns={assigns} />
```

---

## Unified Progress Tracking

### Progress Analytics

The `UnifiedProgressTracker` provides comprehensive analytics:

#### Integration Metrics

- **Overall Score**: Learning-investigation correlation strength
- **Learning Velocity**: Topics completed per hour
- **Investigation Efficiency**: Normalized investigation success rate
- **Skill Transfer Rate**: How Academy skills translate to DD success
- **Correlation Strength**: Statistical correlation between learning and investigation performance

#### Performance Trends

- **Learning Trajectory**: Direction and velocity of skill development
- **Investigation Success**: DD case completion rates and quality
- **Bottleneck Analysis**: Identification of learning/investigation constraints
- **Strength Analysis**: Areas of exceptional performance

#### Adaptive Recommendations

```elixir
# Example recommendation structure
%{
  type: :academy_topic,
  priority: :high,
  title: "Social Media OSINT",
  description: "Enhance person investigation skills through advanced social media analysis",
  estimated_benefit: 0.85,
  time_investment: 50,
  prerequisites_met: true,
  success_probability: 0.78
}
```

---

## Cross-System Evidence

### Evidence Recording

Evidence from Academy exercises can contribute to DD case intelligence:

```elixir
evidence = %{
  type: "osint_correlation",
  confidence: 0.85,
  findings: %{
    domain: "suspicious.example",
    correlation_score: 0.8,
    source_reliability: 0.9
  }
}

{:ok, insights} = DdIntegration.record_cross_system_evidence(
  session_id,
  evidence,
  :academy
)
```

### Evidence Analysis

Cross-system evidence receives relevance analysis:

```elixir
insights = %{
  academy_relevance: 0.7,  # How this evidence applies to Academy learning
  dd_relevance: 0.8,       # How this evidence applies to DD investigation
  cross_system_insights: %{
    skill_reinforcement: "Evidence demonstrates practical application of OSINT correlation techniques",
    investigation_value: "Correlation methodology can be applied to similar domain investigations"
  }
}
```

---

## Testing Infrastructure

### Integration Test Coverage

Created comprehensive test suite in `apps/prismatic_academy/test/integration/academy_dd_integration_test.exs`:

```elixir
describe "Academy-DD Integration Bridge" do
  test "get_relevant_cases/2 returns DD cases for Academy topics"
  test "get_learning_recommendations/2 returns Academy topics for DD cases"
  test "get_unified_progress/1 combines Academy and DD progress"
  test "start_integrated_session/4 creates cross-system sessions"
  test "analyze_skill_gaps/3 identifies learning opportunities"
  test "create_learning_path/3 builds Academy paths for DD investigation types"
  test "cross-system evidence recording works bidirectionally"
end

describe "UnifiedProgressTracker Integration" do
  test "get_unified_progress/2 provides comprehensive progress analysis"
  test "analyze_learning_effectiveness/2 calculates correlation metrics"
  test "get_adaptive_recommendations/2 provides personalized suggestions"
  test "create_unified_session/2 manages cross-system sessions"
  test "get_dashboard_analytics/0 provides platform-wide metrics"
end

describe "Topic-Case Mapping Integration" do
  test "OSINT topics map to person/domain investigations"
  test "Security topics map to threat assessment cases"
  test "DD investigation types suggest appropriate Academy topics"
end
```

---

## Usage Examples

### Scenario 1: OSINT Learning Enhanced by DD Cases

```elixir
# Student starts OSINT Signal Synthesis topic
{:ok, cases} = DdIntegration.get_relevant_cases("osint-signal-synthesis")
# Returns: person investigation cases with conflicting sources

# Student practices OSINT skills on real DD case
{:ok, session} = DdIntegration.start_integrated_session(
  user_id,
  "osint-signal-synthesis",
  "person-investigation-conflicting-sources"
)

# Evidence from Academy exercise contributes to DD case
evidence = %{type: "source_correlation", confidence: 0.8, findings: %{...}}
{:ok, insights} = DdIntegration.record_cross_system_evidence(session.integration_session_id, evidence, :academy)
```

### Scenario 2: DD Investigation Drives Learning Path

```elixir
# Investigator starts complex person investigation case
{:ok, recommendations} = AcademyIntegration.get_learning_recommendations(case_id)
# Returns: Social Media OSINT, Network Intelligence Gathering topics

# System identifies skill gaps
{:ok, analysis} = AcademyIntegration.analyze_skill_gaps(case_id, user_id)
# Returns: social network analysis, identity verification gaps

# System creates targeted learning path
{:ok, path} = AcademyIntegration.create_learning_path(:person_investigation, :intermediate)
# Returns: Structured progression through relevant Academy topics
```

### Scenario 3: Unified Progress Analytics

```elixir
# Get comprehensive progress analysis
{:ok, progress} = UnifiedProgressTracker.get_unified_progress(
  user_id,
  detail_level: :comprehensive,
  include_predictions: true
)

# Analyze learning effectiveness correlation
{:ok, effectiveness} = UnifiedProgressTracker.analyze_learning_effectiveness(user_id)
# Returns: 0.75 correlation score, bottlenecks in technical analysis, strengths in OSINT

# Get adaptive recommendations
{:ok, recommendations} = UnifiedProgressTracker.get_adaptive_recommendations(
  user_id,
  focus: :integration,
  time_available: 120
)
# Returns: Mix of Academy topics and DD cases optimized for skill gaps
```

---

## Future Enhancements

### Phase 2: Advanced Integration

- **Real-Time Correlation Visualization**: Live charts showing learning-investigation correlation
- **Predictive Analytics**: AI-driven predictions of investigation success based on Academy progress
- **Automated Learning Path Adjustment**: Dynamic path optimization based on investigation challenges
- **Cross-System Collaboration**: Multi-user integrated sessions with shared workspaces

### Phase 3: Intelligence Fusion

- **OSINT Tool Integration**: Direct Academy-DD-OSINT tool workflow orchestration
- **Evidence Chain Analysis**: Track evidence flow from Academy learning → DD investigation → OSINT validation
- **Skill Certification**: Formal certification based on integrated Academy-DD performance
- **Enterprise Analytics**: Organization-wide learning-investigation effectiveness dashboards

---

## Impact and Value

### Exponential Learning Value

The integration creates **exponential learning value** through:

1. **Practical Application**: Academy learning immediately applied to real DD cases
2. **Skill Reinforcement**: DD investigation challenges drive targeted Academy learning
3. **Evidence Correlation**: Cross-system evidence validates and reinforces learning
4. **Performance Optimization**: Unified analytics identify and address skill gaps
5. **Adaptive Pathways**: Personalized learning paths based on investigation needs

### Measurable Outcomes

- **Learning Effectiveness**: Correlation between Academy progress and DD investigation success
- **Skill Transfer**: Academy skills directly applicable to DD investigations
- **Investigation Quality**: DD case outcomes enhanced by systematic Academy learning
- **Time Efficiency**: Optimized learning paths reduce time to investigation proficiency
- **Evidence Quality**: Cross-system evidence validation improves overall intelligence quality

---

## Technical Implementation Details

### OTP Supervision Tree

```elixir
PrismaticAcademy.Application
├── PrismaticAcademy.TopicRegistry
├── PrismaticAcademy.InterconnectionEngine
├── PrismaticAcademy.ProgressTracker
├── PrismaticAcademy.SessionManager
├── PrismaticAcademy.Telemetry
└── PrismaticAcademy.UnifiedProgressTracker  # NEW
```

### ETS Tables

| Table | Purpose | Data |
|-------|---------|------|
| `:unified_progress_sessions` | Active integration sessions | Session state, cross-evidence |
| `:unified_progress_data` | User progress cache | Correlation metrics, analytics |
| `:learning_correlation_cache` | Correlation analysis cache | Performance correlations |

### Telemetry Events

```elixir
# Integration events
[:prismatic_academy, :unified_progress, :initialized]
[:prismatic_academy, :unified_progress, :cross_evidence_recorded]

# Academy events
[:prismatic_academy, :session, :created]
[:prismatic_academy, :evidence, :recorded]

# DD events
[:prismatic_dd, :investigation, :started]
[:prismatic_dd, :case, :completed]
```

### API Auto-Discovery

All integration functions are automatically exposed via Prismatic API:

```http
# Academy-DD Integration endpoints
GET /api/v1/academy/get_relevant_cases?topic_slug=osint-signal-synthesis
POST /api/v1/academy/start_integrated_session
POST /api/v1/academy/record_cross_system_evidence

# DD-Academy Integration endpoints
GET /api/v1/dd/get_learning_recommendations?case_id=123
POST /api/v1/dd/analyze_skill_gaps
POST /api/v1/dd/create_learning_path

# Unified Progress endpoints
GET /api/v1/academy/get_unified_progress?user_id=123
GET /api/v1/academy/analyze_learning_effectiveness?user_id=123
GET /api/v1/academy/get_adaptive_recommendations?user_id=123
```

---

## Links and Resources

| Category | Link | Description |
|----------|------|-------------|
| **Academy** | [Academy CLAUDE.md](apps/prismatic_academy/CLAUDE.md) | Academy architecture and topics |
| **DD** | [DD CLAUDE.md](apps/prismatic_dd/CLAUDE.md) | DD pipeline and investigation workflows |
| **Web Interface** | [Web CLAUDE.md](apps/prismatic_web/CLAUDE.md) | Integration dashboard and UI |
| **Platform** | [Main CLAUDE.md](CLAUDE.md) | Platform overview and architecture |
| **Integration Test** | [Integration Test](apps/prismatic_academy/test/integration/academy_dd_integration_test.exs) | Comprehensive test suite |

---

**Built with precision. Engineered for exponential learning value. Ready for transformation.**

*Academy-DD Integration Bridge | 2026-03-08 | Exponential Learning Through Investigation Practice*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/)