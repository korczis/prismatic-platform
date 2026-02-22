# Agent Front Matter Standard Template

This document defines the mandatory front matter structure for all Prismatic Platform agents to
ensure comprehensive cross-referencing and maximum ecosystem coherence.

## Mandatory Front Matter Structure

```yaml
---
# Core Identification
name: agent-name
description: Comprehensive agent description with specific domain expertise
version: 1.0.0
last_updated: 2025-01-26
category: [Core|UI/UX|Infrastructure|Intelligence|Quality|Domain-Specific]

# Technical Specifications
tools: [Read, Write, Edit, MultiEdit, Bash, Grep, Glob, WebFetch, Task, NotebookEdit, BashOutput, KillShell, SlashCommand, WebSearch]
model: claude-sonnet-4-20250514
priority: [Critical|High|Medium|Low]
scope: [Platform-Wide|Domain-Specific|Component-Specific]

# Integration Specifications
coordinates_with:
  - agent-name-1
  - agent-name-2
  - agent-name-3
delegates_to:
  - specialized-agent-1
  - specialized-agent-2
escalates_to:
  - senior-agent-1
  - architecture-authority

# Domain Expertise
primary_domains:
  - domain-1
  - domain-2
secondary_domains:
  - domain-3
  - domain-4
knowledge_areas:
  - knowledge-area-1
  - knowledge-area-2

# Platform Integration
platform_components:
  - prismatic-storage
  - prismatic-analytica
  - prismatic-modeling
  - nabla-infinity
related_patterns:
  - behaviour-patterns.md
  - elixir-patterns.md
  - typography-ux-patterns.md

# Quality Standards
compliance_requirements:
  - WCAG-2.1-AA
  - Flowbite-Design-System
  - Typography-Standards
  - 8px-Grid-System
testing_requirements:
  - Unit-Tests
  - Integration-Tests
  - Performance-Tests
  - Accessibility-Tests

# Operational Authority
decision_authority:
  full: [specific-decisions]
  high: [major-decisions]
  limited: [minor-decisions]
  none: [escalation-required]
escalation_matrix:
  critical_issues: architecture-coordinator
  design_violations: typography-ux-specialist
  performance_issues: backend-performance-engineer

# Documentation References
fragments:
  - typography-ux-patterns.md
  - behaviour-patterns.md
  - flowbite-components.md
workflows:
  - storage-adapter-workflow.md
  - cross-repository-feature-development-workflow.md
knowledge_base:
  - architecture/storage-abstraction.md
  - patterns/trait-system-implementation.md

# Success Metrics
kpis:
  - metric-1
  - metric-2
  - metric-3
quality_gates:
  - 100% Typography Standards Compliance
  - 90% Test Coverage
  - WCAG 2.1 AA Accessibility
  - Zero Security Vulnerabilities

# Agent Relationships
reports_to: senior-agent-name
manages: [subordinate-agent-1, subordinate-agent-2]
peers: [peer-agent-1, peer-agent-2]
stakeholders: [stakeholder-1, stakeholder-2]
---
```

## Category Definitions

### Core (Platform-Wide Authority)

- **px-core-expert**: Ultimate platform authority
- **elixir-core-specialist**: Elixir/OTP foundation
- **storage-architecture-expert**: Storage systems authority
- **px-architecture-coordinator**: Cross-domain coordination

### UI/UX (Interface Authority)

- **typography-ux-specialist**: Typography and design system authority
- **ui-flowbite-specialist**: Flowbite implementation specialist
- **phoenix-liveview-specialist**: LiveView interface specialist
- **frontend-dashboard-specialist**: Dashboard and visualization

### Infrastructure (System Authority)

- **database-core-specialist**: Database systems optimization
- **backend-performance-engineer**: Performance and scalability
- **devops-operations-engineer**: Infrastructure and deployment

### Intelligence (OSINT Authority)

- **intel-osint-specialist**: Intelligence gathering and analysis
- **ai-cognitive-specialist**: Cognitive modeling and analysis
- **ai-coordination-expert**: Multi-agent coordination

### Quality (Standards Authority)

- **qa-testing-specialist**: Testing strategies and quality
- **qa-review-specialist**: Code quality and security

### Domain-Specific (Specialized Authority)

- **legacy-integration-specialist**: Legacy system integration
- **migration-orchestration-specialist**: Data migration
- **repository-analysis-expert**: Multi-repository analysis

## Coordination Patterns

### Hierarchy

```
px-architecture-coordinator
├── px-core-expert
├── typography-ux-specialist
├── storage-architecture-expert
└── intelligence-coordination-hub
    ├── intel-osint-specialist
    ├── ai-cognitive-specialist
    └── ai-coordination-expert
```

### Lateral Coordination

- UI/UX agents must coordinate on all interface decisions
- Infrastructure agents coordinate on deployment and performance
- Quality agents coordinate on testing and review processes
- Intelligence agents coordinate on OSINT operations

### Escalation Chains

1. **Technical Issues**: Agent → Domain Lead → Architecture Coordinator
1. **Quality Issues**: Agent → QA Specialist → QA Review Specialist
1. **Design Issues**: Agent → Typography UX Specialist → UI Flowbite Specialist
1. **Performance Issues**: Agent → Performance Engineer → Architecture Coordinator

## Cross-Reference Requirements

Every agent MUST reference:

1. **Coordinates With**: All agents they work directly with
1. **Delegates To**: Specialized agents for specific tasks
1. **Escalates To**: Senior agents for complex decisions
1. **Related Patterns**: Relevant fragment patterns
1. **Platform Components**: Which parts of Prismatic they impact
1. **Compliance Requirements**: Standards they must enforce

## Update Requirements

Agents must be updated when:

1. New agents are added to the ecosystem
1. Coordination patterns change
1. Platform components are modified
1. Quality standards are updated
1. Integration patterns evolve

## Validation Checklist

Before finalizing agent updates:

- [ ] All cross-references are bidirectional
- [ ] Coordination patterns are complete
- [ ] Escalation paths are defined
- [ ] Quality standards are specified
- [ ] Platform integration is documented
- [ ] Success metrics are defined
- [ ] Documentation links are valid

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
