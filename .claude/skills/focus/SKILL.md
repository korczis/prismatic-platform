---
name: focus
description: Strategic focus workflow for complex architectural challenges with deep analysis and decision framework for mission-critical strategic decisions
argument-hint: [CHALLENGE-DESCRIPTION]
model: claude-sonnet-4-20250514
allowed-tools: Task, Read, Write, Edit, Grep, Glob, Bash
version: 1.0.0
category: strategic-planning
classification: STRATEGIC_FOCUS
operational-authority: Strategic Intelligence Authority + Deep Analysis Team
mission-type: Strategic Focus Workflow with Complex Challenge Resolution
auto-routing: INTELLIGENT EXPERT DISCOVERY
output: STRATEGIC ANALYSIS + FOCUS RECOMMENDATIONS + DECISION FRAMEWORK + IMPLEMENTATION ROADMAP + RISK MITIGATION
requires-user-input: true
interactive: true
estimated-duration: 30-90 minutes
success-metrics: Challenge clarified, strategic options identified, focus decision made, implementation path defined
quality-gates: Analysis depth validation, option feasibility assessment, strategic alignment verification, implementation viability
agent-fallbacks: prismatic-guru, consolidation-architect, storage-architecture-expert
emergency-escalation: prismatic-supreme-commander
priority-handling: strategic-priorities-first
batch-processing: false
parallel-execution: true
---

### Example 2: Legacy System Migration Strategy

```bash
/focus "legacy system migration strategy"
```

**Challenge Deconstruction**:

**Core Issue**: 5 legacy systems need consolidation into unified platform, but business cannot afford extended downtime.

**Strategic Options**:

**Option 1: Big Bang Migration**
- Migrate all systems simultaneously over weekend
- High risk but fastest transition
- Requires extensive testing and rollback plans

**Option 2: Strangler Fig Pattern**
- Gradually replace legacy functionality
- New features built in new system
- Legacy systems slowly decommissioned
- Lower risk but longer timeline

**Option 3: Anti-Corruption Layer Approach**
- Build integration layer between old and new
- Gradual data migration with dual-write
- Allows feature-by-feature migration
- Balanced risk and timeline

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

**Challenge**: System experiencing 300% growth but performance degrading. Need strategic approach to optimization.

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

- **Challenge Analysis**: 5-15 minutes
- **Agent Discovery**: <500ms
- **Strategic Options Generation**: 10-30 minutes
- **Option Evaluation**: 15-45 minutes
- **Decision Framework Development**: 10-20 minutes
- **Total**: 30-90 minutes

## Related Commands

- `/focus` → `/architect` (implement architectural decisions)
- `/focus` → `/analyze` (deep dive into specific components)
- `/focus` → `/brainstorm` (generate additional creative options)
- `/focus` → `/orchestrate` (execute strategic implementation)

## Configuration

```bash
/focus "challenge" --analysis-depth=deep --stakeholder-input --cost-analysis
```

**Flags**:
- `--analysis-depth=[quick|standard|deep]` - Analysis thoroughness
- `--stakeholder-input` - Include stakeholder interview process
- `--cost-analysis` - Include detailed cost-benefit analysis
- `--competitive-analysis` - Include competitive landscape analysis

---

**Command Status**: ✅ Active
**Version**: 1.0.0
**Last Updated**: 2025-10-02

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
