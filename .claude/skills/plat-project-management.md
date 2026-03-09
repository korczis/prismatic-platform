# PLAT Project Management

Structured skill for managing Platform Architecture and Technology (PLAT) projects with standardized delivery phases, documentation, and enforcement protocols.

## Core Knowledge

PLAT projects follow standardized enterprise delivery methodology:
- **PLAT-XXX numbering**: Sequential project identification (PLAT-103, PLAT-104, etc.)
- **5-phase delivery**: Specification → Implementation → Testing → Enforcement → Documentation
- **Deliverable tracking**: Comprehensive artifact management and version control
- **Quality assurance**: Integration with platform quality gates and compliance protocols
- **Context preservation**: Complete project history and lessons learned

## PLAT Project Lifecycle

### Phase 1: Specification (PLAT-XXX-SPECIFICATION.md)
```bash
# Create project specification document
touch .claude/session-context/PLAT-XXX-SPECIFICATION.md

# Project specification template:
# - Executive Summary
# - Technical Requirements
# - Acceptance Criteria
# - Resource Requirements
# - Risk Assessment
# - Integration Points
```

### Phase 2: Implementation (PLAT-XXX-IMPLEMENTATION-SUMMARY.md)
```bash
# Implementation tracking
touch .claude/session-context/PLAT-XXX-IMPLEMENTATION-SUMMARY.md

# Track implementation progress:
mix plat.implementation --project XXX --status --metrics
mix plat.deliverables --count --completion-percentage
```

### Phase 3: Testing (PLAT-XXX-TESTING-COMPLETE.md)
```bash
# Comprehensive testing validation
mix test --comprehensive --regression-tests
mix plat.testing --project XXX --coverage --quality-gates

# Testing deliverables:
# - Unit tests with 100% coverage
# - Integration tests
# - Performance benchmarks
# - Regression test suite
```

### Phase 4: Enforcement (PLAT-XXX-ENFORCEMENT-COMPLETE.md)
```bash
# Automated enforcement integration
mix plat.enforcement --project XXX --pre-commit-hooks
mix plat.enforcement --automation --policy-enforcement

# Enforcement mechanisms:
# - Pre-commit hook integration
# - Automated policy validation
# - Continuous compliance monitoring
```

### Phase 5: Documentation (PLAT-XXX-DELIVERABLES.md)
```bash
# Final deliverables documentation
mix plat.deliverables --project XXX --comprehensive --archive

# Documentation completeness check:
# - Technical documentation
# - User guides
# - API documentation
# - Architecture decision records
```

## PLAT Project Examples

### PLAT-103: Automatic Session Compressor Enforcement
```bash
# Project components delivered:
# - Pre-commit hook v5.0 with Phase 3 integration
# - Session hygiene enforcer script (~350 LOC)
# - Automatic compression with archive support
# - Warning/advisory mode implementation
# - Complete documentation package

# Enforcement features:
# Size checking: >75KB warning, >100KB critical
# Age checking: >30 days warning
# Count checking: Max 50 active sessions
# Total size: Max 50MB directory limit
```

### PLAT-104-106: Implementation Summary Pattern
```bash
# Multi-phase project tracking
cat .claude/session-context/PLAT-104-106-implementation-summary.md

# Batch project management for related deliverables
mix plat.batch --projects 104,105,106 --status --coordination
```

## PLAT Project Commands

### Project Initialization
```bash
# Initialize new PLAT project
mix plat.init --number XXX --title "Project Title" --classification COSMIC

# Project structure creation
mix plat.scaffold --deliverables --testing-framework --documentation
```

### Project Status and Metrics
```bash
# Project dashboard
mix plat.status --all-projects --completion --quality-metrics

# Project health check
mix plat.health --project XXX --dependencies --integration-points
```

### Cross-Project Coordination
```bash
# Multi-project dependency analysis
mix plat.dependencies --analyze --cross-project --conflicts

# Portfolio-level planning
mix plat.portfolio --planning --resource-allocation --timeline
```

## PLAT Documentation Standards

### Project Context Files
```
.claude/session-context/
├── PLAT-XXX-SPECIFICATION.md          # Phase 1: Requirements
├── PLAT-XXX-IMPLEMENTATION-SUMMARY.md # Phase 2: Development
├── PLAT-XXX-TESTING-COMPLETE.md       # Phase 3: Validation
├── PLAT-XXX-ENFORCEMENT-COMPLETE.md   # Phase 4: Automation
├── PLAT-XXX-DELIVERABLES.md           # Phase 5: Documentation
└── PLAT-XXX-QUICKSTART.md             # User quick-start guide
```

### Standard Document Template
```markdown
# PLAT-XXX: Project Title - Phase Status

**Date**: YYYY-MM-DD
**Project**: PLAT-XXX
**Phase**: Implementation/Testing/Enforcement/Documentation
**Classification**: COSMIC CLEARANCE
**Authority**: ABSOLUTE ENFORCEMENT vX.X
**Status**: IN-PROGRESS/COMPLETE/PRODUCTION READY

## Executive Summary
Brief project overview and current status

## Deliverables
Comprehensive list of project outputs

## Technical Implementation
Detailed technical approach and architecture

## Quality Assurance
Testing strategy and validation results

## Integration Points
Platform integration and compatibility

## Success Metrics
Quantifiable project outcomes
```

## PLAT Quality Standards

### Deliverable Quality Gates
```bash
# Quality validation for PLAT deliverables
mix plat.quality --project XXX --gates --comprehensive

# Code quality requirements:
# - Zero compilation warnings
# - 100% test coverage for new code
# - Credo compliance
# - Documentation completeness
# - Integration test validation
```

### Project Completion Criteria
```bash
# PLAT project completion checklist
mix plat.completion --project XXX --checklist --validation

# Required for project closure:
# ✅ All deliverables completed and tested
# ✅ Documentation published and reviewed
# ✅ Integration tests passing
# ✅ Quality gates satisfied
# ✅ Enforcement mechanisms active
# ✅ User training materials available
```

## PLAT Integration Patterns

### Pre-Commit Hook Integration
```bash
# Standard PLAT enforcement integration pattern
.githooks/pre-commit enhancement with new phase:

# Phase X: PLAT-XXX Enforcement (PROJECT-NAME)
echo "Phase X: PLAT-XXX Enforcement (PROJECT-NAME)"
if [[ -f .githooks/plat-xxx-enforcer.sh ]]; then
    .githooks/plat-xxx-enforcer.sh --check --compliance
fi
```

### Platform Quality Integration
```bash
# PLAT projects integrate with platform quality systems
mix quality.gates --plat-projects --compliance

# Automatic quality tracking for PLAT deliverables
mix quality.track --plat-project XXX --metrics --trends
```

## PLAT Metrics and Reporting

### Project Portfolio Metrics
| Metric | Current | Target | Status |
|--------|---------|---------|---------|
| **Active PLAT Projects** | 3 | 5 | 📈 ON TRACK |
| **Completed Projects** | 103 | 110 | ✅ EXCELLENT |
| **Average Delivery Time** | 14 days | 21 days | ✅ AHEAD |
| **Quality Score Average** | 98/100 | 95/100 | ✅ EXCEEDS |

### Success Metrics Tracking
```bash
# Track PLAT project success metrics
mix plat.metrics --success-rate --delivery-time --quality-scores
mix plat.reporting --portfolio --trends --predictive-analysis
```

## Rules and Constraints

- **Sequential phase execution**: Each phase must complete before next phase
- **Deliverable completeness**: All specified outputs must be delivered
- **Quality gate compliance**: Platform quality standards must be maintained
- **Documentation mandatory**: Technical and user documentation required
- **Enforcement automation**: Manual processes must be automated where possible

## Anti-Patterns to Avoid

- Starting implementation without completed specification
- Skipping testing phase for "simple" changes
- Manual enforcement instead of automated validation
- Documentation as afterthought instead of parallel development
- Single-phase delivery without proper project structure

## Related Skills

- `archer-supreme-operations.md` - Mission-critical PLAT projects
- `quality-gates.md` - Quality validation for PLAT deliverables
- `session-context-management.md` - Project context preservation
- `platform-evolution-operations.md` - Evolution-related PLAT projects