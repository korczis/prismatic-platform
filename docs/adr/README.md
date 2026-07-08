# Architecture Decision Records (ADRs)

**Total ADRs**: 32
**Last Updated**: 2025-11-15
**Status**: Active

---

## Quick Navigation

| ADR | Title | Status | Category | Impact |
|-----|-------|--------|----------|--------|
| [ADR-032](ADR-032-claude-code-v2-integration-strategy.md) | **Claude Code v2.0.42+ Integration Strategy** | ✅ PROPOSED | Platform Infrastructure | 🔴 CRITICAL |
| [ADR-031](ADR-031-string-to-atom-whitelist-policy.md) | String.to_atom Whitelist Policy | ✅ ACCEPTED | Security & Memory Safety | 🔴 CRITICAL |
| [ADR-030](ADR-030-decimal-guard-function-restriction.md) | Decimal Guard Function Restriction | ✅ ACCEPTED | Code Quality | 🟡 HIGH |
| [ADR-029](ADR-029-process-sleep-ban-in-production.md) | Process.sleep Ban in Production | ✅ ACCEPTED | Performance & Scalability | 🔴 CRITICAL |
| [ADR-028](ADR-028-meilisearch-vector-memory-integration.md) | Meilisearch Vector Memory Integration | ✅ ACCEPTED | Storage Architecture | 🟡 HIGH |
| [ADR-027](ADR-027-implementation-strategy-and-sequencing.md) | Implementation Strategy and Sequencing | ✅ ACCEPTED | Project Management | 🟢 MEDIUM |
| [ADR-026](ADR-013-to-026-comprehensive-implementation-adrs.md) | Comprehensive Implementation ADRs (13-26) | ✅ ACCEPTED | Multiple Domains | 🟡 HIGH |
| [ADR-012](ADR-012-agent-society-ops-integration.md) | Agent Society Ops Integration | ✅ ACCEPTED | Agent Coordination | 🟡 HIGH |
| [ADR-011](ADR-011-cognitive-trait-modality-system.md) | Cognitive Trait Modality System | ✅ ACCEPTED | AI Architecture | 🟢 MEDIUM |
| [ADR-010](ADR-010-telemetry-enhanced-monitoring.md) | Telemetry Enhanced Monitoring | ✅ ACCEPTED | Observability | 🟡 HIGH |
| [ADR-009](ADR-009-enhanced-security-rbac-classification.md) | Enhanced Security RBAC Classification | ✅ ACCEPTED | Security | 🔴 CRITICAL |
| [ADR-008](ADR-008-carousel-real-time-integration.md) | Carousel Real-Time Integration | ✅ ACCEPTED | UI/UX | 🟢 MEDIUM |
| [ADR-007](ADR-007-self-improving-adr-system.md) | Self-Improving ADR System | ✅ ACCEPTED | Documentation | 🟢 MEDIUM |
| [ADR-006](ADR-006-smalltalk-cognitive-modeling-integration.md) | Smalltalk Cognitive Modeling Integration | ✅ ACCEPTED | AI Architecture | 🟢 MEDIUM |
| [ADR-005](ADR-005-static-analysis-enforcement.md) | Static Analysis Enforcement | ✅ ACCEPTED | Code Quality | 🔴 CRITICAL |
| [ADR-005](ADR-005-lean4-formal-verification-integration.md) | Lean4 Formal Verification Integration | ✅ ACCEPTED | Quality Assurance | 🟡 HIGH |
| [ADR-004](ADR-004-telemetry-standardization.md) | Telemetry Standardization | ✅ ACCEPTED | Observability | 🟡 HIGH |
| [ADR-004](ADR-004-labs-sandboxed-environments.md) | Labs Sandboxed Environments | ✅ ACCEPTED | Development | 🟢 MEDIUM |
| [ADR-003](ADR-003-apps-registry-production-deployment.md) | Apps Registry Production Deployment | ✅ ACCEPTED | Deployment | 🟡 HIGH |
| [ADR-003](ADR-003-string-to-atom-whitelist-policy.md) | String.to_atom Whitelist Policy (Duplicate) | ✅ ACCEPTED | Security | 🔴 CRITICAL |
| [ADR-002](ADR-002-ops-suite-taxonomy-implementation.md) | Ops Suite Taxonomy Implementation | ✅ ACCEPTED | Platform Architecture | 🟢 MEDIUM |
| [ADR-002](ADR-002-decimal-guard-elimination.md) | Decimal Guard Elimination | ✅ ACCEPTED | Code Quality | 🟡 HIGH |
| [ADR-001](ADR-001-process-sleep-prohibition.md) | Process.sleep Prohibition | ✅ ACCEPTED | Performance | 🔴 CRITICAL |

---

## ADR Categories

### 🔴 Critical Platform Infrastructure
- **ADR-032**: Claude Code v2.0.42+ Integration (30 features, $1.4M value)
- **ADR-031**: String.to_atom Whitelist (Memory safety)
- **ADR-029**: Process.sleep Ban (Performance)
- **ADR-009**: RBAC Security (Access control)
- **ADR-005**: Static Analysis (Quality gates)
- **ADR-001**: Process.sleep Prohibition (Scalability)

### 🟡 High-Impact Features
- **ADR-028**: Meilisearch Vector Integration (Storage)
- **ADR-027**: Implementation Strategy (Project planning)
- **ADR-026**: Comprehensive Implementation (13-26)
- **ADR-012**: Agent Society Integration (Coordination)
- **ADR-010**: Telemetry Monitoring (Observability)
- **ADR-004**: Telemetry Standardization (Metrics)
- **ADR-003**: Apps Registry Deployment (Production)

### 🟢 Standard Features
- **ADR-011**: Cognitive Trait Modality (AI architecture)
- **ADR-008**: Carousel Real-Time (UI/UX)
- **ADR-007**: Self-Improving ADR (Documentation)
- **ADR-006**: Smalltalk Modeling (AI integration)
- **ADR-004**: Labs Sandboxes (Development)
- **ADR-002**: Ops Suite Taxonomy (Platform)

---

## Latest ADR: ADR-032 (Claude Code Integration)

### Executive Summary

**Strategic Decision**: Adopt comprehensive 4-wave integration of 30 Claude Code v2.0.42+ features

**Investment**: $188K-$305K over 16 weeks

**Returns**: $1.4M annual productivity gains

**ROI**: 745%-497% (first year)

**Payback**: 1.6-2.4 months

### Key Features

**Wave 1** (3-4 weeks, $24K-$36K):
- SubagentStop Hooks (P0, 950% ROI)
- Custom Model Selection (P0, 520% ROI)
- Extended Context + Prompt Caching (P1, 750% ROI)

**Wave 2** (4-5 weeks, $56K-$84K):
- Session Cost Tracking (P1, 800% ROI)
- Checkpointing System (P1, 500% ROI)
- Headless Mode (P1, 600% ROI)
- Resumable Sessions (P1, 400% ROI)

**Wave 3** (5-6 weeks, $60K-$90K):
- Plan Mode, Extended Thinking
- PreToolUse/PostToolUse Hooks
- LiteLLM Gateway, Dev Containers

**Wave 4** (4-5 weeks, $48K-$72K):
- UserPromptSubmit, PreCompact, Notification Hooks
- AWS Bedrock, Google Vertex AI

### Critical Prerequisites

⚠️ **BLOCKING**: Quality score must reach ≥50/100 (currently 0/100)

**Action Required**: 1-2 week dedicated quality sprint before Wave 1

---

## ADR Process

### Status Definitions

- **✅ PROPOSED**: Initial draft, under review
- **✅ ACCEPTED**: Decision approved, implementation may begin
- **⚠️ DEPRECATED**: No longer recommended, not yet replaced
- **❌ SUPERSEDED**: Replaced by newer ADR

### ADR Numbering

- Sequential numbering: ADR-0001, ADR-0002, etc.
- Leading zeros for proper sorting
- Never reuse numbers

### Creating New ADR

1. Copy [template](../shared/templates/adr-template.md)
2. Assign next sequential number (ADR-033)
3. Fill in all sections completely
4. Submit for architecture review board approval
5. Update this README index

---

## Related Documentation

- **[Master Integration Strategy](../../.claude/docs/CLAUDE-CODE-MASTER-INTEGRATION-STRATEGY.md)** - Complete 67-page technical spec for ADR-032
- **[Innovation Brainstorm](../../.claude/brainstorming/2025-11-15-claude-code-v2-042-innovation-brainstorm.md)** - Revolutionary capabilities analysis
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development specification
- **[Agent Registry](../../.claude/AGENT_REGISTRY.md)** - 192 agents catalog
- **[Quality Gates](../implementation/HYGIENE_IMPLEMENTATION_REPORT.md)** - Static analysis enforcement

---

## Quick Search

**By Topic**:
- Security: ADR-009, ADR-031, ADR-003
- Performance: ADR-001, ADR-029, ADR-002
- Quality: ADR-005, ADR-030, ADR-002
- Storage: ADR-028
- AI/ML: ADR-032, ADR-011, ADR-006
- Observability: ADR-010, ADR-004
- Platform: ADR-032, ADR-027, ADR-026

**By Date**:
- 2025-11: ADR-032 (Claude Code Integration)
- 2025-10: ADR-029, ADR-030, ADR-031 (Static analysis suite)
- Earlier: ADR-001 through ADR-028

---

**Last Updated**: 2025-11-15
**Maintainer**: Platform Architecture Team
**Review Cycle**: Quarterly

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
