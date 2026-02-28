# CORE PLATFORM LOCKDOWN - HP4 REVENUE FOCUS MODE

**Classification**: ARCHER SUPREME - ABSOLUTE LOCKDOWN AUTHORITY
**Effective Date**: 2025-12-08
**Status**: LOCKED - PRODUCTIZATION PHASE
**Authority**: ARCHER SUPREME Revenue Optimization Mandate

---

## EXECUTIVE SUMMARY

This document establishes a **COMPLETE LOCKDOWN** of all core platform components to enable pure **PRODUCTIZATION AND REVENUE FOCUS**. All core modifications are **FORBIDDEN** until HP4 milestone achievement.

**DIRECTIVE**: Focus 100% of engineering energy on PRODUCTS and SALES. Core platform is FROZEN.

---

## LOCKDOWN STATUS LEGEND

| Status | Meaning | Modification Allowed |
|--------|---------|---------------------|
| **FROZEN** | Zero changes permitted | NO |
| **STABLE** | API surface locked, internal optimizations only | CRITICAL BUGS ONLY |
| **MAINTENANCE-ONLY** | Security patches and critical fixes only | SECURITY/CRITICAL ONLY |
| **PRODUCTION-READY** | Production use, no feature additions | NO NEW FEATURES |

---

## CORE COMPONENT LOCKDOWN REGISTRY

### 1. IR 2.0 (Intermediate Representation) - FROZEN

**Location**: `apps/prismatic_ir_pvm/`
**Status**: FROZEN
**Lock Date**: 2025-12-08
**Specifications Locked**:
- `IR.Case` - Complete workflow DAG representation
- `IR.Node` - Single execution step with constraints
- `IR.Edge` - Dependency and data flow
- `IR.Validator` - Comprehensive validation suite
- IR Schema Spec v1.0 - `.aiad/ir-pvm/IR-SCHEMA-SPEC-V1.md`
- PVM Compiler and Executor
- All LLM integration modules

**Documentation**: `.aiad/ir-pvm/README.md`

**FORBIDDEN MODIFICATIONS**:
- Schema changes to IR.Case, IR.Node, IR.Edge
- New node types or edge types
- Validator rule modifications
- PVM instruction set changes
- Compiler optimizations
- LLM prompt engineering changes

**ALLOWED**:
- Critical security patches (with HP4 approval)
- Production bug fixes (with HP4 approval)

---

### 2. AIAD Governance - MAINTENANCE-ONLY

**Location**: `.aiad/`
**Status**: MAINTENANCE-ONLY
**Lock Date**: 2025-12-08
**Components Locked**:
- Agent specifications (251 agents)
- Command definitions (94 commands)
- Pipeline definitions (31 pipelines)
- Bootstrap sequence
- Adapter configurations
- Manifest schema
- Indexer runtime
- Loader and validator

**FORBIDDEN MODIFICATIONS**:
- New agents (unless for PRODUCT features)
- New commands (unless for PRODUCT features)
- New pipelines (unless for PRODUCT features)
- Schema changes
- Bootstrap sequence changes
- Adapter protocol changes

**ALLOWED**:
- Security patches
- Critical bug fixes
- Documentation updates for PRODUCTS

---

### 3. LLM Runtime API Surface - STABLE

**Location**: `apps/prismatic_ir_pvm/lib/llm/`
**Status**: STABLE
**Lock Date**: 2025-12-08
**API Surface Locked**:
- `LLM.ClientBehaviour` - Client interface contract
- `LLM.ClaudeClient` - Claude integration
- `LLM.GPT4Client` - GPT-4 integration
- `LLM.OllamaClient` - Local LLM integration
- `LLM.LMStudioClient` - LM Studio integration
- `LLM.IRGenerator` - IR generation from LLM
- `LLM.Prompts` - Prompt templates
- `LLM.Config` - Configuration
- `LLM.RateLimiter` - Rate limiting
- `LLM.MCPIntegration` - MCP bridge

**FORBIDDEN MODIFICATIONS**:
- Public API signature changes
- New client implementations
- Prompt template changes
- Configuration schema changes
- New integration points

**ALLOWED**:
- Internal optimizations (no API changes)
- Performance improvements (no API changes)
- Critical bug fixes

---

### 4. Storage Adapters - PRODUCTION-READY

**Location**: `apps/prismatic_storage_*`
**Status**: PRODUCTION-READY
**Lock Date**: 2025-12-08
**Adapters Locked**:
- `prismatic_storage_core` - Core traits and protocols
- `prismatic_storage_ets` - In-memory adapter
- `prismatic_storage_ecto` - PostgreSQL adapter
- `prismatic_storage_meilisearch` - Full-text search adapter
- `prismatic_storage_kuzudb` - Graph database adapter
- `prismatic_storage_redis` - Cache adapter
- `prismatic_storage_duckdb` - Analytics adapter
- `prismatic_storage` - Unified API

**FORBIDDEN MODIFICATIONS**:
- New adapters
- Trait changes in storage_core
- Protocol modifications
- API surface changes
- New storage backends

**ALLOWED**:
- Performance optimizations
- Critical bug fixes
- Production stability improvements

---

### 5. Security Policies - LOCKED

**Location**: `.aiad/policies/security.md`, `.claude/protocols/`
**Status**: LOCKED
**Lock Date**: 2025-12-08
**Policies Locked**:
- Authentication & Authorization
- Data Protection
- Input Validation
- Secrets Management
- Incident Response
- Compliance requirements

**FORBIDDEN MODIFICATIONS**:
- Policy changes
- Security relaxation
- Compliance exemptions

**ALLOWED**:
- Security strengthening
- New security measures
- Vulnerability patches

---

### 6. Agent Orchestration Core - FROZEN

**Location**: `apps/prismatic_agents/lib/prismatic_agents/`
**Status**: FROZEN
**Lock Date**: 2025-12-08
**Components Locked**:
- `orchestrator.ex` - Agent orchestration core
- `agent.ex` - Base agent behavior
- `coordination/` - All coordination modules
- `supreme_coordination/` - Strategic/tactical command
- `capability/` - Capability registry and router
- `runtime/` - Agent runtime

**FORBIDDEN MODIFICATIONS**:
- Orchestration logic changes
- Agent behavior modifications
- Coordination protocol changes
- Capability system changes
- Runtime modifications

**ALLOWED**:
- Critical bug fixes only

---

### 7. MCP Infrastructure - FROZEN

**Location**: `apps/prismatic_mcp/`
**Status**: FROZEN
**Lock Date**: 2025-12-08
**Components Locked**:
- MCP Server implementation
- Blackboard system
- Tool definitions (27 production tools)
- Client integration
- Telemetry

**FORBIDDEN MODIFICATIONS**:
- New tools (unless for PRODUCTS)
- Protocol changes
- Blackboard modifications
- Server architecture changes

**ALLOWED**:
- Critical security patches
- Production stability fixes

---

### 8. Quality Gates Infrastructure - FROZEN

**Location**: `lib/mix/tasks/quality.*.ex`, `.githooks/`
**Status**: FROZEN
**Lock Date**: 2025-12-08
**Components Locked**:
- `mix quality.gates`
- Pre-commit hooks
- QDP enforcement framework
- All 13 quality domains

**FORBIDDEN MODIFICATIONS**:
- Quality gate relaxation
- Enforcement bypass
- Threshold changes
- Hook modifications

**ALLOWED**:
- Quality strengthening only

---

## EXPERIMENTAL/SANDBOX MODULES - DISABLED

The following modules are marked as **DISABLED** for productization phase:

| Module | Location | Status | Action |
|--------|----------|--------|--------|
| AIAD Sandbox | `.aiad/sandbox/` | DISABLED | No development |
| Workflows Sandbox | `.aiad/workflows-sandbox/` | DISABLED | No development |
| Standards Sandbox | `.aiad/languages/elixir/standards-sandbox/` | DISABLED | No development |
| Test Coordination Demo | `apps/prismatic_agents/lib/test_coordination_demo.ex` | DISABLED | No usage |

---

## PRODUCT DEVELOPMENT GUIDELINES

### ALLOWED: Product Development Areas

Focus ALL engineering effort on these areas:

1. **CER (Czech Enterprise Report) Product**
   - Location: `apps/prismatic_cer/`
   - Status: ACTIVE DEVELOPMENT
   - Priority: REVENUE GENERATION

2. **Web Dashboard Features**
   - Location: `apps/prismatic_web/lib/prismatic_web/live/cer/`
   - Status: ACTIVE DEVELOPMENT
   - Priority: USER-FACING FEATURES

3. **OSINT Products**
   - Location: `apps/prismatic_osint_*/`
   - Status: ACTIVE DEVELOPMENT
   - Priority: REVENUE GENERATION

4. **Customer-Facing APIs**
   - Location: `apps/prismatic_web/lib/prismatic_web/controllers/api/`
   - Status: ACTIVE DEVELOPMENT
   - Priority: INTEGRATION READY

5. **Browser Automation (for products)**
   - Location: `apps/prismatic_browser/`
   - Status: ACTIVE DEVELOPMENT
   - Priority: DATA COLLECTION

6. **Crawler Infrastructure (for products)**
   - Location: `apps/prismatic_crawler/`
   - Status: ACTIVE DEVELOPMENT
   - Priority: DATA COLLECTION

### FORBIDDEN: Core Development Areas

Do NOT spend time on:

1. IR 2.0 architecture improvements
2. AIAD specification extensions
3. New storage adapters
4. New LLM integrations
5. Agent framework enhancements
6. MCP protocol extensions
7. Quality gate additions
8. Experimental features
9. Theoretical improvements
10. Architecture refactoring

---

## ENFORCEMENT MECHANISMS

### 1. Pre-Commit Hook Validation

The pre-commit hook will validate:

```bash
# Check for CORE modifications
CORE_PATHS=(
  "apps/prismatic_ir_pvm/"
  "apps/prismatic_agents/lib/prismatic_agents/orchestrator.ex"
  "apps/prismatic_agents/lib/prismatic_agents/agent.ex"
  "apps/prismatic_agents/lib/prismatic_agents/coordination/"
  "apps/prismatic_agents/lib/prismatic_agents/supreme_coordination/"
  "apps/prismatic_storage_core/"
  ".aiad/schemas/"
  ".aiad/bootstrap/"
  "apps/prismatic_mcp/"
)

# Block modifications unless HP4_OVERRIDE=true
```

### 2. Git Hook Installation

```bash
# Install CORE_LOCK enforcement
./scripts/setup-core-lock-enforcement.sh
```

### 3. CI/CD Pipeline Gate

The CI/CD pipeline will:
- Flag CORE modifications in MR description
- Require HP4 milestone approval for CORE changes
- Auto-label "core-modification" on affected MRs

---

## HP4 MILESTONE REQUIREMENTS

**Before ANY core modification is permitted**:

1. HP4 (High Priority 4) revenue milestone MUST be achieved
2. Product revenue targets MUST be met
3. Customer pipeline MUST be established
4. Sales process MUST be validated

**HP4 Definition**:
- Minimum viable product shipped to paying customers
- Revenue generation confirmed
- Product-market fit validated
- Sales repeatability demonstrated

---

## EXCEPTION PROCESS

### Critical Security Vulnerability

1. Document vulnerability with severity rating
2. Obtain written approval from product owner
3. Implement minimal fix only
4. Document in security incident log
5. Schedule proper fix for post-HP4

### Production Outage

1. Document outage with impact assessment
2. Implement hotfix with minimal scope
3. Document in incident report
4. Schedule proper fix for post-HP4

### All Other Cases

**DENIED** - Focus on products instead

---

## MONITORING AND COMPLIANCE

### Weekly Review

- Review all commits for CORE modifications
- Flag violations in weekly standup
- Update compliance dashboard

### Monthly Audit

- Full audit of CORE_LOCK compliance
- Report violations to stakeholders
- Adjust enforcement if needed

---

## WARNINGS

```
+------------------------------------------------------------------+
|                                                                  |
|   WARNING: REVENUE FOCUS MODE ACTIVE                             |
|                                                                  |
|   Core modifications are FORBIDDEN until HP4 achieved            |
|                                                                  |
|   Any core changes require HP4 milestone completion              |
|                                                                  |
|   Focus energy on PRODUCTS and SALES only                        |
|                                                                  |
|   Violators will be redirected to product development            |
|                                                                  |
+------------------------------------------------------------------+
```

---

## APPENDIX A: CORE PATH DEFINITIONS

```elixir
@core_frozen_paths [
  # IR 2.0 - FROZEN
  "apps/prismatic_ir_pvm/",

  # Agent Orchestration - FROZEN
  "apps/prismatic_agents/lib/prismatic_agents/orchestrator.ex",
  "apps/prismatic_agents/lib/prismatic_agents/agent.ex",
  "apps/prismatic_agents/lib/prismatic_agents/coordination/",
  "apps/prismatic_agents/lib/prismatic_agents/supreme_coordination/",
  "apps/prismatic_agents/lib/prismatic_agents/capability/",
  "apps/prismatic_agents/lib/prismatic_agents/runtime/",

  # Storage Core - PRODUCTION-READY
  "apps/prismatic_storage_core/",
  "apps/prismatic_storage/lib/prismatic_storage.ex",

  # AIAD Governance - MAINTENANCE-ONLY
  ".aiad/schemas/",
  ".aiad/bootstrap/",
  ".aiad/adapters/",
  ".aiad/manifest.toml",

  # MCP Infrastructure - FROZEN
  "apps/prismatic_mcp/",

  # Security Policies - LOCKED
  ".aiad/policies/security.md",
  ".claude/protocols/"
]

@core_stable_paths [
  # LLM Runtime API - STABLE
  "apps/prismatic_ir_pvm/lib/llm/"
]

@core_maintenance_paths [
  # AIAD Agents/Commands/Pipelines - MAINTENANCE-ONLY
  ".aiad/agents/",
  ".aiad/commands/",
  ".aiad/pipelines/"
]
```

---

## APPENDIX B: PRODUCT DEVELOPMENT PATHS

```elixir
@product_development_paths [
  # CER Product - ACTIVE
  "apps/prismatic_cer/",

  # Web Dashboard - ACTIVE
  "apps/prismatic_web/lib/prismatic_web/live/cer/",
  "apps/prismatic_web/lib/prismatic_web/controllers/api/cer_controller.ex",

  # OSINT Products - ACTIVE
  "apps/prismatic_osint_sources/",
  "apps/prismatic_osint_core/",
  "apps/prismatic_osint_business_financial/",
  "apps/prismatic_osint_czech_legal/",

  # Browser/Crawler - ACTIVE
  "apps/prismatic_browser/",
  "apps/prismatic_crawler/",

  # Customer-Facing Features - ACTIVE
  "apps/prismatic_web/lib/prismatic_web/live/",
  "apps/prismatic_web/lib/prismatic_web/controllers/api/"
]
```

---

## DOCUMENT CONTROL

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2025-12-08 | ARCHER SUPREME | Initial lockdown |

---

**REMEMBER**: Every hour spent on CORE is an hour NOT spent on REVENUE.

**FOCUS**: Ship products. Close sales. Generate revenue. HP4 first.

---

*This lockdown is enforced by ARCHER SUPREME with unlimited tactical authority.*
*Violations will be redirected to product development tasks.*
*No exceptions without HP4 milestone achievement.*

**LOCKDOWN EFFECTIVE IMMEDIATELY**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
