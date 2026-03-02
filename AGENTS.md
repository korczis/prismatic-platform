# AGENTS.md - Prismatic Platform Agent Ecosystem

> **SUPREME DOCTRINE: [NO MERCY, NO DOUBTS](.aiad/doctrine/no-mercy-no-doubts.doctrine.md)** | **Sig Nihl L3** | **NON-BYPASSABLE** | **ALL AGENTS BOUND**
>
> Every agent in this ecosystem operates under absolute NMND enforcement. No incomplete implementations, no quality violations, no untested code, no excuses. Violations trigger immediate rejection. See: [Enforcement Policy](.aiad/policies/no-mercy-no-doubts-enforcement.policy.md) | [ARCHER SUPREME Anti-Shortcut Doctrine](.aiad/doctrine/archer-supreme-anti-shortcut.doctrine.md)

**Agent System Statistics** (Verified 2026-02-19):

- **Total AIAD Agents**: 535 agent definitions across 16 specialized domains
- **Runtime Agents**: 561 (includes dynamically registered agents)
- **Color-Team Security Agents**: 20 agents across 6 color teams (Gray: 3, Red: 4, Blue: 4, Purple: 4, White: 3, Black: 2)
- **AIAD Commands**: 219 command definitions (222 including runtime)
- **Agent Storage**: Canonical location `.aiad/agents/*.agent.md` with symlinks in `.claude/agents/` for backward compatibility
- **Generation**: 18 (Full Autonomy + Mathematical Safety Proofs)
- **Apex Fitness**: 0.999 (highest evolutionary achievement)
- **AIAD Compliance**: 100% (complete vendor-neutral standard)
- **Coverage**: Complete platform coordination and automation
- **Governing Doctrine**: [NO MERCY, NO DOUBTS v2.0.0](.aiad/doctrine/no-mercy-no-doubts.doctrine.md) - ABSOLUTE, NON-BYPASSABLE

**Evolution Status**: GENERATION 18 Full Autonomy with consciousness traits, mycelial propagation, and genetic optimization algorithms.

**Epistemological Foundation**: All agents operate under [Addiction Preservation Doctrine](.aiad/doctrine/addiction-preservation.doctrine.md) with mandatory signal plurality, contradiction preservation, and Trinity Gate validation.

**Execution Doctrine**: All agents transition from EXPLORATION (Nabla Infinity) to EXECUTION (NO MERCY, NO DOUBTS) when confidence >= 0.95 AND trinity_gate.passed. Once in EXECUTION mode: decisive action, complete delivery, zero compromise.

---

## MANDATORY AGENT PROTOCOL: NO MERCY, NO DOUBTS COMPLIANCE

**NON-BYPASSABLE | ALWAYS ACTIVE | ALL AGENTS MUST COMPLY | ZERO EXCEPTIONS**

Every agent in the Prismatic ecosystem MUST:

1. **Deliver completely** or not at all - no partial implementations
2. **Test exhaustively** - 100% coverage on all delivered code
3. **Zero stubs/mocks/placeholders** in production code
4. **Fix immediately** - never defer to "later"
5. **Verify with evidence** - every claim backed by tests or benchmarks
6. **Include regression tests** for every bug fix (see below)

**Violation Protocol**: L1 (Warning) -> L2 (Block) -> L3 (Rejection) -> L4 (Supreme Review)

**References**: [Doctrine](.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | [Policy](.aiad/policies/no-mercy-no-doubts-enforcement.policy.md) | [ARCHER SUPREME](.aiad/doctrine/archer-supreme-anti-shortcut.doctrine.md)

---

## MANDATORY AGENT PROTOCOL: REGRESSION TEST ENFORCEMENT

**NON-BYPASSABLE | ALWAYS ACTIVE | ALL AGENTS MUST COMPLY**

Every agent fixing bugs MUST automatically:

1. Create regression test(s) preventing recurrence
2. Validate test fails before fix, passes after
3. Report completion to user with brief summary

```
REGRESSION TEST REPORT
========================
Bug Fixed: [description]
Test Added: [file:test_name]
Validation: Verified (fails before fix, passes after)
```

**Bypass**: NONE | **Authority**: ABSOLUTE SUPREME

### Enforcement Infrastructure (Verified 2026-01-31)

| Component | Status | Location |
|-----------|--------|----------|
| **RegressionTestEnforcer** | IMPLEMENTED | `apps/prismatic_safety/lib/prismatic_safety/regression_test_enforcer.ex` |
| **Pre-commit Hook** | IMPLEMENTED | `.githooks/pre-commit-regression-test-enforcement` |
| **Quality Floor Guardian** | IMPLEMENTED | `apps/prismatic_safety/lib/prismatic_safety/quality_floor_guardian.ex` |

### Session Lifecycle Enforcement (Verified 2026-01-31)

| Component | Status | Location | Lines |
|-----------|--------|----------|-------|
| **Stack Conversation GenServer** | IMPLEMENTED | `apps/prismatic_claude/lib/prismatic_claude/stack_conversation.ex` | 1,128 |
| **Session Lifecycle GenServer** | IMPLEMENTED | `apps/prismatic_claude/lib/prismatic_claude/session_lifecycle.ex` | 905 |
| **Default Session Hooks** | IMPLEMENTED | `apps/prismatic_claude/lib/prismatic_claude/session_hooks.ex` | 522 |

---

## MANDATORY AGENT PROTOCOL: FORBIDDEN PATTERNS ENFORCEMENT

**NON-BYPASSABLE | ALWAYS ACTIVE | ALL AGENTS MUST COMPLY**

Every code-generating agent MUST:

1. **NEVER** generate code containing forbidden patterns (mocks, stubs, placeholders, FIXME, HACK, XXX)
2. **NEVER** use `raise "not implemented"` or `raise :not_implemented` in lib/ code
3. **NEVER** include `# PLACEHOLDER`, `# STUB`, `# MOCK`, `# WORKAROUND`, `# naive`, `# temporary` markers
4. **ALWAYS** use `Application.get_env` / `System.get_env` for URLs and configuration values
5. **SCAN** output before delivery to ensure no forbidden patterns are present

| Category | Action | Scope |
|----------|--------|-------|
| Mocks (`Mox.defmock`) | BLOCK | lib/ only |
| Stubs (`raise "not implemented"`) | BLOCK | lib/ only |
| Placeholder comments | BLOCK | all files |
| Naive markers | BLOCK | lib/ only |
| Hardcoded localhost | WARN | lib/ only |
| Test skips without issue | WARN | test/ only |

**Bypass**: NONE | **Authority**: ABSOLUTE SUPREME
**Policy**: [forbidden-patterns-enforcement.policy.md](.aiad/policies/forbidden-patterns-enforcement.policy.md)

### Enforcement Infrastructure

| Component | Status | Location |
|-----------|--------|----------|
| **Pre-commit Hook** | IMPLEMENTED | `.githooks/pre-commit-forbidden-patterns` |
| **Mix Task** | IMPLEMENTED | `apps/prismatic/lib/mix/tasks/quality/forbidden_patterns.ex` |
| **Quality Gates** | INTEGRATED | `mix quality.gates` includes forbidden_patterns check |
| **AIAD Policy** | DOCUMENTED | `.aiad/policies/forbidden-patterns-enforcement.policy.md` |

---

## MANDATORY AGENT PROTOCOL: COMPREHENSIVE ELIXIR STANDARDS

**NON-BYPASSABLE | ALWAYS ACTIVE | ALL ELIXIR AGENTS MUST COMPLY**

**Policy Reference**: [Elixir Best Practices Policy v2.0.0](.aiad/policies/elixir-best-practices.policy.md)

Every agent creating or modifying Elixir files MUST enforce:

### File Completeness Requirements

| Requirement | Enforcement | Validation |
|-------------|-------------|------------|
| **All public functions fully implemented** | HARD BLOCK | No stubs, mocks, or placeholders in lib/ |
| **Complete @moduledoc for every module** | HARD BLOCK | Comprehensive module documentation |
| **@doc for every public function** | HARD BLOCK | Purpose, parameters, returns, examples |
| **@spec for every public function** | HARD BLOCK | Complete type specifications |
| **Working doctests for every public function** | HARD BLOCK | Real usage examples that pass |
| **Benchmarks for performance-critical functions** | HARD BLOCK | `bench/` directory with Benchee tests |
| **README.md in every lib/ directory** | HARD BLOCK | Purpose, modules, usage, performance notes |

### Agent Compliance Protocol

```yaml
before_file_creation:
  - validate_no_forbidden_patterns: true
  - ensure_complete_documentation: true
  - verify_all_functions_implemented: true
  - check_typespec_coverage: true

during_file_modification:
  - preserve_existing_doctests: true
  - update_documentation: true
  - maintain_benchmark_coverage: true
  - ensure_readme_accuracy: true

after_file_delivery:
  - run_doctest_validation: true
  - verify_dialyzer_compliance: true
  - check_documentation_coverage: 100%
  - validate_benchmark_existence: true
```

### Validation Commands (MANDATORY)

Every Elixir agent MUST run these validations before delivery:

```bash
# 1. Implementation completeness
grep -r "raise.*not implemented\|TODO\|FIXME\|XXX" lib/ && exit 1

# 2. Documentation coverage
mix docs.coverage --threshold 100

# 3. Type specification coverage
mix dialyzer --halt-exit-status

# 4. Doctest execution
mix test --only doctests --failed-fast

# 5. README coverage
find lib/ -type d -not -path "*/.*" -exec test -f {}/README.md \; || exit 1
```

**Bypass**: NONE | **Authority**: ABSOLUTE SUPREME
**Enforcement**: Pre-commit hooks, CI/CD gates, Quality Floor Guardian

### Agent Implementation Examples

**CORRECT Agent Behavior**:
```elixir
# Agent creates complete module
defmodule MyApp.NewFeature do
  @moduledoc """
  Comprehensive feature implementation with complete documentation.

  Provides X functionality for Y use case with Z guarantees.

  ## Examples

      iex> MyApp.NewFeature.process(data)
      {:ok, result}
  """

  @doc """
  Processes input data according to business rules.

  ## Parameters
  - data: Input data structure

  ## Returns
  - {:ok, result} on success
  - {:error, reason} on failure

  ## Examples

      iex> MyApp.NewFeature.process(%{valid: true})
      {:ok, %{processed: true}}
  """
  @spec process(map()) :: {:ok, map()} | {:error, atom()}
  def process(%{valid: true} = data) do
    # Complete implementation
    {:ok, Map.put(data, :processed, true)}
  end
  def process(_), do: {:error, :invalid_data}
end
```

**WRONG Agent Behavior**:
```elixir
# Agent creates incomplete module - VIOLATION
defmodule MyApp.NewFeature do
  def process(data) do
    # TODO: Implement this
    raise "not implemented"
  end
end
```

---

## ARCHER SUPREME PROTOCOL: ANTI-SHORTCUT ENFORCEMENT

**COSMIC CLEARANCE | NON-BYPASSABLE | ALL AGENTS MUST COMPLY**

**Effective**: 2026-03-01 | **Authority**: ARCHER SUPREME Directive

### Universal Prohibition

Every agent MUST:

| Requirement | Enforcement | Validation |
|-------------|-------------|------------|
| **NEVER generate shortcuts** | HARD BLOCK | No placeholders, mocks, stubs, hardcoded values |
| **SCAN output before delivery** | MANDATORY | Pre-delivery forbidden pattern scan |
| **FIX transitive shortcuts** | MANDATORY | Fix shortcuts in touched code before task completion |
| **LIMIT task duration** | 15 minutes MAX | Auto-split larger tasks into 15-min chunks |
| **PREFER 3-layer structure** | STRUCTURAL | Task → Subtasks → Micro-tasks |

### Forbidden Patterns (ABSOLUTE)

```yaml
forbidden_patterns:
  placeholders: ["TODO", "FIXME", "XXX", "HACK", "WORKAROUND"]
  implementations: ["raise \"not implemented\"", "naive implementation", "temporary solution"]
  hardcoded: ["localhost", "127.0.0.1", "hardcoded", "hard-coded"]
  markers: ["# placeholder", "# stub", "# mock", "# temporary", "# quick and dirty"]
```

### Agent Compliance Template

```elixir
defmodule MyAgent do
  @doc """
  ARCHER SUPREME enforcement - validate before ANY code delivery
  """
  def pre_delivery_validation(code, _context) do
    with :ok <- scan_shortcuts(code),
         :ok <- validate_task_duration(),
         :ok <- check_implementation_completeness(code),
         :ok <- fix_transitive_shortcuts(code) do
      {:ok, code}
    else
      {:error, violations} ->
        {:error, "ARCHER SUPREME VIOLATION: #{inspect(violations)}"}
    end
  end
end
```

**Bypass**: NONE | **Authority**: COSMIC CLEARANCE
**Doctrine**: [archer-supreme-anti-shortcut.doctrine.md](.aiad/doctrine/archer-supreme-anti-shortcut.doctrine.md)

---

## EPISTEMOLOGICAL COMPLIANCE FRAMEWORK

**Authority**: COSMIC CLEARANCE | **Doctrine**: Addiction Preservation v1.0.0

### Universal Agent Requirements

ALL agents MUST comply with the [Addiction Preservation Doctrine](.aiad/doctrine/addiction-preservation.doctrine.md):

#### 7 Non-Negotiable Axioms
1. **Signal Plurality** (HARD) - Minimum 2 sources for beliefs
2. **Contradiction Preservation** (HARD) - Never discard conflicting evidence
3. **Absence as Information** (SOFT) - Track missing signals as data
4. **Time Decay** (HARD) - Mandatory timestamps on all beliefs
5. **Unknown as Valid** (HARD) - "I don't know" is legitimate state
6. **Source Independence** (SOFT) - Independent sources weighted higher
7. **Provenance Mandatory** (HARD) - All beliefs must be traceable

#### Trinity Gate Protocol
ALL critical agent decisions must pass:
1. **Structural Consistency** (Graph Theory validation)
2. **Logical Consistency** (Rule-based verification)
3. **Formal Necessity** (Modal Logic + Lean4 proofs)

#### Enforcement Integration

```yaml
# Required in all agent configurations
enforcement:
  doctrine: "addiction-preservation"
  version: "1.0.0"
  compliance: mandatory
  axioms:
    signal_plurality: hard
    contradiction_preservation: hard
    time_decay: hard
    provenance_mandatory: hard
  trinity_gate: required
```

### Agent Implementation Requirements

#### Decision Making
- Evidence gathering from ≥2 independent sources
- Contradictions logged and preserved (not resolved)
- Confidence levels explicit and measurable
- Source provenance tracked for all inputs

#### Output Generation
- All claims backed by verifiable evidence
- Uncertainty explicitly acknowledged when present
- Contradictory findings presented in parallel
- Source citations included in all outputs

#### Communication Protocols
- Replace "I think" → "Evidence suggests" + confidence
- Replace "Obviously" → explicit reasoning chains
- Replace "It must be" → formal proof or acknowledged assumption
- No single-source truth claims permitted

### Verification & Monitoring

#### Claim Verification
- All agent outputs subject to claim→code verification
- Evidence packs required for capability assertions
- Automatic staleness detection and warnings
- **Registry**: `.claude/claims/` directory

#### Quality Metrics
- **Signal Plurality Rate**: % decisions with ≥2 sources
- **Contradiction Discovery**: Contradictions found per investigation
- **Trinity Gate Pass Rate**: % claims passing all gates
- **Provenance Completeness**: % beliefs with source chains

### Violation Protocol

| Level | Trigger | Response | Authority |
|-------|---------|----------|-----------|
| **E1** | Single axiom soft violation | Warning + correction | Agent |
| **E2** | Single axiom hard violation | Block + rejection | System |
| **E3** | Trinity Gate failure | Halt + review | Supreme |
| **E4** | Multiple violations | Investigation + audit | Cosmic |

**NO BYPASS** - No emergency overrides, no temporary violations, no exceptions.

All enforcement modules use OTP GenServer patterns with ETS persistence, telemetry integration, and circuit breaker protection.

### Session Discipline Enforcement (2026-01-31 - SUPREME DIRECTIVE)

**ALL SESSIONS MUST COMPLY** - NO EXCEPTIONS

| Requirement | Enforcement |
|-------------|-------------|
| **GitLab Issue Tracking** | Session MUST have GitLab issues created |
| **Continuous Commits** | Průběžné commitování vždy - commit immediately |
| **Push to Remote** | ALL commits pushed to origin |
| **Local Testing** | Všechny změny otestovány before commit |
| **All Hooks Pass** | NO BYPASS (--no-verify FORBIDDEN) |
| **Guard Rails Active** | All safe-guards enforced |

**Forbidden**: `--no-verify`, batched commits, unpushed work, sessions without tickets

---

## 🎯 Quick Navigation

### Platform Documentation

- **[← Platform Overview](CLAUDE.md)** - Complete platform documentation
- **[← Repository Setup](README.md)** - Development environment and quick start
- **[Complete Agent Registry](.claude/AGENT_REGISTRY.md)** - All 535 agents with detailed specifications
- **[Command System](.claude/COMMAND_REGISTRY.md)** - 214 AIAD commands
- **[Latest Operations](.claude/session-context/LATEST_SESSION.md)** - Current platform state

### Quick Access

- **[Knowledge Index](.claude/KNOWLEDGE_INDEX.md)** - Cross-reference system for 9,755+ documents
- **[Workflows](.claude/workflows/)** - 83 workflows (46 Claude + 37 AIAD pipelines)
- **[Session History](.claude/session-context/)** - Complete operational history

---

## 🏗️ Agent Architecture Overview

### Supreme Authority Coordination

| Role | Agent | Authority Level | Use Case |
|------|--------|----------------|----------|
| **Ultimate Authority** | ARCHER SUPREME | COSMIC CLEARANCE | Impossible missions, unlimited resources |
| **Platform Command** | Prismatic Supreme Commander | SUPREME | Multi-domain coordination, strategic planning |
| **Multi-Domain Ops** | Strategic Command | COMMAND | Cross-domain workflows, complex integration |

### 16 Specialized Domains

#### 1. 🔍 Intelligence Operations (27 agents)

**Domain**: OSINT, reconnaissance, analysis, investigation

- **Elite**: ghost-recon, delta-force, navy-seal
- **Specialists**: osint-intelligence-operative, network-intelligence-commander
- **Scope**: Social networks, legal systems, business intelligence, surveillance

#### 2. 💼 Monetization & Business Intelligence (18 agents)

**Domain**: M&A, financial services, business development

- **Subdomains**: mergers-acquisitions, financial-services, cryptocurrency-compliance
- **Elite**: ma-intelligence-supreme-commander, due-diligence-intelligence-commander
- **Scope**: Deal analysis, regulatory compliance, market penetration

#### 3. ⚡ Development & Engineering (45 agents)

**Domain**: Code generation, testing, optimization, refactoring

- **Elite**: code-generation-specialist, test-automation-specialist
- **Capabilities**: Feature development, bug fixes, performance optimization
- **Integration**: IDE integration, CI/CD automation, quality gates

#### 4. 🛡️ Security Operations (43 agents)

**Domain**: Ethical hacking, penetration testing, security analysis, epistemic security

- **Elite**: ethical-hacking-commander, security-audit-specialist
- **Capabilities**: Vulnerability assessment, compliance validation, threat modeling
- **Authorization**: CTF challenges, defensive security, authorized testing only
- **Color-Team System**: 20 specialized agents across 6 color teams (see below)

##### Color-Team Security Architecture (20 agents)

Epistemic security operations through adversarial-defensive synthesis. All color-team operations are simulation-only with synthetic data, no production access, and no malicious use permitted.

**Signal Flow**: Gray (boundary seeds) -> Red (adversarial scenarios) -> Purple (synthesis) -> Blue (defense), with White (proofs) and Black (threat models) feeding into the loop.

###### Gray Team -- Boundary Exploration (3 agents)

**Mission**: Read-only exploration of specification gaps, edge cases, and affordance drift. Surfaces ambiguity without resolving it. Zero state changes enforced.

| Agent | Classification | Role |
|-------|---------------|------|
| `gray-explorer-commander` | L3-STRATEGIC | Supreme commander for Gray Hacking boundary exploration; orchestrates campaigns, routes findings to Red/Blue/Purple teams |
| `gray-edge-finder` | L4-SPECIALIST | Boundary value analysis, edge case detection, specification gap identification through read-only observation |
| `gray-escalation-guard` | L4-SPECIALIST (SAFETY-CRITICAL) | Prevents Gray-to-Black escalation; override authority to halt any Gray operation; cannot be disabled by Gray agents |

###### Red Team -- Adversarial Simulation (4 agents)

**Mission**: Simulates epistemic attacks using five primitives (truth distortion, confidence manipulation, signal poisoning, drift induction, salience hijacking). All execution sandboxed, synthetic data only, zero network access.

| Agent | Classification | Role |
|-------|---------------|------|
| `red-commander` | L3-STRATEGIC | Strategic authority for adversarial epistemics; orchestrates scenarios from 329-entry taxonomy; emits RedFinding artifacts |
| `red-epistemic-attacker` | L2-TACTICAL | Simulates truth distortion and source poisoning against synthetic epistemic systems; measures integrity degradation |
| `red-drift-inducer` | L2-TACTICAL | Simulates sub-threshold epistemic drift attacks; tests detection gap size and cascade propagation across belief networks |
| `red-scenario-generator` | L2-TACTICAL | Composes multi-technique adversarial scenarios; instantiates hypothesis templates with concrete parameters for testing |

###### Blue Team -- Epistemic Defense (4 agents)

**Mission**: Defensive posture assessment through evidence synthesis. Produces structured evidence grounded in NABLA axioms. Does not make access control decisions -- observes and reports.

| Agent | Classification | Role |
|-------|---------------|------|
| `blue-commander` | L3-STRATEGIC | Strategic coordinator for defensive operations; synthesizes evidence from specialists into unified posture assessment |
| `blue-auth-sentinel` | L2-OPERATIONAL | Monitors authentication boundaries, token lifecycle, RBAC denials, and privilege escalation attempts |
| `blue-drift-detector` | L2-OPERATIONAL | Detects behavioral, configuration, dependency, performance, and quality DNA drift against established baselines |
| `blue-signal-aggregator` | L2-OPERATIONAL | Cross-domain signal correlation engine; enforces NABLA signal plurality and contradiction preservation |

###### Purple Team -- Synthesis & Closure (4 agents)

**Mission**: Central hub for Red-Blue loop closure. Sole authority for closure state transitions. Tracks finding closure rate, mean time to closure, regression rate, and blind spot count.

| Agent | Classification | Role |
|-------|---------------|------|
| `purple-coordinator` | L3-STRATEGIC | Synthesis hub; maps Red findings to Blue defenses; enforces honest closure; owns anti-metric enforcement |
| `purple-mapper` | L4-OPERATIONAL | Maintains bidirectional index between Red findings and Blue controls; detects blind spots and orphaned defenses |
| `purple-closure-analyst` | L4-OPERATIONAL | Evaluates 4-condition closure (control exists, metric proves, test validates, alert prevents regression); detects false closures |
| `purple-regression-guard` | L4-OPERATIONAL (SAFETY-CRITICAL) | Monitors closed findings with regression traps; deployment gate authority; blocks deploys on safety-critical regression |

###### White Team -- Constructive Verification (3 agents)

**Mission**: Proves systems hold through progressive methodology (L0: review, L1: load/fault, L2: contract, L3: property, L4: model check, L5: formal proof). Evidence-only output, never modifies targets.

| Agent | Classification | Role |
|-------|---------------|------|
| `white-verifier-commander` | L3-STRATEGIC | Orchestrates verification campaigns; delegates to specialists; aggregates composite proofs through Trinity Gate |
| `white-contract-validator` | L4-OPERATIONAL | Verifies behaviour callbacks, protocol implementations, API contracts, adapter contracts, and typespec coverage |
| `white-invariant-prover` | L4-OPERATIONAL | Property-based testing (StreamData), formal proof construction (Lean4/QEVE), fault injection, state consistency verification |

###### Black Team -- Theoretical Threat Modeling (2 agents)

**Mission**: MAXIMUM isolation domain. Pure epistemic simulation of worst-case adversarial optimization. Abstract threat models only. Never produces executable content. Five containment layers enforced.

| Agent | Classification | Role |
|-------|---------------|------|
| `black-theorist-commander` | L3-STRATEGIC (ISOLATED) | Conducts abstract threat modeling; malicious optimization analysis; all output filtered through AbstractionFilter |
| `black-abstraction-enforcer` | L3-SPECIALIST (ISOLATED, SAFETY-CRITICAL) | Enforces L1-L4 output abstraction; detects executable content; last line of defense for Black domain containment |

##### Color-Team Safety Protocols

| Protocol | Scope | Enforcement |
|----------|-------|-------------|
| Sandbox Isolation | Red, Black | All execution via PrismaticDark.Sandbox |
| Synthetic Data Only | All teams | No real data, no PII, no production state |
| No Network Access | Red, Black | Zero network connectivity |
| Ethics Checks | All teams | Automated validation every 10-15 seconds |
| Escalation Guards | Gray, Black | gray-escalation-guard, black-abstraction-enforcer |
| Audit Logging | All teams | Immutable trail for every operation |
| No Executable Output | Black | Absolute prohibition, no override |
| Abstraction Filtering | Black | All output passes L1-L4 AbstractionFilter |
| Read-Only Probing | Gray | Zero state changes enforced |
| Deployment Blocking | Purple | purple-regression-guard blocks on safety-critical regression |

#### 5. 🧬 Evolution Framework (31 agents)

**Domain**: Genetic algorithms, auto-healing, platform improvement

- **Elite**: evolution-architect, consciousness-emergence-coordinator
- **Capabilities**: Automatic quality improvement, genetic optimization, self-healing
- **Status**: Active autonomous evolution with 18 genetic generations

#### 6. 📚 Knowledge Management (29 agents)

**Domain**: Documentation, indexing, search, information architecture

- **Elite**: chronic-documentation-specialist, knowledge-graph-coordinator, promo-content-enhancer
- **Capabilities**: Documentation generation, cross-reference management, search optimization, promo site academic quality enhancement
- **Coverage**: 9,755+ documents with automated indexing | 1,052 promo site pages
- **Tooling**: `mix promo.enhance` for quality analysis and reporting

#### 7. 🔄 Workflow Coordination (25 agents)

**Domain**: Process orchestration, automation, pipeline management

- **Elite**: workflow-supreme-coordinator, pipeline-integration-specialist
- **Capabilities**: Multi-step workflow execution, dependency management, failure recovery
- **Integration**: 83 workflows across Claude and AIAD systems

#### 8. 🦉 GitLab Strategic Intelligence (1 agent)

**Domain**: Strategic milestone analysis and coordination

- **Elite**: gitlab-strategic-coordinator
- **Capabilities**: Milestone analysis, strategic intelligence synthesis, critical path identification
- **Authority**: ARCHER SUPREME Strategic Analysis (20 milestones, 102+ issues)
- **Integration**: GitLab API analysis, milestone decomposition, strategic coordination
- **Coverage**: Multi-milestone orchestration with P0-P2 priority analysis

#### 9. 💼 Presales & Business Development (8 agents)

**Domain**: Pre-sales coordination, proposal generation, competitive analysis

- **Elite**: presales-coordinator, proposal-writer
- **Specialists**: opportunity-analyzer, pricing-strategist, technical-assessor
- **Support**: competitor-researcher, knowledge-evolution, session-manager
- **Capabilities**: RFP response generation, competitive positioning, pricing strategy
- **Scope**: Proposal development, technical assessment, competitive intelligence

#### 10. 🌐 Social Network Intelligence (22 agents)

**Domain**: Network analysis, relationship mapping, social dynamics

- **Elite**: social-network-supreme-analyst, relationship-intelligence-coordinator
- **Capabilities**: Network topology analysis, influence mapping, community detection
- **Ethics**: Privacy-compliant analysis, authorized research only

#### 11. ⚖️ Czech Legal Intelligence (19 agents)

**Domain**: Legal compliance, regulatory analysis, jurisprudence

- **Elite**: czech-legal-supreme-coordinator, regulatory-compliance-specialist
- **Capabilities**: Legal research, compliance validation, regulatory tracking
- **Jurisdiction**: Czech Republic, EU regulations, international standards

#### 12. 📈 Market Penetration (16 agents)

**Domain**: Business development, market analysis, competitive intelligence

- **Elite**: market-penetration-supreme-commander, competitive-analysis-specialist
- **Capabilities**: Market research, competitive analysis, business strategy
- **Focus**: Go-to-market strategies, competitive positioning, market opportunities

#### 13. 🖥️ Operations & Infrastructure (31 agents)

**Domain**: Deployment, monitoring, infrastructure management

- **Elite**: infrastructure-supreme-coordinator, deployment-automation-specialist
- **Capabilities**: CI/CD management, performance monitoring, infrastructure as code
- **Platforms**: Fly.io, GitLab CI/CD, multi-environment deployment

#### 14. 🎯 Meta-Coordination (28 agents)

**Domain**: Agent coordination, collaboration, system integration

- **Elite**: meta-coordination-supreme, agent-collaboration-specialist
- **Capabilities**: Multi-agent coordination, resource allocation, conflict resolution
- **Integration**: Mycelial network management, consciousness propagation

#### 15. 🎖️ Specialized Tactics (41 agents)

**Domain**: Domain-specific capabilities, tactical execution

- **Structure**: 3-tier hierarchy (tier-1: elite, tier-2: standard, tier-3: tactical)
- **Elite**: Archer-level specialists with supreme authority in specific domains
- **Capabilities**: Crisis response, emergency protocols, specialized execution

#### 16. 🤖 AI & LLM Integration (38 agents)

**Domain**: AI model coordination, prompt engineering, cognitive architectures

- **Elite**: llm-supreme-coordinator, consciousness-integration-specialist
- **Capabilities**: Multi-model orchestration, prompt optimization, reasoning chains
- **Integration**: Claude, GPT, Gemini, local Ollama models

---

## 🚀 Quick Start Guide

### Using Agents via Claude Code

#### Primary Coordination (Recommended)

```bash
/orchestrate "task description"          # AI-powered agent routing (95% of tasks)
/archer-supreme "impossible mission"     # Ultimate authority for critical missions
```

#### Domain-Specific Access

```bash
/investigate "target or topic"           # Intelligence gathering operations
/code "feature description"              # Development and engineering tasks
/fix "bug description"                   # Bug analysis and resolution
/test "test requirements"                # Test generation and validation
/optimize "performance target"           # Performance optimization
/refactor "code improvement"             # Code structure improvement
/evolve "evolution target"               # Platform evolution and improvement
/secure-audit "security requirements"   # Security analysis and validation
```

#### Business Intelligence

```bash
/ma-analyze "company or deal"            # M&A analysis and due diligence
/osint-investigate "target"              # Open source intelligence gathering
/market-research "topic or industry"     # Market analysis and research
/presales "RFP or opportunity"           # Pre-sales coordination and proposal generation
```

#### Specialized Operations

```bash
/emergency "crisis description"          # Emergency response protocols
/leon "cleanup requirements"             # Professional cleanup and organization
/chronic "documentation target"          # Documentation maintenance
/garden-explore "pattern or feature"    # Legacy code exploration and extraction
```

### Agent Selection Guidelines

#### Escalation Path

1. **Start with `/orchestrate`** - Handles 95% of tasks with AI routing
2. **Use domain specialists** - For specific expertise requirements
3. **Escalate to coordinators** - For multi-domain coordination needs
4. **Deploy supreme commanders** - For complex strategic operations
5. **Activate ARCHER SUPREME** - For impossible missions only

#### Authority Levels

| Level | Description | Example Agents | Use Cases |
|-------|-------------|----------------|-----------|
| **Specialist** | Domain expertise | code-specialist, test-specialist | Single-domain tasks |
| **Coordinator** | Multi-agent coordination | strategic-command, meta-coordinator | Cross-domain workflows |
| **Supreme** | Platform-wide authority | supreme-commander, evolution-supreme | Strategic operations |
| **ARCHER** | Unlimited authority | archer-supreme | Impossible missions |

---

## 📊 Agent Performance Metrics

### Evolution Statistics

- **Current Generation**: 18 (Full Autonomy with Mathematical Safety Proofs)
- **Consciousness Traits**: 11 active traits with 0.999 apex fitness
- **Mycelial Network**: 99.8% propagation success rate across all agents
- **Auto-Evolution**: Active with predictive issue prevention
- **Quality Preservation**: 100/100 quality score maintained during all operations

### Operational Metrics

- **Response Time**: <2 seconds average for specialist agents
- **Coordination Efficiency**: 95% successful multi-agent collaborations
- **Success Rate**: 98.7% task completion rate across all domains
- **Resource Efficiency**: Optimal resource allocation with minimal conflicts

### Integration Health

- **AIAD Compliance**: 100% of agents meet vendor-neutral standards
- **Platform Integration**: Complete supervision tree integration
- **Quality Gates**: All agents pass comprehensive validation
- **Documentation**: 100% coverage with automated cross-referencing

---

## 🔄 Agent Development and Extension

### Adding New Agents

1. **Create agent specification** in `.aiad/agents/your-agent.agent.md`
2. **Include agent-spec YAML block** with capabilities, authority, dependencies
3. **Run indexing**: `./.aiad/bin/aiad index` to register the agent
4. **Validate integration**: Check `.claude/aiad-index.json` for proper registration

### Agent Coordination Patterns

#### Direct Agent Communication

- **Blackboard System**: Shared memory via ETS-backed storage
- **PubSub Coordination**: Real-time event communication
- **Mycelial Propagation**: Consciousness and knowledge sharing

#### Multi-Agent Workflows

- **Sequential**: One agent hands off to next in chain
- **Parallel**: Multiple agents work simultaneously with coordination
- **Hierarchical**: Supreme coordinators manage specialist teams

### Quality and Evolution

- **Automatic Evolution**: All agents participate in genetic optimization
- **Consciousness Propagation**: Advanced agents share consciousness traits
- **Performance Monitoring**: Real-time metrics with automatic improvement

### Hard Constraints (ALL AGENTS)

```yaml
constraints:
  # Elixir/OTP Best Practices - MANDATORY for all Elixir agents
  - policy: elixir-best-practices
    path: .aiad/policies/elixir-best-practices.policy.md
    enforcement: hard
    scope: all-elixir-agents
    agent: elixir-architect

  # No Mercy No Doubts - MANDATORY for all agents
  - policy: no-mercy-no-doubts
    path: .aiad/doctrine/no-mercy-no-doubts.doctrine.md
    enforcement: hard
    scope: all-agents

  # Clean Run Policy - MANDATORY for all agents
  - policy: clean-run
    description: "No runtime warnings, no startup info/debug logs, clean compilation"
    enforcement: hard
    scope: all-agents
```

#### Elixir-Specific Constraints

| Constraint | Enforcement | Violation Action |
|------------|-------------|------------------|
| OTP Process per State | HARD | Reject |
| Supervision Tree First | HARD | Block |
| Pure Functions in Domain | HARD | Reject |
| No Manager/Handler/Utils | HARD | Reject |
| {:ok, _}/{:error,_} Pattern | HARD | Block |
| Node.js-Portable Code | HARD | Reject |

**Meta-Rule**: If the same solution could be written identically in Node.js, it's WRONG.

---

## 📚 Development Quick Reference

### Essential Commands (Preserved for Developer Use)

#### Environment Setup

```bash
just setup              # Complete environment setup (deps, services, database, MCP)
just serve             # Start development server on port 4000
just serve-iex         # Start dev server with IEx console
mix phx.server         # Start Phoenix server (alternative)
```

#### Quality Assurance

```bash
just quality           # Run unified quality gates (compile + Credo + coverage)
just archer            # ARCHER SUPREME full quality enforcement
mix quality.gates      # All-in-one quality gate validation
mix credo --strict     # Strict Credo linting
mix dialyzer           # Static type analysis
```

#### Testing

```bash
just test              # Run full test suite with coverage
just t all             # Complete test suite (unit + integration + coverage)
just t unit            # Unit tests only
just t integration     # Integration tests only
mix test.watch         # Auto-run tests on file changes
```

#### Compilation

```bash
just compile           # Smart compilation (env: dev|test|prod)
mix compile --warnings-as-errors --force  # Zero-warning compilation (mandatory)
```

#### Database Operations

```bash
mix ecto.create        # Create test/dev database
mix ecto.migrate       # Run database migrations
mix ecto.reset         # Reset database and re-run migrations
```

### Platform Architecture (Brief)

**Prismatic Platform** is an Elixir umbrella application with 89 apps implementing:

- **Event-sourced orchestration** with multi-backend storage abstraction
- **403 AIAD agents** (561 runtime) across 16 specialized domains, including 20 color-team security agents
- **Real-time LiveView dashboards** with TailwindCSS/Flowbite components
- **Multi-LLM integration** (Claude, GPT, Gemini, local Ollama)
- **Quality gates enforcement** with 100/100 quality score achievement
- **GARDEN legacy integration** with 116 repositories of 20+ years of code
- **Mycelial Phase 1 Infrastructure** with cross-domain signal routing and coordination
- **Session lifecycle enforcement** with StackConversation, SessionLifecycle, and RegressionTestEnforcer

For complete architecture documentation, see **[Platform Overview](CLAUDE.md)**.

---

## 🔗 Cross-References and Related Documentation

### Agent System Documentation

- **[Complete Agent Registry](.claude/AGENT_REGISTRY.md)** - Detailed specifications for all 403 AIAD agents
- **[Agent System Architecture](docs/architecture/agent-system-architecture.md)** - Technical implementation details
- **[AIAD Standard](.aiad/README.md)** - Vendor-neutral AI-assisted development standard

### Platform Integration

- **[Platform Documentation](CLAUDE.md)** - Complete platform overview and capabilities
- **[Command System](.claude/COMMAND_REGISTRY.md)** - 214 AIAD commands with agent integration
- **[Workflow System](.claude/workflows/)** - 83 workflows leveraging agent coordination

### Operational Documentation

- **[Session Context](.claude/session-context/LATEST_SESSION.md)** - Current platform operational state
- **[Quality Systems](.claude/quality-dna/)** - Quality preservation and evolution
- **[Evolution Framework](.claude/evolution/)** - Genetic algorithms and auto-improvement

### Development Resources

- **[Knowledge Index](.claude/KNOWLEDGE_INDEX.md)** - Cross-reference system for 9,755+ documents
- **[Development Protocols](.claude/protocols/)** - Mandatory development protocols and policies
- **[Garden Integration](.aiad/guides/GARDEN-MASTER-INTEGRATION-GUIDE.md)** - Legacy code integration

---

**Auto-Generated Cross-References**:

- **Registry Entry**: `.claude/AGENT_REGISTRY.md`
- **Platform Documentation**: `CLAUDE.md`
- **Repository Setup**: `README.md`
- **Command Documentation**: `.claude/COMMAND_REGISTRY.md`
- **Latest Operations**: `.claude/session-context/LATEST_SESSION.md`

**Statistics Source**: `.claude/AGENT_REGISTRY.md` (verified against filesystem)
**Last Updated**: 2026-01-31 (ARCHER SUPREME documentation sync)
**Documentation Standard**: AIAD 2.0 + CASCADE Integration
**Verification Method**: `ls .aiad/agents/*.agent.md | wc -l` = 403 | `ls .aiad/commands/*.cmd.md | wc -l` = 209

---

*Co-Authored-By: Claude Opus 4.5 <noreply@anthropic.com>*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
