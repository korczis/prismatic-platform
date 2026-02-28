# ADR-0015: Reality-Driven Development Flow

## Metadata

- **Status**: Proposed
- **Date**: 2025-01-12
- **Tags**: philosophy, workflow, documentation, development-process
- **Related ADRs**: ADR-0001, ADR-0002, ADR-0006, ADR-0011, ADR-0014
- **Stakeholders**: All development team members, AI agents, project leadership

## Context

The Sig project requires a development philosophy that maximizes innovation while maintaining
quality and delivering real user value. Traditional software development often suffers from:

1. **Planning Fallacy**: Over-specification of features before understanding implementation reality
1. **Documentation Debt**: Specifications that diverge from actual implementation
1. **Innovation Constraints**: Rigid planning that prevents discovery of unexpected capabilities
1. **Multi-Agent Challenges**: Development processes not optimized for human-AI collaboration

Our current workflow has evolved organically but lacks formal philosophical grounding and systematic
documentation.

## Problem Statement

We need a formalized development philosophy that:

- Balances strategic planning with implementation reality
- Supports both innovation-driven and requirement-driven development
- Optimizes for multi-agent collaboration
- Maintains strict quality standards while enabling discovery
- Creates accurate documentation that reflects actual capabilities

## Decision

We adopt a **Reality-Driven Development Flow** with the following structure:

### Core Flow

```
IDEA/REQUIREMENT → ADR → Code → FEATURE
```

### Philosophical Principles

#### 1. Dual Origin Points

- **IDEAS**: Internal innovation opportunities and strategic vision
- **REQUIREMENTS**: External constraints, compliance needs, and system demands
- Both are valid starting points that feed into the same architectural process

#### 2. Architecture as Translation

- **ADRs** transform abstract concepts (IDEAS/REQUIREMENTS) into concrete implementation strategies
- Evidence-based decision making with comprehensive alternatives analysis
- Multi-agent compatible documentation for both human and AI consumption

#### 3. Implementation as Discovery

- **Code** is where architectural decisions meet reality
- Implementation often reveals capabilities not anticipated during planning
- Quality-first approach ensures reliable discovery process

#### 4. Features as Outcomes

- **FEATURES** document what users can actually do, not what was originally planned
- Reality-based documentation that reflects actual implementation
- Foundation for user guides, API documentation, and future innovation

### Documentation System Architecture

#### IDEAS System (`docs/ideas/`)

**Purpose**: Capture and validate innovation opportunities **Structure**:

```json
{
  "idea_id": "IDEA-NNNN",
  "title": "Innovation concept",
  "status": "Draft|Validated|Approved|Implemented|Archived",
  "category": "strategic|tactical|experimental|research",
  "problem_statement": "What problem does this solve?",
  "solution_hypothesis": "How might we solve it?",
  "success_criteria": "How will we measure success?",
  "evidence": "Research and validation data",
  "related_requirements": ["REQUIREMENT-XXXX"],
  "implementation_impact": "Resource and complexity analysis"
}
```

#### REQUIREMENTS System (`docs/requirements/`)

**Purpose**: Document external constraints and mandates **Structure**:

```json
{
  "requirement_id": "REQUIREMENT-NNNN",
  "title": "External requirement or constraint",
  "status": "Identified|Analyzed|Planned|Implemented|Verified",
  "source": "client|compliance|technical|performance|security",
  "priority": "critical|high|medium|low",
  "constraint_type": "functional|non-functional|compliance|integration",
  "acceptance_criteria": "How we know it's satisfied",
  "stakeholders": "Who cares about this requirement",
  "related_ideas": ["IDEA-XXXX"],
  "implementation_notes": "Technical considerations"
}
```

#### ADRs System (`docs/adrs/`)

**Purpose**: Transform concepts into implementation strategies **Enhanced with**:

- Origin tracking (IDEA-XXXX or REQUIREMENT-XXXX)
- Multi-agent implementation guidance
- Reality validation checkpoints

#### FEATURES System (`docs/features/`)

**Purpose**: Document actual user capabilities **Structure**:

```json
{
  "feature_id": "FEATURE-NNNN",
  "title": "User-facing capability",
  "status": "Discovered|Documented|Validated|Published|Deprecated",
  "origin": {
    "adr": "ADR-XXXX",
    "code_commit": "git-hash",
    "discovery_date": "when capability was realized"
  },
  "user_value": "What users can accomplish",
  "usage_examples": "Real-world scenarios",
  "api_documentation": "Technical interface details",
  "limitations": "Known constraints and edge cases",
  "related_features": ["FEATURE-XXXX"]
}
```

### Integration with Development Tools

All documentation types integrate with Mix tasks per ADR-0009:

```bash
# Dual origin management
mix ideas.create "Innovation concept"
mix requirements.create "External constraint"

# Architecture translation
mix adrs.create --from-idea IDEA-NNNN
mix adrs.create --from-requirement REQUIREMENT-NNNN

# Outcome documentation
mix features.discover --from-code commit-hash
mix features.validate FEATURE-NNNN

# System validation
mix docs.validate  # Ensures all cross-references valid
mix docs.sync      # Synchronizes all documentation
```

## Rationale

### Why This Flow?

#### Dual Origin Recognition

Both innovation opportunities (IDEAS) and external constraints (REQUIREMENTS) are legitimate drivers
of development. This acknowledges that great software comes from both strategic vision and practical
necessity.

#### Architecture as Translation Layer

ADRs serve as crucial translation between abstract concepts and concrete implementation. This
prevents the common problem of "lost requirements" and ensures implementable solutions.

#### Implementation as Discovery Process

Code is not just execution of plans—it's a discovery process that reveals:

- Technical possibilities and constraints
- User experience insights
- Performance characteristics
- Integration opportunities and challenges

#### Features as Reality Documentation

By documenting FEATURES after implementation, we ensure:

- Accurate user documentation
- Realistic capability assessment
- Proper foundation for future development
- Honest communication about what users can actually do

### Why Not Alternatives?

#### Alternative 1: Traditional Waterfall (Requirements → Design → Code → Test)

**Rejected because**:

- Assumes perfect foresight of implementation reality
- Doesn't account for discovery during implementation
- Poor fit for multi-agent collaboration
- Inhibits innovation and adaptation

#### Alternative 2: Pure Agile (User Stories → Sprint → Demo)

**Rejected because**:

- Lacks architectural discipline
- Insufficient for complex system development
- Limited evidence-based decision making
- Difficult to maintain quality at scale

#### Alternative 3: Feature-First Planning (Features → ADR → Code)

**Rejected because**:

- Assumes we know what features are possible before implementation
- Creates unrealistic user expectations
- Leads to documentation debt when reality differs from plans
- Reduces implementation to mere execution

## Implementation Plan

### Phase 1: Foundation (Weeks 1-2)

**Deliverables**:

- Complete documentation system README
- REQUIREMENTS system specification
- Enhanced ADR templates with origin tracking
- Enhanced FEATURES templates for outcome documentation

**Success Criteria**:

- All templates validated and approved
- Mix task integration functional
- Documentation synchronization working

### Phase 2: Tool Integration (Weeks 3-4)

**Deliverables**:

- Mix task implementations for all documentation types
- Cross-reference validation system
- Automated documentation synchronization
- Quality gate integration

**Success Criteria**:

- All mix tasks operational and tested
- Documentation validation passing
- Integration with existing quality gates

### Phase 3: Process Migration (Weeks 5-6)

**Deliverables**:

- Migration of existing IDEAS to new format
- Creation of REQUIREMENTS for current external constraints
- Enhanced ADRs with origin tracking
- Documentation of existing FEATURES

**Success Criteria**:

- All existing documentation migrated successfully
- No loss of information or context
- Team trained on new processes

### Phase 4: Validation and Optimization (Weeks 7-8)

**Deliverables**:

- Process effectiveness metrics
- Tool optimization based on usage patterns
- Documentation quality assessment
- Multi-agent workflow validation

**Success Criteria**:

- Process metrics meeting targets
- High team adoption and satisfaction
- Effective multi-agent collaboration
- Quality improvements measurable

## Risks and Mitigation

### High Probability Risks

#### Risk 1: Process Overhead (Probability: High, Impact: Medium)

**Description**: New documentation requirements slow development velocity **Mitigation**:

- Extensive automation through Mix tasks
- Templates and tooling to reduce manual effort
- Gradual rollout with process refinement
- Clear value demonstration to encourage adoption

#### Risk 2: Documentation Fragmentation (Probability: Medium, Impact: High)

**Description**: Multiple documentation types create confusion and inconsistency **Mitigation**:

- Automated cross-reference validation
- Clear navigation and linking between document types
- Regular documentation synchronization
- Comprehensive training and guidelines

### Medium Probability Risks

#### Risk 3: Feature Discovery Gaps (Probability: Medium, Impact: Medium)

**Description**: Implemented capabilities not properly documented as features **Mitigation**:

- Automated feature discovery from code analysis
- Code review checklist including feature documentation
- Regular feature audits and documentation sprints
- Integration with deployment processes

#### Risk 4: Multi-Agent Confusion (Probability: Medium, Impact: Medium)

**Description**: AI agents struggle with new documentation structure **Mitigation**:

- Structured JSON schemas for all document types
- Comprehensive agent training and examples
- Validation tools for agent-generated documentation
- Human oversight and quality control

## Success Metrics

### Process Effectiveness

- **Documentation Velocity**: Average time from concept to documented outcome
- **Implementation Accuracy**: Percentage of ADRs successfully implemented
- **Feature Discovery Rate**: Ratio of documented features to implemented capabilities
- **Cross-Reference Integrity**: Percentage of valid links between document types

### Quality Indicators

- **Evidence Completeness**: All ADRs have comprehensive research backing
- **User Value Clarity**: All features have clear user value propositions
- **Implementation Alignment**: Features accurately reflect code capabilities
- **Decision Traceability**: Clear path from IDEA/REQUIREMENT to FEATURE

### Innovation Metrics

- **Concept Conversion**: Percentage of IDEAS becoming valuable features
- **Requirement Satisfaction**: External requirements successfully addressed
- **Discovery Innovation**: New capabilities discovered through implementation
- **Strategic Alignment**: Features supporting project objectives

### Multi-Agent Collaboration

- **Agent Contribution Quality**: AI-generated documentation quality scores
- **Human-Agent Handoffs**: Successful collaboration transitions
- **Process Adoption**: Team usage of new documentation workflows
- **Tool Effectiveness**: Mix task usage and success rates

## Compliance

This ADR requires compliance with:

- **ADR-0001**: Core system instructions and evidence-based decisions
- **ADR-0002**: Alpine methodology and quality-first development
- **ADR-0006**: Documentation synchronization requirements
- **ADR-0009**: Mix task architecture and dot notation
- **ADR-0011**: Ideas system integration

## Conclusion

The Reality-Driven Development Flow provides a philosophical foundation that balances strategic
planning with implementation reality. By recognizing both innovation opportunities and external
constraints as valid starting points, translating them through evidence-based architecture
decisions, and documenting actual outcomes rather than aspirational specifications, we create a
development process optimized for:

- Multi-agent collaboration
- Quality-first development
- Continuous discovery and innovation
- Accurate user communication
- Strategic alignment with tactical flexibility

This approach acknowledges that great software emerges from the intersection of vision, sound
architecture, quality implementation, and honest feedback about what actually works. w

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
