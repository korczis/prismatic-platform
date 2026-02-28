# HAWKEYE PRISMATIC DENYLIST

**HARD DENYLIST of Prismatic Components NEVER to Reuse in Hawkeye**

**Created**: 2025-12-28
**Author**: BRAVO SQUAD Lead
**Mission**: GitLab Issue #1186 - Architectural Separation Enforcement
**Status**: ACTIVE - ENFORCED

---

## EXECUTIVE SUMMARY

This document defines the **HARD DENYLIST** of Prismatic components that must **NEVER** be imported, referenced, or reused in the Hawkeye visitor intelligence system. Violation of this denylist constitutes an **ARCHITECTURAL BREACH** requiring immediate correction.

**Key Statistics**:
- **650,456 lines** of Prismatic code audited
- **458 files** containing visitor intelligence patterns
- **27 high-risk subsystems** identified for complete exclusion
- **Risk Level**: CRITICAL - Cross-contamination would destroy Hawkeye's clean architecture

---

## ENFORCEMENT STRATEGY

### Automated Enforcement

1. **Pre-commit Hook**: Block any commit importing denylisted modules
2. **CI Pipeline Check**: Fail builds containing denylisted imports
3. **Mix Task Validation**: `mix hawkeye.verify --strict-isolation`
4. **Credo Rule**: Custom rule detecting Prismatic contamination

### Manual Review Protocol

1. **Code Review Checklist**: Explicit denylist verification
2. **Architecture Review Board**: Weekly audit of Hawkeye boundaries
3. **Incident Response**: Immediate rollback on violation detection

---

## CATEGORY 1: OSINT & INTELLIGENCE SYSTEMS

**Risk Level**: CRITICAL
**Reason**: Tightly coupled to Prismatic's investigation workflow, Czech-specific implementations

### DENYLISTED MODULES

```elixir
# NEVER IMPORT ANY OF THESE
Prismatic.OSINT.*                           # Entire OSINT namespace
Prismatic.Investigations.*                  # Investigation orchestration
Prismatic.Registries.*                      # Czech registry clients
Prismatic.IntelligenceFusion.*             # Intelligence correlation engine
```

### Specific Components

| Module | Lines | Risk | Reason |
|--------|-------|------|--------|
| `Prismatic.OSINT.InvestigationOrchestrator` | 52k | CRITICAL | Complex stateful orchestration |
| `Prismatic.OSINT.CzechProviders.*` | 2,396 | CRITICAL | Czech-specific, no US relevance |
| `Prismatic.OSINT.SourcesLoader` | 35k | HIGH | Loads 27K+ legacy sources |
| `Prismatic.OSINT.PersonInvestigationOrchestrator` | 20k | CRITICAL | Person-specific workflows |
| `Prismatic.Registries.JusticeClient` | 39k | CRITICAL | Czech justice system API |
| `Prismatic.Registries.AresClient` | 9.2k | HIGH | Czech business registry |
| `Prismatic.Registries.CuzkClient` | 21k | HIGH | Czech cadastral office |

**Business Rationale**: These modules contain Czech Republic-specific business logic, legal requirements, and data structures that have ZERO applicability to US-focused Hawkeye operations.

---

## CATEGORY 2: HUNTER.IO IMPLEMENTATION

**Risk Level**: HIGH
**Reason**: Located in wrong namespace, should be in Hawkeye

### DENYLISTED MODULE

```elixir
# THIS IS IN THE WRONG NAMESPACE - DO NOT IMPORT
PrismaticVisitorIntelligence.Enrichment.Providers.Hunter
```

**Issue**: 666 lines of Hunter.io code in Prismatic namespace only
**Solution**: Already reimplemented as `HawkeyeWeb.VisitorIntelligence.Providers.Hunter`
**Verification**: Hunter.io works in Hawkeye without any Prismatic dependency

---

## CATEGORY 3: MYCELIAL NETWORK & EVOLUTION

**Risk Level**: CRITICAL
**Reason**: Complex multi-agent consciousness system with deep coupling

### DENYLISTED MODULES

```elixir
Prismatic.Mycelium.*                        # Mycelial network infrastructure
Prismatic.Evolution.*                       # Genetic evolution engine
Prismatic.Genetics.*                        # Genetic algorithms
Prismatic.Transcendence.*                  # Consciousness emergence
```

### Specific Components

| Module | Risk | Reason |
|--------|------|--------|
| `Prismatic.Mycelium.PatternPropagator` | CRITICAL | Cross-agent state propagation |
| `Prismatic.Evolution.UltimateEvolutionEngine` | CRITICAL | Platform-wide evolution |
| `Prismatic.Genetics.Commander` | HIGH | 1,843 lines of genetic algorithms |
| `Prismatic.Transcendence.Production.Benchmarking` | HIGH | 2,127 lines of complex benchmarking |

**Business Rationale**: These systems implement platform-wide autonomous evolution and consciousness emergence. Hawkeye needs stable, predictable behavior, not self-modifying code.

---

## CATEGORY 4: SOCIAL & COGNITIVE SYSTEMS

**Risk Level**: HIGH
**Reason**: Experimental AI consciousness traits

### DENYLISTED MODULES

```elixir
Prismatic.Social.*                          # Social trait modeling
Prismatic.Modalities.*                      # Consciousness modalities
Prismatic.Cognition                         # Cognitive modeling
```

### Specific Components

| Module | Lines | Risk | Reason |
|--------|-------|------|--------|
| `Prismatic.Social.TraitsRegistry` | 3,398 | HIGH | Largest file, trait modeling |
| `Prismatic.Social.ModalitiesRegistry` | 2,482 | HIGH | Consciousness modalities |
| `Prismatic.Modalities` | 2,054 | MEDIUM | Abstract modality system |
| `Prismatic.Cognition` | 1,972 | MEDIUM | Cognitive architecture |

**Business Rationale**: These implement experimental consciousness and social modeling. Hawkeye needs concrete visitor intelligence, not philosophical AI experiments.

---

## CATEGORY 5: AIAD & SELF-EVOLUTION

**Risk Level**: CRITICAL
**Reason**: Self-modifying code infrastructure

### DENYLISTED MODULES

```elixir
Prismatic.AIAD.SelfEvolutionCoordinator    # 2,184 lines
Prismatic.SEADF.*                          # Self-evolving framework
Prismatic.Agents.Validation.NablaEngine    # 1,700 lines
```

**Business Rationale**: Self-modifying systems are antithetical to production stability requirements.

---

## CATEGORY 6: ORCHESTRATION & COORDINATION

**Risk Level**: HIGH
**Reason**: Overly complex abstractions

### DENYLISTED MODULES

```elixir
Prismatic.Orchestrator.ArtifactCollector    # 2,049 lines
Prismatic.Orchestration.OSINTOrchestrationAdapter  # 1,925 lines
Prismatic.AgentCoordination.*               # Multi-agent coordination
```

**Business Rationale**: These implement complex multi-agent orchestration patterns. Hawkeye uses simple, direct GenServer patterns.

---

## CATEGORY 7: MCP INFRASTRUCTURE

**Risk Level**: MEDIUM
**Reason**: Prismatic-specific MCP implementations

### DENYLISTED MODULES

```elixir
Prismatic.MCP.Tools                         # 2,016 lines
Prismatic.MCP.EmergenceOrchestrator        # 1,739 lines
Prismatic.MCP.Exec.Server                   # Complex execution server
```

**Exception**: `Prismatic.MCP.Resources` can be used for resource definitions only

---

## CATEGORY 8: STORAGE ADAPTERS

**Risk Level**: LOW (but still denylisted)
**Reason**: Hawkeye has its own storage patterns

### DENYLISTED MODULES

```elixir
PrismaticStorage.*                          # All storage adapters
PrismaticStorageEts.*                       # ETS adapter
PrismaticStorageEcto.*                      # Ecto adapter
PrismaticStorageMeilisearch.*               # Meilisearch adapter
PrismaticStorageKuzuDB.*                    # Graph database
```

**Business Rationale**: Hawkeye uses direct Ecto patterns, not abstract storage layers.

---

## CATEGORY 9: ENRICHMENT PROVIDERS (MISSING)

**Risk Level**: HIGH
**Reason**: Not implemented despite references

### MISSING BUT REFERENCED

```elixir
# THESE DON'T EXIST - DO NOT ATTEMPT TO USE
Prismatic.*.Lusha                           # No implementation found
Prismatic.*.IPInfo                          # Only mentioned in comments
Prismatic.*.MaxMind                         # Only mentioned in comments
Prismatic.*.PeopleDataLabs                  # No implementation found
```

**Finding**: These providers are mentioned in documentation but have NO actual implementation. Any attempt to use them would fail.

---

## ALLOWED EXCEPTIONS

### Safe to Use (Minimal Risk)

1. **Prismatic.Repo** - Database connection (shared infrastructure)
2. **Prismatic.Mailer** - Email delivery (shared infrastructure)
3. **Phoenix.PubSub** - Event broadcasting (Phoenix standard)
4. **Prismatic.MCP.Resources** - Resource definitions only (no logic)

### Requires Review

1. **Prismatic.Utils.DeterministicUUID** - Utility function (consider copying)
2. **Prismatic.Logging** - Logging utilities (consider standardizing)

---

## VERIFICATION COMMANDS

### Check for Violations

```bash
# Find any imports from Prismatic in Hawkeye
grep -r "alias Prismatic\." apps/prismatic_web/lib/hawkeye_web/
grep -r "import Prismatic\." apps/prismatic_web/lib/hawkeye_web/
grep -r "use Prismatic\." apps/prismatic_web/lib/hawkeye_web/

# Run strict isolation check
mix hawkeye.verify --strict-isolation

# Check compilation dependencies
mix xref graph --source apps/prismatic_web/lib/hawkeye_web
```

### Automated CI Check

```yaml
# .gitlab-ci.yml
hawkeye_isolation_check:
  script:
    - mix hawkeye.verify --strict-isolation
    - ./scripts/check-denylist.sh
  only:
    changes:
      - apps/prismatic_web/lib/hawkeye_web/**/*
```

---

## INCIDENT RESPONSE

### If Violation Detected

1. **IMMEDIATE**: Block deployment pipeline
2. **NOTIFY**: Architecture team within 15 minutes
3. **ROLLBACK**: Revert contaminated code
4. **AUDIT**: Full dependency audit of affected modules
5. **REMEDIATE**: Reimplement without Prismatic dependency
6. **POSTMORTEM**: Document how violation occurred

---

## RISK ASSESSMENT SUMMARY

| Category | Modules | Risk Level | Impact if Violated |
|----------|---------|------------|-------------------|
| OSINT & Intelligence | 150+ | CRITICAL | Complete architecture contamination |
| Hunter.io | 1 | HIGH | Namespace confusion |
| Mycelial Network | 20+ | CRITICAL | Unpredictable self-modification |
| Social/Cognitive | 15+ | HIGH | Unnecessary complexity |
| AIAD/Self-Evolution | 10+ | CRITICAL | Production instability |
| Orchestration | 8+ | HIGH | Over-engineering |
| MCP Infrastructure | 5+ | MEDIUM | Tight coupling |
| Storage Adapters | 10+ | LOW | Abstraction overhead |
| Missing Providers | 4 | HIGH | Runtime failures |

---

## ENFORCEMENT METRICS

- **Violations Detected**: Track monthly
- **Mean Time to Detection**: < 1 hour
- **Mean Time to Remediation**: < 4 hours
- **False Positive Rate**: Track and minimize

---

## REVISION HISTORY

- **2025-12-28**: Initial denylist created (BRAVO SQUAD)
- **Next Review**: 2026-01-28 (Monthly cadence)

---

## APPROVAL

**Architecture Lead**: ________________________
**Hawkeye Product Owner**: ____________________
**Security Officer**: __________________________

---

**END OF DENYLIST**

*This document is MANDATORY reading for all Hawkeye developers.*
*Violations will be tracked and reported to management.*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
