# Scripts Mycelial Network Pattern

**Version**: 1.0.0
**Created**: 2025-01-27
**Status**: ACTIVE
**Classification**: Infrastructure Pattern

---

## Overview

This pattern documents the mycelial network structure of the `scripts/` directory in the Prismatic Platform. The network consists of 5 primary clusters connected through shared libraries, common patterns, and orchestrator dispatch mechanisms.

## Network Architecture

```
                              +------------------+
                              |   lib/common.sh  |
                              |   (531 LOC)      |
                              |   Central Node   |
                              +--------+---------+
                                       |
              +------------------------+------------------------+
              |                        |                        |
    +---------v--------+     +---------v--------+     +---------v--------+
    |  QUALITY CLUSTER |     | DEPLOYMENT CLSTR |     |  SETUP CLUSTER   |
    |   (~45 scripts)  |     |   (~35 scripts)  |     |   (~25 scripts)  |
    |  quality.sh      |     |  deploy.sh       |     |  setup.sh        |
    +--------+---------+     +---------+--------+     +---------+--------+
             |                         |                        |
    +--------v--------+      +---------v--------+     +---------v--------+
    | VERIFICATION    |      | ENFORCEMENT      |     | OSINT CLUSTER    |
    | CLUSTER         |      | CLUSTER          |     | (~20 scripts)    |
    | (~30 scripts)   |      | (~40 scripts)    |     | osint.sh         |
    | verify.sh       |      | enforce.sh       |     +-----------------+
    +-----------------+      +------------------+

                              +------------------+
                              |  lib/steroid.sh  |
                              |   (953 LOC)      |
                              |  Enhancement     |
                              +------------------+
```

## Cluster Definitions

### 1. QUALITY Cluster

**Orchestrator**: `scripts/quality.sh`
**Purpose**: Code quality assurance, static analysis, testing
**Script Count**: ~45 scripts

#### Member Scripts
| Script | Function | Sourcing |
|--------|----------|----------|
| `quality.sh` | Unified quality control center | common.sh |
| `quality-full.sh` | Full quality analysis | - |
| `quality-quick.sh` | Quick quality checks | - |
| `quality-v2.sh` | Parallel quality control | - |
| `credo-fast.sh` | Fast credo checks | - |
| `credo-pre-commit-hook.sh` | Credo pre-commit | - |
| `hygiene-check.sh` | Static hygiene scan | - |
| `coverage-analysis.sh` | Test coverage analysis | - |
| `calculate-qdp.sh` | Quality debt calculation | - |
| `enhanced-qdp-discovery.sh` | Comprehensive QDP tracking | pipefail |
| `ci-qdp-check.sh` | CI QDP validation | - |
| `ci-qdp-gate.sh` | CI QDP gate | - |
| `daily-qdp-elimination.sh` | Daily QDP elimination | - |

#### Data Flow
```
quality.sh
    |
    +-> quality-quick.sh (format, compile, hygiene)
    +-> quality-full.sh (all checks + dialyzer)
    +-> credo-fast.sh (credo subset)
    +-> hygiene-check.sh (static patterns)
    +-> coverage-analysis.sh (coverage report)
```

### 2. DEPLOYMENT Cluster

**Orchestrator**: `scripts/deploy.sh`
**Purpose**: Environment deployment, rollback, monitoring
**Script Count**: ~35 scripts

#### Member Scripts
| Script | Function | Sourcing |
|--------|----------|----------|
| `deploy.sh` | Unified deployment center | common.sh |
| `deploy-staging.sh` | Staging deployment | - |
| `deploy-production.sh` | Production deployment | - |
| `deploy-cer-staging.sh` | CER staging | - |
| `deploy-hawkeye.sh` | Hawkeye deployment | - |
| `deploy-ollama.sh` | Ollama deployment | - |
| `deploy-gen18-consciousness.sh` | Gen18 deployment | - |
| `deploy/fly-complete-redeploy.sh` | Complete fly redeploy | - |
| `deploy/production/deploy-secrets.sh` | Secrets deployment | - |
| `deploy/production/rollback-production.sh` | Production rollback | - |
| `deployment/blue-green/*.sh` | Blue-green deployment | - |
| `rollback/emergency-rollback.sh` | Emergency rollback | - |

#### Data Flow
```
deploy.sh
    |
    +-> quality.sh (pre-deploy validation)
    +-> deploy-staging.sh
    +-> deploy-production.sh
    +-> health checks
    +-> rollback on failure
```

### 3. VERIFICATION Cluster

**Orchestrator**: `scripts/verify.sh` (NEW)
**Purpose**: Validation, verification, assertion
**Script Count**: ~30 scripts

#### Member Scripts
| Script | Function | Sourcing |
|--------|----------|----------|
| `verify.sh` | Unified verification center | common.sh |
| `verify-deployment.sh` | Deployment verification | - |
| `verify-services.sh` | Service verification | - |
| `verify-production-secrets.sh` | Secrets verification | - |
| `verify-quality-debt-elimination.sh` | QDP verification | - |
| `verify-plat-103.sh` | PLAT-103 verification | - |
| `verify-session-compressor.sh` | Session verification | - |
| `validate-cer-deployment.sh` | CER validation | - |
| `validate-agent-references.sh` | Agent validation | - |
| `validate-claude-links.sh` | Claude links validation | - |
| `validate-parallel-execution.sh` | Parallel validation | - |
| `validate-gitlab-ci.sh` | CI validation | - |
| `verification/mandatory-success-verification.sh` | Mandatory verification | - |
| `golf-squad-validation.sh` | Golf squad validation | - |
| `golf-squad-code-validation.sh` | Code validation | - |

#### Data Flow
```
verify.sh
    |
    +-> verify-deployment.sh
    +-> verify-services.sh
    +-> validate-*.sh scripts
    +-> verification/*.sh
```

### 4. ENFORCEMENT Cluster

**Orchestrator**: `scripts/enforce.sh` (NEW)
**Purpose**: Policy enforcement, hooks, gates
**Script Count**: ~40 scripts

#### Member Scripts
| Script | Function | Sourcing |
|--------|----------|----------|
| `enforce.sh` | Unified enforcement center | common.sh |
| `pre-commit-orchestrator.sh` | Pre-commit orchestration | - |
| `pre-commit-no-mercy.sh` | No mercy pre-commit | - |
| `pre-commit-qdp.sh` | QDP pre-commit | - |
| `pre-commit-supreme-v2.sh` | Supreme pre-commit | - |
| `pre_commit_quality_gates.sh` | Quality gates pre-commit | - |
| `install-archer-supreme-hooks.sh` | Hook installation | - |
| `install-coverage-hooks.sh` | Coverage hooks | - |
| `install-no-mercy-hooks.sh` | No mercy hooks | - |
| `install-ultimate-enforcement-hooks.sh` | Ultimate hooks | - |
| `install-git-hooks.sh` | Git hooks | - |
| `setup-absolute-enforcement-v7.sh` | Enforcement v7 | - |
| `setup-quality-enforcement.sh` | Quality enforcement | - |
| `setup-qdp-enforcement.sh` | QDP enforcement | - |
| `setup-credo-enforcement.sh` | Credo enforcement | - |
| `setup-gitlab-enforcement.sh` | GitLab enforcement | - |
| `setup-hardwired-gating.sh` | Hardwired gating | - |
| `setup-core-lock-enforcement.sh` | Core lock | - |
| `enforce-no-verify-prohibition.sh` | No-verify prohibition | - |
| `error-handling-propagator.sh` | Error propagation | - |
| `propagate-nmnd-enforcement.sh` | NM/ND propagation | - |
| `propagate-nabla-integration.sh` | Nabla propagation | - |

#### Data Flow
```
enforce.sh
    |
    +-> install-*-hooks.sh (hook installation)
    +-> setup-*-enforcement.sh (enforcement setup)
    +-> pre-commit-*.sh (pre-commit hooks)
    +-> propagate-*.sh (pattern propagation)
```

### 5. SETUP Cluster

**Orchestrator**: `scripts/setup.sh` (NEW)
**Purpose**: Environment setup, initialization, configuration
**Script Count**: ~25 scripts

#### Member Scripts
| Script | Function | Sourcing |
|--------|----------|----------|
| `setup.sh` | Unified setup center | common.sh |
| `setup-mcp-servers.sh` | MCP server setup | - |
| `setup-quality-gates.sh` | Quality gates setup | - |
| `setup-fly-deployment.sh` | Fly deployment setup | - |
| `setup-hbfs.sh` | HBFS setup | - |
| `setup-hooks.sh` | Hooks setup | - |
| `setup_deployment_quality_gates.sh` | Deployment gates | - |
| `bootstrap_osint_tools.sh` | OSINT tools bootstrap | - |
| `generate-staging-secrets.sh` | Staging secrets | - |
| `start-services.sh` | Service startup | - |
| `start-burn-in.sh` | Burn-in startup | - |
| `start-node1.sh` | Node 1 startup | - |
| `start-node2.sh` | Node 2 startup | - |
| `start-node3.sh` | Node 3 startup | - |
| `service-management.sh` | Service management | - |
| `nomad-services.sh` | Nomad services | - |

#### Data Flow
```
setup.sh
    |
    +-> setup-*.sh scripts
    +-> bootstrap_*.sh scripts
    +-> start-*.sh scripts
    +-> service-management.sh
```

### 6. OSINT Cluster (Specialized)

**Orchestrator**: `scripts/osint.sh` (NEW)
**Purpose**: OSINT operations, intelligence gathering
**Script Count**: ~20 scripts

#### Member Scripts
| Script | Function | Sourcing |
|--------|----------|----------|
| `osint.sh` | Unified OSINT center | common.sh |
| `bootstrap_osint_tools.sh` | OSINT tools bootstrap | - |
| `test-osint-e2e.sh` | OSINT E2E testing | - |
| `deploy_real_intelligence.sh` | Intelligence deployment | - |
| `hawkeye/*.sh` | Hawkeye scripts | - |

## Shared Libraries

### lib/common.sh (531 LOC)
Central shared library providing:
- Color support and logging functions
- Validation utilities
- Git helpers
- Progress indicators
- Error handling
- Timer functions
- Script initialization/completion

### lib/steroid.sh (953 LOC)
Enhanced library providing:
- Parallel execution engine
- Intelligent caching
- Performance benchmarking
- Resource monitoring
- Self-healing mechanisms
- Progress dashboards
- Notifications
- Security hardening

## Pattern Enforcement Rules

### 1. shared-lib Pattern
**Rule**: All cluster orchestrators MUST source `lib/common.sh`
**Implementation**:
```bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/common.sh"
```

### 2. error-handling Pattern
**Rule**: All scripts MUST use strict error handling
**Implementation**:
```bash
set -Eeuo pipefail
```

### 3. orchestrator-dispatch Pattern
**Rule**: Each cluster MUST have a central orchestrator that dispatches to member scripts
**Implementation**:
```bash
# Orchestrator template
case "$CMD" in
    subcmd1) run_subcmd1 ;;
    subcmd2) run_subcmd2 ;;
    *) show_help ;;
esac
```

## Cross-Cluster Dependencies

```
QUALITY <---> ENFORCEMENT
   |              |
   v              v
VERIFICATION <-> DEPLOYMENT
   |              |
   v              v
SETUP <-------> OSINT
```

### Dependency Matrix
| Cluster | Depends On |
|---------|------------|
| QUALITY | lib/common.sh |
| DEPLOYMENT | QUALITY, lib/common.sh |
| VERIFICATION | QUALITY, lib/common.sh |
| ENFORCEMENT | QUALITY, VERIFICATION, lib/common.sh |
| SETUP | lib/common.sh |
| OSINT | SETUP, lib/common.sh |

## Propagation Rules

### Pattern Propagation Order
1. `lib/common.sh` updates propagate to ALL clusters
2. `lib/steroid.sh` updates propagate to performance-critical scripts
3. Error handling changes propagate via `error-handling-propagator.sh`
4. Enforcement changes propagate via `propagate-nmnd-enforcement.sh`

### Mycelial Signal Flow
```
lib/common.sh (ROOT)
    |
    +-> Cluster Orchestrators
        |
        +-> Member Scripts
            |
            +-> Hooks/Enforcement
```

## Compliance Requirements

### NO MERCY / NO DOUBTS Doctrine
- All orchestrators MUST enforce quality gates
- No bypass flags allowed
- All failures MUST be reported

### Stack-Based Tracking
- Each cluster operation creates a stack frame
- Cross-cluster calls maintain frame continuity
- Rollback operates on stack state

## Metrics

| Metric | Value |
|--------|-------|
| Total Scripts | ~200 active |
| Clusters | 6 |
| Shared Libraries | 2 |
| Orchestrators | 6 (2 existing, 4 new) |
| Cross-Cluster Dependencies | 8 |
| Pattern Compliance | TARGET: 100% |

---

## Implementation Status

| Component | Status |
|-----------|--------|
| lib/common.sh | COMPLETE |
| lib/steroid.sh | COMPLETE |
| quality.sh | COMPLETE |
| deploy.sh | COMPLETE |
| verify.sh | NEW - CREATED |
| enforce.sh | NEW - CREATED |
| setup.sh | NEW - CREATED |
| osint.sh | NEW - CREATED |

---

*Mycelial Network Pattern v1.0.0 - Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
