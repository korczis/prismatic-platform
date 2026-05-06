
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/focus`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /focus - Command Specification

**Command**: `/focus` **Agent**: `strategic-command` **Category**: strategic-planning **Priority**:
normal

## Description

Strategic focus workflow for complex architectural challenges with deep analysis and decision
framework for mission-critical strategic decisions

## Command Specification

`command-spec yaml command-spec: id: "focus" name: "/focus" version: "1.0.0" agent: "strategic-command" invocation: prefix: "/" argument_hint: "[CHALLENGE-DESCRIPTION]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, Grep, Glob, Bash] parameters: - name: "arg1" position: 1 required: true type: "string" - name: "arg450" position: 450 required: false type: "string" - name: "arg500" position: 500 required: false type: "string" metadata: category: "strategic-planning" priority: "normal" source: ".claude/commands/focus.md" migrated_at: "2025-11-13T20:11:28.007404Z" migration_tool: "strategic-command-migrator" aiad_version: "1.0.0"`

## Agent Association

This command invokes the **strategic-command** agent, which provides: - Strategic execution
capabilities - Expert domain knowledge - Coordinated multi-agent workflows - Quality-assured
deliverables

## Parameters

- **$1** (arg1): (required) - **$450** (arg450): (optional) - **$500** (arg500): (optional)

## Original Documentation

# 🎯 /focus - Strategic Focus Command

| Attribute | Value | |-----------|-------| | **Classification** | STRATEGIC FOCUS | | **Operational
Authority** | Strategic Intelligence Authority | | **Mission Type** | Complex Challenge Resolution |
| **Auto-Routing** | INTELLIGENT EXPERT DISCOVERY | | **Output** | STRATEGIC ANALYSIS + DECISION
FRAMEWORK |

Strategic focus workflow for complex architectural and business challenges requiring deep analysis
and strategic decision-making.

## Mission Parameters

| Parameter | Value | |-----------|-------| | **Challenge Description** | $1 (complex problem
requiring strategic focus) | | **Agent Discovery** | AUTOMATIC (strategic + domain experts) | |
**Analysis Depth** | COMPREHENSIVE (multi-perspective analysis) | | **Decision Framework** |
STRATEGIC (long-term impact consideration) | | **Output Format** | Strategic brief, options
analysis, roadmap |

## Command Workflow


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```
USER INPUT: /focus "storage adapter architecture decision"
    ↓
PHASE 1: CHALLENGE DECONSTRUCTION
    ├── Parse complex challenge
    ├── Identify stakeholder concerns
    ├── Map business impact
    ├── Define success criteria
    └── Scope strategic boundaries
    ↓
PHASE 2: STRATEGIC TEAM ASSEMBLY
    ├── Discover strategic experts
    ├── Select domain specialists
    ├── Include business advisors
    ├── Add technical authorities
    └── Form strategic council
    ↓
PHASE 3: DEEP ANALYSIS EXECUTION
    ├── Multi-perspective analysis
    ├── Strategic option generation
    ├── Risk/opportunity assessment
    ├── Resource requirement analysis
    └── Competitive landscape review
    ↓
PHASE 4: FOCUS FRAMEWORK DEVELOPMENT
    ├── Decision criteria definition
    ├── Option evaluation matrix
    ├── Strategic trade-off analysis
    ├── Recommendation synthesis
    └── Focus decision rationale
    ↓
PHASE 5: STRATEGIC VALIDATION
    ├── Stakeholder perspective review
    ├── Implementation feasibility check
    ├── Resource availability validation
    ├── Timeline reality assessment
    └── Risk mitigation planning
    ↓
PHASE 6: IMPLEMENTATION ROADMAP
    ├── Strategic phases definition
    ├── Milestone identification
    ├── Resource allocation plan
    ├── Success metrics definition
    └── Deliverable: Strategic focus package
```

## Agent Discovery Algorithm

**Strategic Focus Team Selection**:

1. **Strategic Expertise** (50%): - Always include: prismatic-guru (strategic lead) - Business
strategy → strategic advisors - Technical strategy → consolidation-architect - Product strategy →
product experts

2. **Domain Matching** (30%): - "storage" → storage-architecture-expert, database-core-specialist -
"performance" → backend-performance-engineer - "integration" → legacy-integration-specialist -
"security" → security specialists

3. **Cross-Functional Perspectives** (20%): - Business impact → business analysts - User experience
→ UX specialists - Operational impact → devops experts - Financial impact → cost analysis experts

## Strategic Focus Methodologies

### 1. Challenge Deconstruction Framework

```typescript
interface StrategicChallenge {
  problem: {
    core_issue: string;
    symptoms: string[];
    root_causes: string[];
    dependencies: string[];
  };

  stakeholders: {
    primary: {
      name: string;
      concerns: string[];
      success_criteria: string[];
      influence_level: "high" | "medium" | "low";
    }[];
    secondary: {
      name: string;
      impact: string;
      requirements: string[];
    }[];
  };

  constraints: {
    technical: string[];
    business: string[];
    timeline: string[];
    resource: string[];
    regulatory: string[];
  };

  success_metrics: {
    business: string[];
    technical: string[];
    user: string[];
    operational: string[];
  };
}
```

### 2. Strategic Options Framework

```elixir
defmodule PrismaticFocus.OptionsFramework do
  @moduledoc """
  Strategic options analysis and evaluation framework
  """

  def generate_strategic_options(challenge) do
    base_options = [
      # Conservative approach
      %{
        name: "Incremental Evolution",
        approach: :conservative,
        description: "Gradual improvement of current solution",
        timeline: "3-6 months",
        risk: :low,
        innovation: :low,
        resource_requirement: :medium
      },

      # Balanced approach
      %{
        name: "Strategic Enhancement",
        approach: :balanced,
        description: "Significant improvement with controlled risk",
        timeline: "6-12 months",
        risk: :medium,
        innovation: :medium,
        resource_requirement: :high
      },

      # Aggressive approach
      %{
        name: "Revolutionary Change",
        approach: :aggressive,
        description: "Complete reimagining of the solution",
        timeline: "12-18 months",
        risk: :high,
        innovation: :high,
        resource_requirement: :very_high
      }
    ]

    # Customize options based on challenge specifics
    customize_options_for_challenge(base_options, challenge)
  end

  def evaluate_options(options, criteria) do
    Enum.map(options, fn option ->
      scores = Enum.map(criteria, fn criterion ->
        score = calculate_option_score(option, criterion)
        weighted_score = score * criterion.weight
        {criterion.name, score, weighted_score}
      end)

      total_score = Enum.sum(Enum.map(scores, fn {_, _, weighted} -> weighted end))

      %{
        option: option,
        scores: scores,
        total_score: total_score,
        ranking: :unranked  # Will be set after all options evaluated
      }
    end)
    |> Enum.sort_by(& &1.total_score, :desc)
    |> add_rankings()
  end
end
```

## Strategic Analysis Examples

### Example 1: Storage Adapter Architecture Decision

```bash
/focus "storage adapter architecture decision"
```

**Challenge Deconstruction**:

**Core Issue**: Need to choose optimal storage architecture for multi-tenant platform with varying
performance and isolation requirements.

**Stakeholders**: - Engineering team (implementation complexity) - Product team (feature
flexibility) - Security team (data isolation) - Operations team (maintenance burden) - Business team
(cost optimization)

**Strategic Options Generated**:

**Option 1: Single Database with Row-Level Security**

```elixir
# Strategic Analysis
%{
  approach: :conservative,
  business_impact: %{
    cost: :low,              # Single database instance
    time_to_market: :fast,   # Quickest implementation
    scalability: :medium,    # Limited by single DB
    flexibility: :low        # Hard to customize per tenant
  },
  technical_impact: %{
    complexity: :low,        # Simple to implement
    maintenance: :low,       # Single system to maintain
    performance: :medium,    # Shared resources
    security: :medium        # RLS provides isolation
  },
  risks: [
    "Data leakage through query bugs",
    "Limited tenant customization",
    "Performance impact from complex RLS queries",
    "Scaling limitations as tenant count grows"
  ],
  opportunities: [
    "Fastest time to market",
    "Lowest infrastructure cost",
    "Simplest operational model",
    "Easy to implement initially"
  ]
}
```

**Option 2: Schema-per-Tenant**

```elixir
# Strategic Analysis
%{
  approach: :balanced,
  business_impact: %{
    cost: :medium,           # Moderate infrastructure needs
    time_to_market: :medium, # More complex implementation
    scalability: :high,      # Scales well with tenants
    flexibility: :high       # High tenant customization
  },
  technical_impact: %{
    complexity: :medium,     # Schema management complexity
    maintenance: :medium,    # Multiple schemas to manage
    performance: :high,      # Good isolation, performance
    security: :high          # Strong schema-level isolation
  },
  risks: [
    "Migration complexity across schemas",
    "Connection pool management",
    "Backup/restore complexity",
    "Monitoring across multiple schemas"
  ],
  opportunities: [
    "Strong tenant isolation",
    "Good performance characteristics",
    "Tenant-specific optimizations",
    "Regulatory compliance friendly"
  ]
}
```

**Option 3: Database-per-Tenant**

```elixir
# Strategic Analysis
%{
  approach: :aggressive,
  business_impact: %{
    cost: :high,             # High infrastructure cost
    time_to_market: :slow,   # Complex implementation
    scalability: :very_high, # Unlimited tenant scaling
    flexibility: :very_high  # Maximum customization
  },
  technical_impact: %{
    complexity: :high,       # Complex infrastructure
    maintenance: :high,      # Many databases to manage
    performance: :very_high, # Dedicated resources
    security: :very_high     # Maximum isolation
  },
  risks: [
    "High operational complexity",
    "Expensive infrastructure costs",
    "Complex monitoring and alerting",
    "Database proliferation management"
  ],
  opportunities: [
    "Ultimate tenant isolation",
    "Independent scaling per tenant",
    "Maximum performance optimization",
    "Enterprise-grade security"
  ]
}
```

**Decision Matrix**:

```
Criteria              | Weight | RLS  | Schema | DB-per-Tenant
                     |        |      |        |
Security             |   25%  |  6   |   8    |      10
Performance          |   20%  |  7   |   8    |      10
Cost Efficiency      |   20%  |  10  |   7    |       3
Implementation Time  |   15%  |  10  |   6    |       3
Maintenance Burden   |   10%  |  9   |   7    |       4
Scalability          |   10%  |  6   |   8    |      10
                     |        |      |        |
Weighted Score       |        | 7.4  |  7.2   |      6.8
```

**Strategic Recommendation**: **Schema-per-Tenant** approach - Balances security, performance, and
complexity - Provides strong tenant isolation without extreme cost - Scalable architecture that can
evolve - Good regulatory compliance positioning

---

### Example 2: Legacy System Migration Strategy

```bash
/focus "legacy system migration strategy"
```

**Challenge Deconstruction**:

**Core Issue**: 5 legacy systems need consolidation into unified platform, but business cannot
afford extended downtime.

**Strategic Options**:

**Option 1: Big Bang Migration** - Migrate all systems simultaneously over weekend - High risk but
fastest transition - Requires extensive testing and rollback plans

**Option 2: Strangler Fig Pattern** - Gradually replace legacy functionality - New features built in
new system - Legacy systems slowly decommissioned - Lower risk but longer timeline

**Option 3: Anti-Corruption Layer Approach** - Build integration layer between old and new - Gradual
data migration with dual-write - Allows feature-by-feature migration - Balanced risk and timeline

**Strategic Analysis Results**:

```markdown
# Strategic Focus Decision: Legacy Migration Strategy

## Executive Summary
After comprehensive analysis, recommend **Strangler Fig Pattern** with phased approach over 18 months.

## Decision Rationale

### Business Factors
1. **Risk Tolerance**: Low - cannot afford major outages
2. **Budget Constraints**: Limited - prefer operational efficiency gains to fund migration
3. **Feature Velocity**: High - need to continue shipping features during migration
4. **Competitive Pressure**: Medium - have 18-month window before competitive threat

### Technical Factors
1. **Legacy System Coupling**: High - systems heavily interdependent
2. **Data Complexity**: High - complex data relationships and transformations
3. **Team Experience**: Medium - team has some migration experience
4. **Testing Capability**: Medium - good test coverage but limited staging environment

### Recommendation: Strangler Fig Pattern

**Implementation Phases**:

Phase 1 (Months 1-3): Foundation
- Build new platform core
- Implement authentication migration
- Establish monitoring and observability

Phase 2 (Months 4-9): Core Features
- Migrate user management
- Migrate content management
- Migrate basic workflows

Phase 3 (Months 10-15): Advanced Features
- Migrate reporting systems
- Migrate integrations
- Migrate analytics

Phase 4 (Months 16-18): Completion
- Migrate remaining edge cases
- Decommission legacy systems
- Optimize and consolidate

**Success Metrics**:
- Zero business-impacting outages
- 25% reduction in operational costs by end
- 50% improvement in feature velocity
- 90% reduction in technical debt
```

---

### Example 3: Performance Optimization Approach

```bash
/focus "performance optimization approach"
```

**Challenge**: System experiencing 300% growth but performance degrading. Need strategic approach to
optimization.

**Strategic Options Analysis**:

**Option 1: Horizontal Scaling (Scale Out)**

```elixir
# Strategic Assessment
%{
  investment: %{
    upfront_cost: :high,      # Infrastructure costs
    ongoing_cost: :high,      # Operational overhead
    implementation_time: :fast # Can implement quickly
  },
  benefits: %{
    scalability: :excellent,  # Linear scaling possible
    reliability: :excellent,  # Better fault tolerance
    flexibility: :good        # Can scale specific components
  },
  challenges: [
    "Increased operational complexity",
    "Data consistency challenges",
    "Load balancing complexity",
    "Higher infrastructure costs"
  ]
}
```

**Option 2: Vertical Scaling + Optimization (Scale Up)**

```elixir
# Strategic Assessment
%{
  investment: %{
    upfront_cost: :medium,    # Better hardware
    ongoing_cost: :low,       # Lower operational cost
    implementation_time: :medium # Optimization takes time
  },
  benefits: %{
    scalability: :limited,    # Hardware limits
    reliability: :good,       # Simpler architecture
    flexibility: :limited     # Less flexible scaling
  },
  challenges: [
    "Limited scaling ceiling",
    "Single points of failure",
    "Optimization complexity",
    "Hardware upgrade costs"
  ]
}
```

**Option 3: Hybrid Architecture (Scale Smart)**

```elixir
# Strategic Assessment
%{
  investment: %{
    upfront_cost: :high,      # Architecture redesign
    ongoing_cost: :medium,    # Balanced approach
    implementation_time: :slow # Complex implementation
  },
  benefits: %{
    scalability: :excellent,  # Best of both approaches
    reliability: :excellent,  # Redundancy + optimization
    flexibility: :excellent   # Multiple scaling strategies
  },
  challenges: [
    "Complex architecture design",
    "Requires deep expertise",
    "Longer implementation time",
    "Higher initial investment"
  ]
}
```

**Strategic Decision Framework**:

```markdown
# Performance Optimization Strategy Decision

## Current State Analysis
- Current load: 10K requests/second
- Growth rate: 300% annually
- Performance targets: <200ms P95 response time
- Budget: $500K annually for infrastructure

## Strategic Recommendation: Hybrid Architecture

### Phase 1 (0-3 months): Quick Wins - Vertical Optimization
- Database query optimization
- Application-level caching
- Connection pool tuning
- Expected improvement: 40% performance gain

### Phase 2 (3-9 months): Strategic Scaling - Horizontal Components
- Read replica implementation
- Microservice extraction for high-load components
- CDN implementation for static assets
- Expected improvement: 200% capacity increase

### Phase 3 (9-18 months): Architecture Evolution
- Event-driven architecture implementation
- Advanced caching strategies
- Auto-scaling implementation
- Expected improvement: 500% capacity with cost optimization

### Investment Profile
- Total investment: $450K over 18 months
- ROI break-even: 12 months
- Long-term cost reduction: 30% per transaction
```

## Quality Gates

```
GATE 1: ANALYSIS DEPTH VALIDATION
├── Challenge thoroughly deconstructed
├── Stakeholder concerns captured
├── All viable options identified
├── Risk/opportunity assessment complete
└── PASS/FAIL

GATE 2: OPTION FEASIBILITY ASSESSMENT
├── Technical feasibility validated
├── Resource requirements realistic
├── Timeline estimates accurate
├── Risk mitigation strategies defined
└── PASS/FAIL

GATE 3: STRATEGIC ALIGNMENT VERIFICATION
├── Business objectives alignment confirmed
├── Technical architecture consistency verified
├── Operational capability alignment checked
├── Competitive positioning validated
└── PASS/FAIL

GATE 4: IMPLEMENTATION VIABILITY
├── Implementation plan detailed
├── Success metrics defined
├── Monitoring and validation planned
├── Rollback strategies prepared
└── PASS/FAIL
```

## Strategic Decision Framework

### Decision Criteria Matrix

```elixir
defmodule PrismaticFocus.DecisionCriteria do
  def standard_criteria do
    [
      %{name: "Business Impact", weight: 0.25, subcriteria: [
        "Revenue impact",
        "Cost implications",
        "Competitive advantage",
        "Market timing"
      ]},
      %{name: "Technical Feasibility", weight: 0.20, subcriteria: [
        "Implementation complexity",
        "Technical risk",
        "Scalability",
        "Maintainability"
      ]},
      %{name: "Resource Requirements", weight: 0.20, subcriteria: [
        "Development effort",
        "Infrastructure costs",
        "Operational overhead",
        "Team capabilities"
      ]},
      %{name: "Risk Assessment", weight: 0.15, subcriteria: [
        "Implementation risk",
        "Business continuity risk",
        "Security implications",
        "Regulatory compliance"
      ]},
      %{name: "Strategic Alignment", weight: 0.10, subcriteria: [
        "Long-term vision alignment",
        "Platform strategy fit",
        "Technology roadmap consistency",
        "Organizational readiness"
      ]},
      %{name: "Timeline Considerations", weight: 0.10, subcriteria: [
        "Time to value",
        "Implementation duration",
        "Dependency management",
        "Market window"
      ]}
    ]
  end
end
```

## Deliverable Structure

```
strategic-focus-[challenge]-[timestamp]/
├── executive-summary.md
├── challenge-analysis/
│   ├── problem-deconstruction.md
│   ├── stakeholder-analysis.md
│   ├── constraint-assessment.md
│   └── success-criteria.md
├── strategic-options/
│   ├── option-1-conservative.md
│   ├── option-2-balanced.md
│   ├── option-3-aggressive.md
│   └── options-comparison-matrix.md
├── decision-framework/
│   ├── evaluation-criteria.md
│   ├── decision-matrix.md
│   ├── risk-assessment.md
│   └── recommendation-rationale.md
├── implementation-plan/
│   ├── strategic-roadmap.md
│   ├── phase-breakdown.md
│   ├── resource-allocation.md
│   └── success-metrics.md
└── STRATEGIC-FOCUS-SUMMARY.md
```

## Performance Metrics

- **Challenge Analysis**: 5-15 minutes - **Agent Discovery**: <500ms - **Strategic Options
Generation**: 10-30 minutes - **Option Evaluation**: 15-45 minutes - **Decision Framework
Development**: 10-20 minutes - **Total**: 30-90 minutes

## Related Commands

- `/focus` → `/architect` (implement architectural decisions) - `/focus` → `/analyze` (deep dive
into specific components) - `/focus` → `/brainstorm` (generate additional creative options) -
`/focus` → `/orchestrate` (execute strategic implementation)

## Configuration

```bash
/focus "challenge" --analysis-depth=deep --stakeholder-input --cost-analysis
```

**Flags**: - `--analysis-depth=[quick|standard|deep]` - Analysis thoroughness -
`--stakeholder-input` - Include stakeholder interview process - `--cost-analysis` - Include detailed
cost-benefit analysis - `--competitive-analysis` - Include competitive landscape analysis

---

**Command Status**: ✅ Active **Version**: 1.0.0 **Last Updated**: 2025-10-02

---

**Migration Information**: - **Source**: .claude/commands/focus.md - **Migrated**:
2025-11-13T20:11:28.008635Z - **Tool**: Strategic Command Migrator (Wave 1) - **AIAD Version**:
1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
