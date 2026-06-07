# ADR-0036: Single Source of Truth Documentation

**Status:** Accepted  
**Date:** 2025-01-10  
**Tags:** documentation, governance, critical  
**Impacts:** All documentation, agent workflows, development processes  
**Related ADRs:** ADR-0001, ADR-0002, ADR-0006, ADR-0009  

---

## Summary

This ADR establishes a **CRITICAL requirement** that prevents knowledge duplication and fragmentation across documentation by enforcing single source of truth principles with comprehensive validation and enforcement mechanisms.

## Context

### Problem Statement

The project has experienced knowledge fragmentation with duplicate documentation files (AGENTS.md/AGENTS_FULL.md, MVP.md/PLAN.md) that create confusion, inconsistency, and maintenance overhead. This violates fundamental information architecture principles and creates significant risks:

1. **Knowledge Fragmentation**: Multiple files containing overlapping information
2. **Inconsistency Risk**: Different versions of the same information in different files
3. **Maintenance Overhead**: Need to update multiple files for single conceptual changes
4. **Agent Confusion**: AI agents unsure which source is authoritative
5. **Development Friction**: Time wasted navigating redundant documentation
6. **Quality Degradation**: Inconsistent information leading to poor decision-making

### Current State Analysis

**Identified Duplications (Resolved)**:
- AGENTS.md + AGENTS_FULL.md → Consolidated to single AGENTS.md
- MVP.md + PLAN.md → Consolidated to comprehensive MVP.md  
- Removed duplicate files to prevent future confusion

**Systemic Issues**:
- No formal policy preventing duplication
- Lack of automated detection of knowledge fragmentation
- No enforcement mechanisms for single source of truth
- Missing governance structure for documentation architecture

## Decision

**CRITICAL REQUIREMENT**: Establish and enforce **Single Source of Truth (SSOT)** principles across all project documentation with zero tolerance for knowledge duplication.

### Core Principles

1. **One Source, One Truth**: Each piece of knowledge exists in exactly one authoritative location
2. **Reference, Don't Duplicate**: Use cross-references and links instead of copying information
3. **Hierarchical Authority**: Clear hierarchy of authoritative sources for different domains
4. **Automated Enforcement**: Tool-based validation to prevent violations
5. **Agent Compliance**: All AI agents must follow SSOT principles

### Authoritative Source Hierarchy

**Tier 1: Foundational Documents**
- **README.md** - Project overview, setup, key concepts
- **AGENTS.md** - Complete agent behavioral guidelines and standards
- **MVP.md** - Current development status, sprint planning, coordination

**Tier 2: Architecture & Governance**  
- **docs/adrs/** - All architectural decisions (ADR-XXXX format)
- **docs/ideas/** - Innovation proposals (IDEA-XXXX format)
- **docs/schemas/** - Validation schemas and data structures

**Tier 3: Specialized Documentation**
- **lib/*/README.md** - Module-specific implementation details
- **.llm/** - Agent-specific instructions (reference Tier 1)
- **.editors/** - Editor configurations and tooling

### Prohibited Practices

**FORBIDDEN PATTERNS**:

1. **Knowledge Duplication**:
   ```bash
   # ❌ FORBIDDEN - Multiple files with same information
   AGENTS.md + AGENTS_FULL.md
   MVP.md + PLAN.md
   README.md + PROJECT_OVERVIEW.md
   ```

2. **Content Copying**:
   ```markdown
   <!-- ❌ FORBIDDEN - Copying content instead of referencing -->
   ## Agent Guidelines (copied from AGENTS.md)
   All agents must follow these rules...
   
   <!-- ✅ CORRECT - Reference authoritative source -->
   ## Agent Guidelines
   See [AGENTS.md](../../AGENTS.md) for complete behavioral guidelines.
   ```

3. **Scattered Related Information**:
   ```bash
   # ❌ FORBIDDEN - Related concepts in multiple files
   project-status-1.md
   project-status-2.md
   current-plan.md
   development-status.md
   ```

### Required Patterns

**MANDATED APPROACHES**:

1. **Cross-Reference Links**:
   ```markdown
   For complete setup instructions, see [README.md](../../README.md).
   Agent behavioral guidelines are in [AGENTS.md](../../AGENTS.md).
   Current development status tracked in [MVP.md](../development/MVP.md).
   ```

2. **Hierarchical Inclusions**:
   ```markdown
   ## Quick Reference
   This section provides key commands from [AGENTS.md](../../AGENTS.md#quick-commands).
   For complete documentation, see the authoritative source.
   ```

3. **Centralized Indexes**:
   ```markdown
   ## Documentation Map
   - [Project Overview](../../README.md) - Start here
   - [Agent Guidelines](../../AGENTS.md) - Behavioral standards  
   - [Development Status](../development/MVP.md) - Current progress
   - [Architecture Decisions](../) - All ADRs
   ```

### Enforcement Mechanisms

**Automated Validation**:

1. **Pre-commit Hooks**:
   ```bash
   # Add to pre-commit validation
   mix docs.validate --ssot-check
   mix docs.detect-duplicates
   ```

2. **CI/CD Pipeline**:
   ```yaml
   # GitLab CI integration
   validate-documentation:
     script:
       - mix docs.validate --strict --ssot
       - mix docs.cross-reference --validate
   ```

3. **Mix Tasks** (Dot notation required):
   ```bash
   mix docs.validate --ssot          # Single source of truth validation
   mix docs.detect.duplicates        # Find potential duplications  
   mix docs.cross.reference          # Validate all cross-references
   ```

**Manual Reviews**:
- All PRs with documentation changes require SSOT compliance review
- Monthly documentation architecture audits
- Agent compliance verification in code reviews

### Agent-Specific Requirements

**AI Agent Obligations**:

1. **Never Create Duplicates**: Agents must check for existing authoritative sources before creating new documentation
2. **Reference, Don't Copy**: Use cross-references instead of duplicating content
3. **Validate Before Commit**: Run SSOT validation tools before any commit
4. **Ask When Uncertain**: Query humans when unsure about authoritative source hierarchy

**Agent Workflow**:
```bash
# Before creating any documentation
mix docs.validate --ssot-check
mix docs.search.existing "topic keywords"

# If similar content exists
# → Add to existing authoritative source
# → OR create cross-reference to existing source
# → NEVER duplicate content
```

### Transition Strategy

**Phase 1: Immediate (Completed)**:
- [x] Consolidate AGENTS.md/AGENTS_FULL.md → Single AGENTS.md
- [x] Consolidate MVP.md/PLAN.md → Comprehensive MVP.md
- [x] Remove duplicate files
- [x] Update all cross-references

**Phase 2: Tooling (2 weeks)**:
- [ ] Implement automated duplicate detection
- [ ] Add SSOT validation to precommit hooks
- [ ] Create Mix tasks for SSOT compliance
- [ ] Update CI/CD pipeline with SSOT validation

**Phase 3: Governance (1 week)**:
- [ ] Document SSOT principles in AGENTS.md
- [ ] Train all team members on SSOT requirements
- [ ] Establish review processes for documentation changes
- [ ] Create documentation architecture guidelines

## Consequences

### Positive Outcomes

**Immediate Benefits**:
- **Eliminated Confusion**: Single authoritative source for each domain
- **Reduced Maintenance**: Update information in one place only
- **Improved Consistency**: No contradictory information across files
- **Enhanced Navigation**: Clear paths to authoritative information
- **Agent Clarity**: AI agents know exactly where to find/update information

**Long-term Benefits**:
- **Scalable Information Architecture**: System scales without fragmentation
- **Quality Assurance**: Consistent, reliable information sources
- **Efficient Onboarding**: New contributors find information quickly
- **Maintainable Documentation**: Changes propagate correctly
- **Professional Standards**: Documentation matches enterprise quality

### Implementation Costs

**Development Effort**:
- Mix task development for SSOT validation (2-3 days)
- CI/CD pipeline updates (1 day)
- Pre-commit hook integration (1 day)
- Documentation updates and linking (1-2 days)

**Process Changes**:
- Team training on SSOT principles
- Updated code review processes
- Documentation creation workflows
- Agent behavioral updates

### Risk Mitigation

**Identified Risks & Mitigations**:

1. **Risk**: Teams accidentally create duplicates
   **Mitigation**: Automated validation prevents commits with duplicates

2. **Risk**: Information becomes too centralized and hard to navigate
   **Mitigation**: Rich cross-reference system and clear information hierarchy

3. **Risk**: Authoritative sources become too large
   **Mitigation**: Proper information architecture with logical sections

4. **Risk**: Cross-references break when files move
   **Mitigation**: Automated link validation in CI/CD pipeline

## Implementation Details

### Required Mix Tasks

Create new Mix tasks following ADR-0009 dot notation:

```bash
mix docs.validate.ssot           # Validate single source of truth compliance
mix docs.detect.duplicates       # Find potential content duplications
mix docs.cross.reference.check   # Validate all cross-references  
mix docs.architecture.analyze    # Analyze documentation structure
```

### Validation Rules

**Automated Checks**:
1. No two files contain substantially similar content (>70% similarity)
2. All cross-references point to existing, authoritative sources
3. No orphaned information (content not referenced from main hierarchy)
4. All agent instruction files properly reference authoritative sources
5. Editor configurations don't duplicate project standards

### Documentation Standards

**Cross-Reference Format**:
```markdown
<!-- ✅ CORRECT - Clear, contextual cross-reference -->
For complete agent behavioral guidelines, see [AGENTS.md](../../AGENTS.md#behavioral-guidelines).

<!-- ❌ INCORRECT - Vague or broken reference -->
See the agent file for more info.
```

**Hierarchical Organization**:
```
README.md (Project Overview)
├── AGENTS.md (Agent Guidelines)
├── MVP.md (Development Status)
├── docs/adrs/ (Architecture Decisions)
└── .llm/ (Agent Instructions - reference above)
```

## Success Metrics

**Quantitative Measures**:
- Zero duplicate content detected in validation scans
- 100% cross-reference link validity
- <2 seconds to find any piece of project information
- Zero documentation-related confusion reports

**Qualitative Measures**:
- Team confidence in documentation authority  
- Agent efficiency in following guidelines
- New contributor onboarding speed
- Documentation maintenance satisfaction

## Related ADRs

- **ADR-0001**: Core System Instructions - Establishes no-fabrication principles
- **ADR-0002**: Project Instructions & Workflow - Alpine-climbing methodology  
- **ADR-0006**: Documentation Synchronization - README sync requirements
- **ADR-0009**: Mix Task Architecture - Dot notation for validation tools

## Implementation Status

- [x] **Phase 1**: Document consolidation completed
- [ ] **Phase 2**: Automated tooling development
- [ ] **Phase 3**: Governance implementation
- [x] **ADR Creation**: This ADR documents the requirement

---

**CRITICAL ENFORCEMENT**: This ADR establishes a **zero-tolerance policy** for knowledge duplication. All agents, contributors, and automated systems must comply with Single Source of Truth principles. Violations will result in immediate remediation requirements and process improvements.

**Review Schedule**: Monthly documentation architecture audits to ensure continued compliance.

**Document Authority**: This ADR is the authoritative source for SSOT requirements in the Sig project.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
