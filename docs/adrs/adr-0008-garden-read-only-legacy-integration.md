# ADR-0008: Garden Read-Only Legacy Integration

**Status:** Accepted
**Date:** 2024-12-19
**Authors:** Tomas Korcak
**Reviewers:** Prismatic Core Team
**Tags:** garden, legacy-integration, architecture, submodules, quality-assurance
**Impact Level:** Medium
**Affects:** Project structure, development workflow, documentation standards

<!-- NAV_START -->

## Navigation

**Current Location**: [Home](../../README.md) > [ADRs](../adrs/) > ADR-0008

### Quick Links

- **📚 [ADR Directory](./)** - Return to ADRs index
- **🏠 [Documentation Home](../../README.md)** - Main project documentation
- **🏗️ [Project Plan](../../PLAN.md)** - Current project status and coordination

### Related Documentation

- [ADR-0001: Core System Instructions](./adr-0001-core-system-instructions.md) - Foundational development principles
- [ADR-0002: Project Instructions & Workflow](./adr-0002-project-instructions-and-workflow.md) - Alpine-climbing methodology
- [Project Instructions](../../PROJECT_INSTRUCTIONS.md) - Development workflow guidelines
- [System Instructions](../../SYSTEM_INSTRUCTIONS.md) - Core development constraints
- [Documentation Standards](../../DOCUMENTATION_STANDARDS.md) - Formatting requirements
<!-- NAV_END -->

## Overview

Establish `garden/` as a **read-only curated space for legacy projects**, included via Git submodules, serving as an **inspiration source and seedbed ("sazenice")** for controlled, contract-driven adoption of legacy capabilities into the Prismatic/SIG codebase following strict quality standards.

## Context

### Background

The Prismatic project has access to multiple legacy projects containing valuable functionality that could enhance the current system. However, direct integration poses significant risks:

- **Runtime Pollution**: Direct imports could compromise system stability and architectural integrity
- **Quality Erosion**: Legacy code may not meet current strict quality standards (doctests, typespecs, telemetry)
- **License Drift**: Unclear provenance and licensing compliance
- **Technical Debt**: Uncontrolled integration could introduce maintenance burdens
- **Documentation Inconsistency**: Legacy code lacks the comprehensive documentation standards required

The project follows strict alpine-climbing methodology per [ADR-0002](./adr-0002-project-instructions-and-workflow.md), requiring small, safe, sequential steps with full alignment before implementation.

### Problem Statement

**How can we systematically leverage valuable legacy code while maintaining strict quality standards, architectural integrity, and compliance with our alpine-climbing workflow?**

Current challenges:

- No systematic way to study, document, and evaluate legacy capabilities
- Risk of ad-hoc integration bypassing quality gates
- Lack of provenance tracking for adopted functionality
- No clear process for selective feature adoption
- Potential conflicts with [ADR-0001](./adr-0001-core-system-instructions.md) non-fabrication constraints

### Forces and Constraints

#### Technical Forces

- **Quality Standards**: All code must meet strict compilation, testing, and documentation requirements per [ADR-0007](./adr-0007-strict-compilation-and-ci-consistency.md)
- **OTP Alignment**: Integration must follow Elixir/OTP patterns and Phoenix LiveView architecture
- **Type Safety**: Requires comprehensive typespecs and compile-time validation
- **Telemetry**: All adopted code must include proper instrumentation and monitoring
- **Test Coverage**: Comprehensive ExUnit, doctest, and property-based testing required

#### Business Forces

- **IP Provenance**: Clear licensing and attribution requirements
- **Development Velocity**: Balance learning from legacy vs. development speed
- **Risk Management**: Minimize runtime dependencies and failure modes
- **Compliance**: Ensure all adopted code meets regulatory and security standards

#### Quality Attributes

- **Maintainability**: Adopted code must integrate cleanly with existing architecture
- **Traceability**: Full audit trail from legacy source to current implementation
- **Modularity**: Clean contract boundaries via adapters and behaviors
- **Reproducibility**: Consistent build and test processes
- **Documentation**: 100% compliance with project documentation standards

## Decision

### Chosen Solution

**Establish `garden/` directory as a read-only legacy integration mechanism** with the following components:

1. **Garden Structure**: Legacy projects included as Git submodules in `garden/` directory
2. **Read-Only Policy**: No direct runtime imports or compilation of garden code
3. **Contract-Driven Adoption**: All transfers via behavior/protocol definitions and adapters
4. **Quality Equivalence**: Adopted features must meet identical standards as native code
5. **Provenance Tracking**: Comprehensive documentation of origin, licensing, and decisions
6. **CI Exclusion**: Garden code excluded from build pipeline and quality gates

### Key Components

1. **garden/** — Git submodules containing legacy projects (read-only)
2. **docs/garden/<repo>/capability-\*.md** — Capability Sheets documenting features, APIs, and adoption readiness
3. **docs/garden/provenance.md** — Central log of all adopted features with origin tracking
4. **lib/sig/** or **lib/prismatic/** — Adapters and behaviors providing clean contracts
5. **Garden Transfer Checklist** — Mandatory validation process for each adoption

### Integration Points

- **Zero Runtime Dependencies**: No `garden/` code executes in production
- **ADR Integration**: Each adoption requires ADR documentation and decision record
- **CI Pipeline**: Explicit exclusion of `garden/` from compilation and testing
- **Documentation Sync**: Garden adoptions trigger README updates per documentation standards
- **Quality Gates**: Full compliance with `mix precommit` and strict compilation requirements

## Alternatives Considered

### Alternative 1: `external/`

**Description:** Use conventional `external/` naming for legacy projects.

**Pros:**

- Industry-standard naming convention
- Clear separation of external dependencies
- Familiar to developers from other projects

**Cons:**

- Generic naming lacks metaphorical alignment with Prismatic philosophy
- Doesn't convey the curated, organic growth concept
- Less evocative of the "seedbed" and "sazenice" workflow

**Why rejected:** The `garden/` metaphor better reflects the curated, organic approach to legacy integration and aligns with Prismatic's philosophical framework.

### Alternative 2: Direct vendoring/copying

**Description:** Copy legacy code directly into project structure for modification.

**Pros:**

- Complete control over code without submodule complexity
- No external dependencies or version management
- Immediate availability for modification

**Cons:**

- Violates provenance and traceability requirements
- Creates maintenance burden for upstream changes
- Bloats repository with potentially unused code
- Conflicts with minimalism principles from [ADR-0001](./adr-0001-core-system-instructions.md)

**Why rejected:** Compromises traceability, increases maintenance overhead, and conflicts with project minimalism principles.

### Alternative 3: Status quo (ignore legacy)

**Description:** Continue development without leveraging existing legacy projects.

**Pros:**

- Zero integration overhead or complexity
- No licensing or provenance concerns
- Complete architectural control and consistency
- Avoids potential technical debt from legacy code

**Cons:**

- Wastes valuable existing intellectual property
- May result in reinventing proven solutions
- Slower development of complex features already implemented
- Misses opportunities for learning and improvement

**Why rejected:** Prevents leveraging valuable existing work and learning opportunities that could accelerate development.

## Implementation Plan

### Phase 1: Establish Garden Infrastructure (2 weeks)

**Goals:** Create foundational garden structure and documentation.

**Deliverables:**

- Create `garden/` directory with `.gitignore` exclusions
- Update `.gitattributes` to exclude garden from language statistics
- Create Capability Sheet template in `docs/garden/templates/`
- Initialize `docs/garden/provenance.md` log
- Update CI configuration to exclude `garden/` from builds

**Success Criteria:**

- Garden directory exists and is excluded from CI/CD pipeline
- Documentation templates are ready for use
- First submodule can be added without affecting build process

**Risks:**

- Git submodule complexity - **Mitigation**: Document clear procedures, use locked commits
- CI configuration errors - **Mitigation**: Test CI exclusion thoroughly before first adoption

### Phase 2: Documentation & Process Integration (1 week)

**Goals:** Update all project documentation to include garden processes.

**Deliverables:**

- Update README.md with Garden section
- Enhance PROJECT_INSTRUCTIONS.md with garden workflow
- Add garden constraints to SYSTEM_INSTRUCTIONS.md
- Create Garden Transfer Checklist
- Update AGENTS.md with garden usage rules

**Success Criteria:**

- All documentation validates with `mix docs.validate --strict`
- Garden processes clearly documented and cross-referenced
- Checklist ready for first adoption attempt

**Risks:**

- Documentation inconsistency - **Mitigation**: Use `mix docs.validate` and ADR cross-reference validation
- Process complexity - **Mitigation**: Keep initial process minimal but comprehensive

### Phase 3: First Adoption Pilot (3-4 weeks)

**Goals:** Complete first successful feature adoption to validate entire process.

**Deliverables:**

- Select minimal, high-value capability for pilot adoption
- Create first Capability Sheet
- Design and implement behavior/protocol contract
- Develop adapter with comprehensive tests
- Document provenance and update ADR

**Success Criteria:**

- Pilot feature passes all quality gates (`mix precommit`)
- Full test coverage and documentation compliance
- Clean separation between garden source and adopted implementation
- Process validation and refinement based on pilot experience

**Risks:**

- Complexity underestimation - **Mitigation**: Start with truly minimal feature
- Quality standard conflicts - **Mitigation**: Strict adherence to existing standards

### Resource Requirements

**Team Members:**

- Lead Developer: 1 person, 50% time commitment for 6 weeks
- Documentation Specialist: 1 person, 25% time commitment for 3 weeks
- Architecture Review: Core team, 2 hours per week for reviews

**Infrastructure:**

- Git submodule hosting (existing GitLab infrastructure)
- Documentation validation tools (existing mix tasks)
- CI/CD pipeline updates (minimal)

**Budget Estimate:**

- Development time: ~40 developer hours
- Infrastructure costs: $0 (using existing systems)
- Training costs: Minimal (leverages existing workflow)

### Dependencies

**Technical Dependencies:**

- Git submodule support in development environment
- CI/CD pipeline update capability
- Documentation validation tooling operational

**Business Dependencies:**

- Architecture team approval for process
- Legal review of licensing and provenance requirements
- Selection of first candidate legacy project

**External Dependencies:**

- Access to legacy project repositories
- Licensing compatibility verification
- Original authors' consent for attribution

## Consequences

### Positive Consequences

**Technical Benefits:**

- Safe study and evaluation of legacy code without runtime risks
- Systematic approach to feature adoption with quality guarantees
- Clear architectural boundaries via adapter pattern
- Comprehensive audit trail for all adopted functionality
- Zero impact on existing system stability and performance

**Business Benefits:**

- Accelerated development through reuse of proven solutions
- Reduced reinvention costs for complex features
- Clear IP provenance and licensing compliance
- Risk mitigation through controlled adoption process
- Learning opportunities from existing implementations

**Team Benefits:**

- Structured approach to legacy code evaluation
- Clear guidelines for adoption decisions
- Enhanced understanding of existing solutions
- Skill development through adapter implementation
- Reduced ambiguity about external code usage

### Negative Consequences

**Technical Challenges:**

- Additional complexity in project structure with submodules
- Overhead of maintaining garden projects and documentation
- Potential for garden projects to become outdated
- Extra work required for each adoption (adapters, contracts)
- Risk of accumulating unused garden projects

**Business Risks:**

- Slower initial adoption due to process overhead
- Potential licensing complications from legacy projects
- Resource allocation for documentation and maintenance
- Training requirements for team on new processes
- Possible resistance to structured adoption process

**Team Impact:**

- Learning curve for git submodule management
- Additional documentation requirements for each adoption
- More complex decision-making process for feature additions
- Potential frustration with adoption overhead
- Need for discipline in following garden processes

### Mitigation Strategies

1. **Submodule Complexity**: Provide clear documentation and scripts for common operations; use locked commits to avoid surprise updates.

2. **Process Overhead**: Keep adoption checklist minimal but comprehensive; automate documentation generation where possible.

3. **Garden Maintenance**: Regular review cycles to remove unused projects; clear criteria for garden project relevance.

4. **Team Resistance**: Start with high-value, low-complexity adoption to demonstrate benefits; provide training and support.

5. **Documentation Burden**: Leverage existing documentation standards and automation; integrate garden docs with existing validation tools.

## Success Metrics

### Key Performance Indicators (KPIs)

**Technical Metrics:**

- **Zero Runtime Dependencies**: 0 direct imports from `garden/` in production code
- **Quality Compliance**: 100% of adopted features pass `mix precommit` validation
- **Test Coverage**: Adopted features maintain project coverage thresholds (≥90%)
- **Documentation Quality**: All garden documentation passes `mix docs.validate --strict`
- **Build Performance**: No degradation in CI/CD pipeline performance due to garden exclusion

**Process Metrics:**

- **Adoption Success Rate**: ≥80% of attempted adoptions complete successfully
- **Time to Adoption**: Average ≤4 weeks from selection to production deployment
- **Quality Gate Pass Rate**: 100% of adoptions pass Garden Transfer Checklist
- **Documentation Compliance**: 100% of adoptions include complete provenance documentation
- **ADR Compliance**: All adoptions include appropriate ADR updates

**Business Metrics:**

- **Development Acceleration**: Measurable reduction in implementation time for features available in garden
- **Code Reuse Efficiency**: Percentage of adopted vs. reimplemented functionality
- **Technical Debt Prevention**: Zero introduction of legacy technical debt through garden adoptions
- **License Compliance**: 100% legal compliance for all adopted code
- **Team Satisfaction**: Positive team feedback on garden process utility

### Measurement Plan

**Automated Monitoring:**

- CI/CD pipeline validation of garden exclusion rules
- Automated documentation validation via existing mix tasks
- Test coverage reporting for adopted features
- Build time monitoring to ensure no performance degradation

**Manual Reviews:**

- Monthly garden project relevance assessment
- Quarterly adoption process effectiveness review
- Annual strategic review of garden value and overhead
- Semi-annual licensing and compliance audit

**Review Schedule:**

- **Weekly**: Monitor adoption progress and blockers during active adoptions
- **Monthly**: Review garden project status and maintenance needs
- **Quarterly**: Assess process effectiveness and team satisfaction
- **Annually**: Strategic review of garden concept relevance and evolution

## Risks and Assumptions

### Assumptions

1. **Team Discipline**: Team will consistently follow garden processes without shortcuts
   **Validation**: Training and code review processes
   **Risk if invalid**: Direct imports bypass quality gates, compromise system integrity

2. **Legacy Project Stability**: Garden projects will remain accessible and legally compliant
   **Validation**: License review and repository access verification
   **Risk if invalid**: Adoption work becomes stranded, legal compliance issues

3. **Maintenance Capacity**: Team has sufficient capacity for additional documentation and process overhead
   **Validation**: Resource planning and capacity assessment
   **Risk if invalid**: Process abandonment, incomplete documentation, quality degradation

4. **License Compatibility**: Legacy projects use compatible licenses allowing adaptation
   **Validation**: Legal review of all garden project licenses
   **Risk if invalid**: Cannot adopt valuable features, wasted evaluation effort

### Risks

**High-Impact Risks:**

1. **Direct Import Shortcuts**: Team bypasses adapter requirements for speed
   **Probability:** Medium
   **Impact:** High
   **Mitigation:** CI checks blocking direct `garden/` imports, code review enforcement, regular team reminders

2. **Garden Project Abandonment**: Submodules become unmaintained or inaccessible
   **Probability:** Low
   **Impact:** High
   **Mitigation:** Fork critical projects, document exit strategies, regular accessibility checks

**Medium-Impact Risks:**

1. **Process Overhead Resistance**: Team abandons garden process due to perceived complexity
   **Probability:** Medium
   **Impact:** Medium
   **Mitigation:** Start with high-value adoptions, streamline process based on experience, regular feedback collection

2. **Documentation Drift**: Garden documentation becomes outdated or incomplete
   **Probability:** Medium
   **Impact:** Medium
   **Mitigation:** Regular review cycles, automated validation, integration with existing doc standards

**Low-Impact Risks:**

1. **Submodule Management Complexity**: Git submodule operations cause developer friction
   **Probability:** High
   **Impact:** Low
   **Mitigation:** Clear documentation, automation scripts, training sessions

## Review and Updates

### Review Schedule

- **Initial Review:** 30 days after Phase 1 completion (garden infrastructure established)
- **Process Review:** 60 days after first successful adoption (Phase 3 completion)
- **Effectiveness Review:** 6 months after ADR acceptance (quarterly thereafter)
- **Strategic Review:** Annual assessment of garden concept value and evolution needs

### Update Triggers

This ADR should be reviewed and potentially updated when:

- First adoption reveals significant process gaps or inefficiencies
- Major changes to project structure or build system affect garden integration
- Legal or licensing requirements change affecting legacy code adoption
- Team feedback indicates process improvements or simplifications needed
- New technologies or approaches make current garden approach obsolete
- Significant changes to project quality standards or development workflow

### Success/Failure Criteria

**Success Indicators:**

- At least 3 successful feature adoptions within 6 months
- Zero direct runtime dependencies on garden code maintained
- Positive team feedback on process utility and manageability
- All adopted features pass quality gates and maintain standards
- Clear business value demonstrated through accelerated development

**Failure Indicators:**

- Multiple adoption attempts fail due to process overhead or complexity
- Team consistently bypasses garden processes for direct integration
- Garden projects accumulate without successful adoptions (unused overhead)
- Quality standards compromised through garden integration shortcuts
- Legal or licensing issues arise from inadequate provenance tracking

**Adaptation Criteria:**
If challenges arise but concept remains valuable:

- Simplify Garden Transfer Checklist based on experience
- Adjust documentation requirements for better developer experience
- Refine adoption criteria to focus on highest-value opportunities
- Enhance automation to reduce manual overhead

If fundamental issues arise:

- Mark ADR as "Failed" and create replacement ADR
- Document lessons learned for future integration approaches
- Plan migration away from garden concept if necessary

## References

### Documentation

- [ADR-0001: Core System Instructions](./adr-0001-core-system-instructions.md) - Non-fabrication constraints and Elixir-first approach
- [ADR-0002: Project Instructions & Workflow](./adr-0002-project-instructions-and-workflow.md) - Alpine-climbing methodology requirements
- [ADR-0006: Documentation Synchronization and Justfile Integration](./adr-0006-documentation-synchronization-and-justfile-integration.md) - Documentation standards
- [ADR-0007: Strict Compilation and CI Consistency](./adr-0007-strict-compilation-and-ci-consistency.md) - Quality gate requirements
- [Project Instructions](../../PROJECT_INSTRUCTIONS.md) - Development workflow guidelines
- [System Instructions](../../SYSTEM_INSTRUCTIONS.md) - Core development constraints
- [Documentation Standards](../../DOCUMENTATION_STANDARDS.md) - Formatting and validation requirements
- [Agents Guidelines](../../AGENTS.md) - Agent development standards and tool usage

### External Resources

- [Git Submodules Documentation](https://git-scm.com/book/en/v2/Git-Tools-Submodules) - Official Git submodule guidance
- [Phoenix Framework Best Practices](https://hexdocs.pm/phoenix/overview.html) - Framework integration patterns
- [Elixir OTP Design Principles](https://elixir-lang.org/getting-started/mix-otp/introduction-to-mix.html) - Architecture alignment
- [Software Architecture Decision Records](https://adr.github.io/) - ADR methodology and best practices

### Tools and Utilities

- `mix docs.validate` - Documentation validation and compliance checking
- `mix precommit` - Comprehensive quality gate validation
- `mix adr.validate` - ADR compliance and cross-reference validation
- `mix compile --strict --all --force --warnings-as-errors` - Mandatory strict compilation
- Git submodule management commands and workflows

---

**This ADR establishes garden/ as a disciplined, read-only approach to legacy integration that maintains strict quality standards while enabling systematic reuse of valuable existing code through controlled, contract-driven adoption processes.**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
