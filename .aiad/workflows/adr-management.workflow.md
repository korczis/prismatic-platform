# ADR Management Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: ADR Management
**Version**: 1.0.0
**Classification**: Architecture Operations
**Domain**: Architecture Decision Records
**Authority**: ADR Specialist + Architect Specialist
**Created**: 2025-12-11
**Source**: Migrated from .claude/workflows/ADR-MANAGEMENT-WORKFLOW.md

## Workflow Specification

```yaml
workflow-spec:
  id: "adr-management"
  name: "ADR Management"
  version: "1.0.0"
  description: "Complete Architecture Decision Record (ADR) lifecycle management from identification through implementation and impact tracking"

  agents:
    primary: "adr-specialist"
    support:
      - "architect-specialist"
      - "documentation-specialist"
      - "impact-tracking-specialist"

  commands:
    primary: "/adr"
    integration:
      - "/architect"
      - "/doc"
      - "/review"

  phases:
    - id: "identification"
      name: "Decision Identification"
      duration: "5-15min"
      actions:
        - "recognize_need"
        - "assess_significance"
        - "determine_requirement"

    - id: "creation"
      name: "ADR Creation"
      duration: "30-60min"
      actions:
        - "generate_adr"
        - "complete_content"
        - "add_cross_references"

    - id: "validation"
      name: "Validation"
      duration: "5-10min"
      actions:
        - "validate_completeness"
        - "verify_cross_references"
        - "fix_issues"

    - id: "review"
      name: "Collaborative Review"
      duration: "1-3days"
      actions:
        - "share_stakeholders"
        - "gather_feedback"
        - "incorporate_feedback"

    - id: "acceptance"
      name: "Acceptance"
      duration: "1hour"
      actions:
        - "final_validation"
        - "accept_decision"
        - "create_baseline"

    - id: "implementation"
      name: "Implementation"
      duration: "weeks-months"
      actions:
        - "execute_plan"
        - "track_progress"
        - "periodic_reviews"

    - id: "completion"
      name: "Completion & Retrospective"
      duration: "1-2hours"
      actions:
        - "mark_complete"
        - "final_assessment"
        - "lessons_learned"

  triggers:
    - type: "command"
      command: "/adr"
    - type: "event"
      event: "architectural_decision_needed"

  success_criteria:
    completeness_score: ">=70/100"
    cross_references_valid: true
    impact_baseline: "created"
```

## Overview

Complete workflow for Architecture Decision Record (ADR) lifecycle management, from identification of decision need through implementation and impact tracking.

## When to Create an ADR

### Required (MUST Create ADR)

**Major Architectural Changes**:
- Adoption of new architectural patterns
- Changes to fundamental system architecture
- Introduction of new architectural layers
- Significant refactoring (>10% of codebase)

**Technology Adoption Decisions**:
- New databases
- New frameworks or libraries
- New programming languages
- Infrastructure changes

**Security and Compliance**:
- Security policies
- Compliance requirements
- Data protection strategies
- Access control policies

**Cross-Cutting Concerns**:
- Affects >3 domains
- Platform-wide standards changes
- Observability strategies
- Error handling patterns

### Recommended (SHOULD Create ADR)

- Significant refactoring (>1 week effort)
- Performance optimization across components
- Testing and quality strategies
- Deployment and operations policies

### Optional (MAY Create ADR)

- Minor implementation details
- Tactical code changes
- Bug fixes (unless architectural)
- Experimental features

## Phase 1: Decision Identification (5-15 minutes)

### Step 1: Recognize Decision Need

Sources:
- Stakeholder raises concern
- Code review identifies pattern need
- Technical spike reveals need
- Strategic planning session

### Step 2: Assess Significance

```bash
/orchestrate "Assess if decision requires ADR: [DESCRIBE_DECISION]"
```

**Criteria**:
- Impact: Critical, High, Medium, Low?
- Scope: Components/domains affected?
- Reversibility: Can we easily reverse?
- Stakeholders: Teams/people affected?

**Decision**:
- Impact >= High OR Scope >= 3 domains -> CREATE ADR
- Impact = Medium AND Scope >= 2 domains -> CREATE ADR
- Otherwise -> Document via code comments or PR

## Phase 2: ADR Creation (30-60 minutes)

### Step 1: Generate ADR

```bash
# Interactive mode
/adr create

# Direct mode
/adr create \
  --title "Decision Title" \
  --category architecture \
  --impact critical \
  --authors "Author Name"
```

### Step 2: Complete ADR Content

**Required Sections**:
1. **Overview**: One-paragraph summary
2. **Context**: Background, problem, constraints
3. **Decision**: Chosen solution, components, integration
4. **Consequences**: Positive, negative, mitigation
5. **Alternatives Considered**: Options and rejection reasons
6. **Implementation Plan**: Phases, resources, metrics
7. **References**: Internal and external documentation

### Step 3: Add Cross-References

- Affected agents
- Related commands
- Affected modules

## Phase 3: Validation (5-10 minutes)

### Validate Completeness

```bash
/adr validate --number <num> --strict
```

**Validation Checks**:
- Completeness score >= 70/100
- All required fields present
- Cross-references valid
- File and database synchronized

## Phase 4: Collaborative Review (1-3 days)

### Share with Stakeholders

```bash
/adr status <num> proposed --reason "Ready for review"
```

### Review Channels
- Architecture review board
- GitLab merge request comments
- Technical design review
- Stakeholder one-on-ones

### Feedback Categories
- Technical
- Business
- Operational
- Strategic

## Phase 5: Acceptance (1 hour)

### Accept Decision

```bash
/adr status <num> accepted --reason "Approved by ARB"
```

### Create Impact Baseline

```bash
/adr impact <num> --baseline
```

**Baseline Captures**:
- Code metrics
- Test coverage
- Performance
- Dependencies

## Phase 6: Implementation (Weeks to Months)

### Execute Implementation Plan

Follow phased rollout as documented.

### Track Progress

Update ADR metadata with implementation status.

### Periodic Reviews

- Critical: Monthly
- High: Quarterly
- Medium/Low: Annually

## Phase 7: Completion & Retrospective (1-2 hours)

### Mark Complete

Update ADR metadata.

### Final Assessment

```bash
/adr impact <num> --current --compare
/adr report --adr-number <num> --include-impact
```

### Lessons Learned

Document:
- What went well
- What could improve
- Recommendations for future

## ADR Status Transitions

```
draft --> proposed --> accepted --> deprecated
                  \            \
                   --> rejected  --> superseded
```

## Quality Gate Integration

### Pre-Commit Hook

```bash
mix adr.validate --strict
```

### CI/CD Pipeline

```yaml
adr_validation:
  stage: quality
  script:
    - mix adr.validate --strict
```

## Best Practices

### ADR Content Quality

**Title**: Clear, specific, 10-200 characters
**Summary**: 50-200 words, standalone
**Context**: Explain "why now?"
**Decision**: Be specific
**Consequences**: Be honest about tradeoffs
**Alternatives**: Show thorough evaluation

### Cross-Reference Management

- Use exact agent IDs
- Verify modules exist
- Link related ADRs

### Impact Tracking

- Create baseline immediately after acceptance
- Select appropriate metrics
- Follow review cadence

## Integration Points

- **AIAD Agents**: ADR Specialist, Architect Specialist
- **Commands**: /adr, /architect
- **Quality Gates**: Pre-commit validation
- **Database**: ADR records with impact tracking

---

**Classification**: Architecture Operations | **Authority**: ADR Specialist | **Lifecycle**: Complete

*Complete ADR lifecycle management from identification through implementation with impact tracking and retrospective.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
