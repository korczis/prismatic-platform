# Prismatic Sig: REQUIREMENTS System
## 📑 Navigation

- **[← Back to Documentation](../README.md)** - Parent documentation
- **[← Docs Home](../../docs/README.md)** - Documentation root
- **[← Project Root](../../README.md)** - Project documentation
- **[Architecture Guide](../../CLAUDE.md)** - System architecture



## Purpose: Capturing External Constraints and Mandates

The REQUIREMENTS system captures and manages external constraints, compliance needs, client demands, and system necessities that drive development decisions. Unlike IDEAS (which represent innovation opportunities), REQUIREMENTS represent **must-have** implementations driven by external forces.

## System Overview

REQUIREMENTS serve as one of two origin points in our Reality-Driven Development Flow:

```
REQUIREMENT → ADR → Code → FEATURE
```

**Key Principle**: Requirements represent external realities that our system must address, not internal desires for improvement.

## Requirement Lifecycle

### Status Flow

```
Identified → Analyzed → Planned → Implemented → Verified → Archived
```

#### Identified

- Requirement discovered through external communication
- Initial capture with basic metadata
- Stakeholder identification and priority assessment

#### Analyzed

- Detailed impact analysis and technical feasibility
- Resource estimation and complexity assessment
- Dependency mapping and constraint identification

#### Planned

- Linked to specific ADR for implementation approach
- Timeline established and resources allocated
- Acceptance criteria defined and validated

#### Implemented

- ADR-guided implementation completed
- Code delivered following architectural decisions
- Initial verification and testing completed

#### Verified

- Full compliance validation completed
- Stakeholder acceptance confirmed
- Documentation updated with actual outcomes

#### Archived

- Historical record maintained for reference
- Lessons learned captured and shared
- Related features documented for user reference

## Requirement Categories

### Compliance Requirements

**Source**: Legal, regulatory, or industry standards
**Examples**:

- GDPR data protection compliance
- SOX financial reporting requirements
- Industry-specific certification needs
- Accessibility standards (WCAG, Section 508)

**Priority**: Typically Critical - non-negotiable for system operation

### Client Requirements

**Source**: Customer contracts, statements of work, or direct requests
**Examples**:

- Specific API integrations required by clients
- Custom reporting formats for enterprise customers
- White-label branding requirements
- Performance SLAs in customer contracts

**Priority**: High to Critical - directly tied to revenue and contracts

### Technical Requirements

**Source**: System architecture, infrastructure, or operational needs
**Examples**:

- Database migration requirements
- Security vulnerability remediation
- Performance optimization mandates
- Infrastructure scaling requirements

**Priority**: Varies based on system impact and urgency

### Integration Requirements

**Source**: Third-party systems, legacy applications, or ecosystem needs
**Examples**:

- API compatibility with existing enterprise systems
- Legacy system integration requirements
- Third-party service dependencies
- Data migration from legacy systems

**Priority**: High - typically critical for operational continuity

## Requirement Structure

### Core Metadata

```json
{
  "requirement_id": "REQUIREMENT-NNNN",
  "title": "Brief, descriptive requirement name",
  "summary": "One-line description of the requirement",
  "status": "Identified|Analyzed|Planned|Implemented|Verified|Archived",
  "priority": "Critical|High|Medium|Low",
  "category": "compliance|client|technical|integration"
}
```

### Source and Context

```json
{
  "source": {
    "type": "regulatory|client|technical|operational",
    "organization": "Who mandated this requirement",
    "contact": "Primary stakeholder or contact person",
    "reference": "Contract, regulation, or document reference"
  },
  "context": {
    "business_impact": "What happens if this isn't implemented",
    "deadline": "Required completion date",
    "penalty": "Consequences of non-compliance or delay"
  }
}
```

### Technical Specification

```json
{
  "specification": {
    "functional_requirements": ["What the system must do"],
    "non_functional_requirements": ["Performance, security, usability constraints"],
    "acceptance_criteria": ["How we verify requirement satisfaction"],
    "constraints": ["Technical or business limitations"],
    "dependencies": ["Other requirements or systems this depends on"]
  }
}
```

### Implementation Tracking

```json
{
  "implementation": {
    "related_adr": "ADR-XXXX",
    "estimated_effort": "Story points or time estimate",
    "assigned_team": "Implementation team or agent",
    "implementation_notes": "Technical considerations and approach",
    "verification_plan": "How compliance will be validated"
  }
}
```

### Outcome Documentation

```json
{
  "outcomes": {
    "implementation_date": "When requirement was satisfied",
    "resulting_features": ["FEATURE-XXXX"],
    "compliance_evidence": "Proof of requirement satisfaction",
    "stakeholder_approval": "Confirmation of acceptance",
    "lessons_learned": "Insights for future similar requirements"
  }
}
```

## Integration with Development Flow

### REQUIREMENT → ADR Transition

When a requirement moves from Analyzed to Planned status:

1. **ADR Creation**: `mix adrs.create --from-requirement REQUIREMENT-NNNN`
2. **Evidence Gathering**: Research implementation approaches and alternatives
3. **Architecture Decision**: Choose implementation strategy with full rationale
4. **Resource Planning**: Define implementation approach and timeline

### ADR → Code Implementation

Following established development workflow:

1. **Quality Gates**: All code must pass `mix precommit` validation
2. **Alpine Methodology**: Small, safe implementation steps
3. **Multi-Agent Development**: Human-AI collaborative implementation
4. **Reality Discovery**: Implementation may reveal additional capabilities

### Code → FEATURE Documentation

Post-implementation outcome capture:

1. **Feature Discovery**: `mix features.discover --from-requirement REQUIREMENT-NNNN`
2. **User Value Documentation**: What can users actually do now?
3. **Compliance Verification**: Proof that requirement is satisfied
4. **Stakeholder Communication**: Clear outcome reporting

## Mix Task Integration

### Core Operations

```bash
# Create new requirement
mix requirements.create "Requirement title"

# Validate requirement format and completeness
mix requirements.validate REQUIREMENT-NNNN

# Promote to planning (creates related ADR)
mix requirements.promote REQUIREMENT-NNNN

# Update status
mix requirements.status REQUIREMENT-NNNN --status analyzed

# List and filter requirements
mix requirements.list --status identified --priority critical
mix requirements.list --category compliance --overdue

# Generate compliance reports
mix requirements.report --type compliance
mix requirements.report --stakeholder "Client Name"
```

### Documentation Synchronization

```bash
# Sync requirement documentation with related ADRs and features
mix requirements.sync REQUIREMENT-NNNN

# Validate all cross-references
mix requirements.validate-links

# Generate requirement traceability matrix
mix requirements.traceability
```

## Success Metrics

### Requirement Management Effectiveness

- **Identification Speed**: Time from external communication to requirement capture
- **Analysis Completeness**: Percentage of requirements with full impact analysis
- **Implementation Success**: Requirements implemented on time and in scope
- **Stakeholder Satisfaction**: External validation of requirement fulfillment

### Compliance and Quality

- **Compliance Rate**: Percentage of regulatory requirements satisfied
- **Client Satisfaction**: Customer acceptance rate for delivered requirements
- **Technical Debt Reduction**: Requirements addressing system improvement needs
- **Risk Mitigation**: Requirements preventing or addressing system risks

### Integration Effectiveness

- **ADR Linkage**: All planned requirements linked to specific ADRs
- **Feature Traceability**: Clear path from requirement to user-facing capability
- **Documentation Currency**: Requirements documentation synchronized with implementation
- **Cross-Reference Integrity**: Valid links between requirements, ADRs, and features

## Quality Assurance

### Requirement Validation Checklist

- [ ] Clear, measurable acceptance criteria defined
- [ ] Stakeholder contact and approval process identified
- [ ] Business impact and deadline clearly specified
- [ ] Technical feasibility assessed and documented
- [ ] Dependencies mapped and validated
- [ ] Compliance evidence requirements defined

### Implementation Validation

- [ ] Related ADR addresses requirement completely
- [ ] Implementation satisfies all acceptance criteria
- [ ] Stakeholder approval received and documented
- [ ] Resulting features properly documented
- [ ] Compliance evidence collected and verified

## Getting Started

### For New Requirements

1. **Identify Source**: Who mandated this requirement and why?
2. **Assess Impact**: What happens if we don't implement this?
3. **Define Acceptance**: How will we know when it's satisfied?
4. **Plan Implementation**: What ADR decisions are needed?

### For Stakeholder Communication

1. **Regular Updates**: Automated status reporting to stakeholders
2. **Evidence Collection**: Systematic proof of requirement satisfaction
3. **Change Management**: Process for requirement modifications
4. **Completion Verification**: Formal acceptance and sign-off

### For Multi-Agent Teams

1. **Structured Format**: JSON schemas for consistent agent processing
2. **Validation Tools**: Automated checking of requirement completeness
3. **Template Usage**: Standard formats for efficient requirement capture
4. **Integration Workflows**: Seamless handoffs between requirement analysis and implementation

---

**Current Requirements**: Framework establishment phase
**Strategic Focus**: External constraint management and stakeholder alignment
**Last Updated**: 2025-01-XX
**Schema Version**: 1.0.0
**ADR Reference**: [ADR-0015](../adrs/adr-0015-reality-driven-development-flow.md)

_The REQUIREMENTS system ensures that external constraints and mandates are systematically captured, properly analyzed, architecturally addressed, and successfully implemented while maintaining full traceability and stakeholder communication throughout the process._

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
