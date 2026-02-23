# CLAUDE.md - Prismatic Platform

**Version**: 8.0.0 (GENERATION 19 ECOSYSTEM EXPANSION)
**Last Updated**: 2026-02-21
**Platform Statistics**: 530 AIAD agents | 214 AIAD commands | 115 apps | ~2.8M LOC | Quality 100/100 (PERFECT) | Gen 19 Ecosystem Expansion (0.9995 fitness) | 4 OSS packages | 13-layer Trinity Gate | 127 OSINT tools (Self-Registering)
**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence
**Archive**: Previous versions in `.claude/archive/`

---

## Quick Navigation

**Access Points**: [AGENTS.md](AGENTS.md) | [Agent Registry](.claude/AGENT_REGISTRY.md) | [Commands](.claude/COMMAND_REGISTRY.md) | [Latest Session](.claude/session-context/LATEST_SESSION.md)
**Standards**: [AIAD](.aiad/README.md) | [NM/ND Doctrine](.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | [Addiction Preservation](.aiad/doctrine/addiction-preservation.doctrine.md) | [Knowledge Index](.claude/KNOWLEDGE_INDEX.md) | [Workflows](.claude/workflows/) | [GARDEN Guide](.aiad/guides/GARDEN-MASTER-INTEGRATION-GUIDE.md) | [Code Names](.claude/PROJECT_CODE_NAMES.md)
**Active**: [HAWKEYE](apps/prismatic_visitor_intelligence/) - Visitor Intelligence | [PERIMETER](apps/prismatic_perimeter/) - External Attack Surface Management | [API](apps/prismatic_api/) - Auto-Introspecting REST API
**Core**: [App Guides](apps/*/CLAUDE.md) | [Protocols](.claude/protocols/) | [Architecture](docs/architecture/)

---

## Platform Achievements (February 2026)

**Ecosystem**: Gen 19 deployed - 4 OSS packages (SDK, Plugin Kit, Security, UI), developer portal, dual-track positioning
**Evolution**: Gen 1→19, 0.9995 apex fitness, 532 agents, 13-layer Trinity Gate, 127 OSINT tools via Self-Registering UI
**Quality**: 100/100 score (PERFECT), 905 QDP eliminated, CASCADE patterns, Memory Safety Fixed, IP Leakage Prevention (4-phase)
**Performance**: O(1) pattern detection (90-250x speedup), Git tree optimization (~100x faster), AST-indexed semantic search
**Infrastructure**: NO MERCY MODE (100% coverage, 11-phase pre-commit), API gateway (OpenApiSpex, port 4004), PrismaticSupervisor
**Prismatic Perimeter MVP**: M46 Complete - EASM with Security Ratings (A-F), NIS2/ZKB Compliance, LiveView Dashboard

---

## OSINT Self-Registering Tool System

**Status**: Foundation Complete | **Route**: `/osint/toolbox` | **Architecture**: Metaprogramming + ETS Registry

Revolutionary OSINT architecture where 127 intelligence adapters self-register via metaprogramming (`use PrismaticOsintCore.Tool` + `register_tool(@config)`), providing automatic UI generation, real API execution, streaming progress, run history, and REST API exposure.

| Feature | Description |
|---------|-------------|
| **Self-Registration** | `@after_compile` hooks extract tool configs via `:beam_lib.chunks/2` |
| **Dynamic UI** | LiveView forms generated from `input_fields` configuration |
| **Dual Storage** | ETS for sub-millisecond access + PostgreSQL audit trail |
| **Real Execution** | Tesla HTTP client with async streaming via PubSub |
| **API Auto-Exposure** | All tools automatically available via PrismaticAPI `/api/v1/osint/*` |

**Categories**: Czech (34), Global (85), Sanctions (3), EU (1), UK (1), US (1), Universal (2)
**Architecture Pattern**: Replicated from PrismaticAcademy.Topic metaprogramming system

```elixir
defmodule MyAdapter do
  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "my-tool",
    name: "My OSINT Tool",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{name: :query, type: :text, label: "Search Query", required: true}
    ],
    requires_auth: true
  })

  # Existing Source/Provider implementation...
end
```

**Docs**: [OSINT Core CLAUDE.md](apps/prismatic_osint_core/CLAUDE.md) | [Web Components](apps/prismatic_web/CLAUDE.md)

---

## Comprehensive Livebook Ecosystem

**Status**: 100 Interactive Livebooks Deployed | **Architecture**: Domain-Based Organization | **Integration**: Full Cross-Platform

Revolutionary interactive computational notebooks providing hands-on experience across all platform domains with real-time data visualization, collaborative development, and template-based workflow acceleration.

### Ecosystem Overview

| Domain | Livebooks | Difficulty Range | Key Features |
|--------|-----------|------------------|--------------|
| **OSINT & Intelligence** | 10 | Beginner → Expert | Multi-source intelligence, real-time monitoring, threat analysis |
| **Storage & Data** | 10 | Intermediate → Expert | Performance benchmarking, multi-adapter queries, graph analysis |
| **AI & Agents** | 10 | Intermediate → Expert | Agent orchestration, local AI models, behavior analysis |
| **Academy & Learning** | 10 | Beginner → Advanced | Interactive learning, skill assessment, knowledge mapping |
| **Quality & Testing** | 10 | Intermediate → Expert | Quality gates, test coverage, performance regression |
| **Performance & Monitoring** | 10 | Advanced → Expert | System health, profiling, telemetry, anomaly detection |
| **Security & Compliance** | 10 | Advanced → Expert | Security operations, vulnerability assessment, compliance |
| **API & Integration** | 10 | Intermediate → Advanced | API testing, integration patterns, service mesh |
| **Data Analysis & Visualization** | 10 | Advanced → Expert | Statistical analysis, ML playground, visualization lab |
| **Platform Administration** | 10 | Expert | Platform management, deployment monitoring, security hardening |

### Technical Architecture

```
livebooks/domains/
├── osint_intelligence/     # 10 OSINT & intelligence notebooks
├── storage_data/           # 10 Storage & database notebooks
├── ai_agents/              # 10 AI & agent management notebooks
├── academy_learning/       # 10 Educational & learning notebooks
├── quality_testing/        # 10 Quality assurance notebooks
├── performance_monitoring/ # 10 System monitoring notebooks
├── security_compliance/    # 10 Security & compliance notebooks
├── api_integration/        # 10 API & integration notebooks
├── data_analysis/          # 10 Data analysis & ML notebooks
└── platform_administration/ # 10 Platform admin notebooks
```

### Integration Points

- **Academy Integration**: Learning paths incorporate livebook exercises and hands-on labs
- **Labs Cross-Reference**: All lab experiments link to related interactive livebooks
- **Glossary Terms**: 500+ new terms with hover card integration from livebook content
- **Documentation**: Comprehensive guides and examples for each domain
- **API Integration**: Direct connection to platform runtime via distributed Erlang nodes

### Signature Examples

| Livebook | Domain | Highlights |
|----------|---------|------------|
| **OSINT Command Center** | Intelligence | Expert-level multi-source intelligence with 127 tool integration |
| **Agent Orchestration Center** | AI & Agents | Complex multi-agent coordination with workflow visualization |
| **Performance Profiling Lab** | Monitoring | Real-time flame graphs and bottleneck analysis |
| **Security Operations Center** | Security | Comprehensive threat monitoring and incident response |
| **Statistical Analysis Studio** | Data Analysis | Advanced statistical methods with interactive visualizations |

### Getting Started

```bash
# Launch Livebook with platform integration
just livebook

# Start with distributed Prismatic connection
just livebook-distributed

# Access specific domain
just livebook-osint     # Intelligence domain
just livebook-agents    # AI & Agents domain
just livebook-security  # Security domain
```

### Quality Standards

- **Interactive Components**: Every livebook includes Kino widgets and real-time visualizations
- **Platform Integration**: Direct access to 127 OSINT tools, 530+ agents, and all storage adapters
- **Performance**: Sub-second notebook startup, real-time data streaming
- **Documentation**: Comprehensive Academy and Glossary cross-referencing
- **Security**: Sandboxed execution with proper access controls

**Docs**: [Comprehensive Ecosystem Plan](docs/livebook/COMPREHENSIVE_ECOSYSTEM_PLAN.md) | [Interactive Components Guide](docs/livebook/interactive-components.md) | [Template Development](docs/livebook/template-development.md)

---

## Ollama Local AI Integration

**Models**: qwen3-coder (7B, <3s), gpt-oss:20b (20B, <5s), deepseek-coder (6.7B, <3s)
**Config**:

```bash
export ANTHROPIC_AUTH_TOKEN=ollama
export ANTHROPIC_BASE_URL=http://localhost:11434
claude --model qwen3-coder "Generate REST API endpoint"
```

**Integration**: Ollama Coordinator Agent, `/ollama status|config|optimize`, quality gates, auto cloud fallback
**Metrics**: <3s response, <8GB memory, >99% uptime, >85% accuracy
**Docs**: [Ollama Agent](.aiad/agents/ollama-coordinator.agent.md) | [Commands](.aiad/commands/ollama.cmd.md)

---

## NO MERCY, NO DOUBTS

**UNIVERSAL DOCTRINE** | Sig Nihl L3 | Governs ALL platform operations

### NO MERCY

| Principle | Enforcement |
|-----------|-------------|
| **Zero Tolerance** | No incomplete implementations, no quality violations, no untested code |
| **Complete Execution** | Finish completely or do not deliver |
| **Quality First** | All quality gates must pass before any merge |
| **No Excuses** | Fix immediately, never defer to "later" |
| **100% Test Coverage** | ALL code must have comprehensive tests - unit, integration, property-based |
| **Zero Stubs/Mocks** | NO stubs, mocks, placeholders, naive implementations, TODOs, FIXMEs |
| **Production-Ready** | Every line of code written is production-ready from moment of creation |
| **⚠️ MANDATORY REGRESSION TESTS** | EVERY bug fix MUST include regression tests - NO BYPASS, NO EXCEPTIONS |
| **Clean Run** | No runtime warnings, no info/debug logs, --warnings-as-errors |

### NO DOUBTS

| Principle | Enforcement |
|-----------|-------------|
| **Full Investigation** | Understand completely before acting |
| **Decisive Action** | Once decided, execute with full commitment |
| **Evidence-Based** | Every claim backed by tests, benchmarks, or verification |
| **Verified Results** | No unvalidated claims, no unchecked outputs |

### Nabla↔NM/ND Transition

EXPLORATION (∇∞: maps uncertainty, parallel hypotheses) → **confidence ≥0.95 AND trinity_gate.passed** → EXECUTION (decisive action, complete delivery)

### Enforcement Block (REQUIRED in all AIAD components)

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

### Violation Protocol

| Level | Description | Action |
|-------|-------------|--------|
| **L1** | Minor deviation | Warning + Immediate correction |
| **L2** | Quality violation | Block + Required correction |
| **L3** | Incomplete delivery | Rejection + Restart |
| **L4** | Doubt-compromised | Rejection + Supreme Review |

**No exceptions.** Docs: [Doctrine](.aiad/doctrine/no-mercy-no-doubts.doctrine.md) | [Policy](.aiad/policies/no-mercy-no-doubts-enforcement.policy.md)

---

## Color-Team Security Operations

**20 agents** across **6 color teams** | Epistemic security through adversarial-defensive synthesis
**Authorization**: CTF challenges, defensive security research, authorized penetration testing ONLY
**Context**: All operations simulation-only with synthetic data. No production access. No malicious use.

### Team Overview

| Team | Role | Agents | Commander | Domain |
|------|------|--------|-----------|--------|
| **Gray** | Boundary Exploration | 3 | gray-explorer-commander | Ambiguity detection, edge case discovery, affordance drift |
| **Red** | Adversarial Simulation | 4 | red-commander | Epistemic attacks (simulation-only), hypothesis generation |
| **Blue** | Epistemic Defense | 4 | blue-commander | Defensive posture, signal aggregation, drift detection |
| **Purple** | Synthesis & Closure | 4 | purple-coordinator | Red-Blue loop closure, regression monitoring, blind spot detection |
| **White** | Constructive Verification | 3 | white-verifier-commander | Formal proofs, contract validation, invariant verification |
| **Black** | Theoretical Threat Modeling | 2 | black-theorist-commander | Abstract threat models, weaponization risk assessment (MAXIMUM isolation) |

### Signal Flow Architecture

```
Gray (boundary seeds) --> Red (adversarial scenarios) --> Purple (synthesis) --> Blue (defense)
                                    ^                          |       ^           |
                                    |                          v       |           v
                               Black (threat models)     White (proofs)    Platform Defense
```

### Gray Team -- Boundary Exploration (3 agents)

Read-only exploration of specification gaps, edge cases, and affordance drift. Surfaces ambiguity without resolving it. All operations enforce zero state changes.

| Agent | Role | Key Capability |
|-------|------|----------------|
| `gray-explorer-commander` | L3 Strategic Commander | Orchestrates Gray campaigns, routes findings to Red/Blue/Purple |
| `gray-edge-finder` | L4 Specialist | Boundary value analysis, specification gap identification |
| `gray-escalation-guard` | L4 Safety-Critical | Prevents Gray-to-Black escalation, override authority to halt any Gray operation |

### Red Team -- Adversarial Simulation (4 agents)

Simulates epistemic attacks using five primitives (truth distortion, confidence manipulation, signal poisoning, drift induction, salience hijacking). All execution sandboxed with synthetic data only.

| Agent | Role | Key Capability |
|-------|------|----------------|
| `red-commander` | L3 Strategic Commander | Orchestrates adversarial scenarios, emits findings to Purple/Blue |
| `red-epistemic-attacker` | L2 Tactical Specialist | Truth distortion and source poisoning simulation |
| `red-drift-inducer` | L2 Tactical Specialist | Sub-threshold drift attacks, cascade propagation analysis |
| `red-scenario-generator` | L2 Tactical Specialist | Composes multi-technique scenarios from 329-entry taxonomy |

### Blue Team -- Epistemic Defense (4 agents)

Defensive posture assessment through evidence synthesis. Produces structured evidence, not alerts. Grounded in NABLA axioms.

| Agent | Role | Key Capability |
|-------|------|----------------|
| `blue-commander` | L3 Strategic Commander | Synthesizes evidence from specialists into unified defensive posture |
| `blue-auth-sentinel` | L2 Operational Specialist | Authentication boundary monitoring, privilege escalation detection |
| `blue-drift-detector` | L2 Operational Specialist | Behavioral, configuration, dependency, and performance drift detection |
| `blue-signal-aggregator` | L2 Operational Specialist | Cross-domain signal correlation with NABLA plurality enforcement |

### Purple Team -- Synthesis & Closure (4 agents)

Central hub for Red-Blue loop closure. Sole authority for closure state transitions. "Purple is the property of the system when it stops lying to itself."

| Agent | Role | Key Capability |
|-------|------|----------------|
| `purple-coordinator` | L3 Strategic Commander | Synthesis hub, closure authority, anti-metric enforcement |
| `purple-mapper` | L4 Operational Specialist | Bidirectional Red finding to Blue defense mapping |
| `purple-closure-analyst` | L4 Operational Specialist | 4-condition closure evaluation, false closure detection |
| `purple-regression-guard` | L4 Safety-Critical | Regression trap management, deployment gate enforcement |

### White Team -- Constructive Verification (3 agents)

Proves systems hold through progressive methodology (L0-L5). Produces evidence artifacts, never modifies targets. All output passes Trinity Gate.

| Agent | Role | Key Capability |
|-------|------|----------------|
| `white-verifier-commander` | L3 Strategic Commander | Orchestrates verification campaigns, composite proof construction |
| `white-contract-validator` | L4 Operational Specialist | Interface contract testing, behaviour/protocol/API validation |
| `white-invariant-prover` | L4 Operational Specialist | Property-based testing, formal Lean4 proofs, fault injection analysis |

### Black Team -- Theoretical Threat Modeling (2 agents)

MAXIMUM isolation domain. Pure epistemic simulation of worst-case adversarial optimization. Produces abstract threat models only. Never produces executable content.

| Agent | Role | Key Capability |
|-------|------|----------------|
| `black-theorist-commander` | L3 Strategic Commander (ISOLATED) | Abstract threat models, malicious optimization analysis |
| `black-abstraction-enforcer` | L3 Safety-Critical (ISOLATED) | L1-L4 output abstraction enforcement, executable content detection |

### Safety Protocols

| Protocol | Enforcement |
|----------|-------------|
| **Sandbox Isolation** | All Red/Black operations execute in PrismaticDark.Sandbox only |
| **Synthetic Data Only** | No real data, no PII, no production state in any simulation |
| **No Network Access** | Zero network connectivity for Red/Black operations |
| **Ethics Checks** | Automated validation every 10-15 seconds across all teams |
| **Escalation Guards** | Gray Escalation Guard and Black Abstraction Enforcer prevent scope creep |
| **Audit Logging** | Immutable audit trail for every operation across all teams |
| **No Executable Output** | Black domain never produces executable code or exploit instructions |
| **Abstraction Filtering** | All Black output filtered through L1-L4 AbstractionFilter |

**Commands**: `/color-team status`, `/red-team scenario`, `/blue-team posture`, `/purple-team closure`
**Docs**: [Color-Team Agents](.aiad/agents/) | [Red Team Safety](.aiad/policies/red-team-safety.policy.md)

---

## ⚠️ MANDATORY REGRESSION TEST PROTOCOL (P0 - ABSOLUTE)

**ENFORCEMENT LEVEL**: NON-BYPASSABLE | ALWAYS ACTIVE | NO EXCEPTIONS

### Protocol Requirements

Every bug fix operation MUST:

1. **BEFORE fixing**: Identify the bug's root cause and failure mode
2. **CREATE regression test(s)** that would have caught this bug
3. **VERIFY test fails** with unfixed code (proves test validity)
4. **APPLY the fix** to the codebase
5. **VERIFY test passes** with fixed code (proves fix works)
6. **REPORT completion** to user with brief summary

### Mandatory Report Format

After every bug fix, output:

```
🔧 REGRESSION TEST REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━
Bug Fixed: [brief description]
Root Cause: [what caused the bug]
Test Added: [test file path and test name]
Validation: ✅ Test fails before fix, passes after fix
Coverage: [what scenarios the test covers]
```

### Enforcement

| Violation | Consequence |
|-----------|-------------|
| Bug fix without regression test | ❌ BLOCKED - Commit rejected |
| Missing test validation | ❌ BLOCKED - Fix incomplete |
| Missing report to user | ⚠️ WARNING - Report required |

**Authority**: ABSOLUTE SUPREME | **Bypass**: NONE | **Exceptions**: NONE

---

## ⚠️ MANDATORY SESSION DISCIPLINE PROTOCOL (P0 - ABSOLUTE)

**ENFORCEMENT LEVEL**: NON-BYPASSABLE | ALL SESSIONS | NO EXCEPTIONS
**ADDED**: 2026-01-31 | **Authority**: User Supreme Directive

### Session Requirements (KAŽDÁ SESSION MUSÍ)

| Requirement | Description | Enforcement |
|-------------|-------------|-------------|
| **GitLab Issue Tracking** | Session MUST have GitLab issues/tickets created | ❌ BLOCKED without tickets |
| **Continuous Commits** | Průběžné commitování - commit frequently during work | ❌ NO BATCHING allowed |
| **Push to Remote** | ALL commits MUST be pushed to origin | ❌ BLOCKED - unpushed work = incomplete |
| **Local Testing** | Všechny změny otestovány lokálně before commit | ❌ BLOCKED - untested = rejected |
| **All Hooks Pass** | Pre-commit, commit-msg, pre-push hooks MUST pass | ❌ NO BYPASS flags (--no-verify FORBIDDEN) |
| **Guard Rails Active** | All safe-guards and guard-rails enforced | ❌ NO EXCEPTIONS |

### Execution Flow (MANDATORY)

```
1. Session Start
   └─> Create GitLab issue(s) for work items
   └─> Load context from .claude/session-context/

2. During Session
   └─> Work on feature/fix
   └─> Run local tests: mix test <changed_files>
   └─> Commit IMMEDIATELY when tests pass
   └─> Push to remote IMMEDIATELY after commit
   └─> Update GitLab issue with progress

3. Session End
   └─> Ensure ALL commits pushed
   └─> Save session context to .claude/session-context/
   └─> Close/update GitLab issues
```

### Forbidden Actions

| Action | Status |
|--------|--------|
| `git commit --no-verify` | ❌ **ABSOLUTELY FORBIDDEN** |
| `git push --no-verify` | ❌ **ABSOLUTELY FORBIDDEN** |
| Batching multiple changes in one commit | ❌ **FORBIDDEN** - atomic commits only |
| Committing without local test verification | ❌ **FORBIDDEN** |
| Working without GitLab ticket | ❌ **FORBIDDEN** |
| Session end without push | ❌ **FORBIDDEN** |

### Violation Consequences

| Violation | Action |
|-----------|--------|
| Session without GitLab ticket | L3 REJECTION - Create tickets first |
| Unpushed commits at session end | L2 BLOCK - Push required |
| --no-verify usage | L4 SUPREME REVIEW - Immediate escalation |
| Failed hooks bypassed | L4 SUPREME REVIEW - Platform integrity threat |

**NO MERCY, NO DOUBTS, NO EXCEPTIONS, NO BYPASS**

---

## Extra Mile Infrastructure

### Systems

| System | Purpose | Status | Path |
|--------|---------|--------|------|
| **Quality Floor Guardian** | Autonomous quality monitoring | ✅ Active | `prismatic_safety/quality_floor_guardian.ex` |
| **Quality DNA** | Cross-session continuity | ✅ Active | `.claude/quality-dna/current-state.json` |
| **Predictive Pre-Commit** | Regression prevention | ✅ Active | `.githooks/pre-commit-quality-protection` |

### Quality Floor Guardian Enforcement Levels

- **100-99%**: OPTIMAL (monitor only)
- **98-99%**: WARNING (alert + investigation)
- **95-98%**: CRITICAL (auto-evolution trigger)
- **<95%**: EMERGENCY (block commits + escalate)

### Risk Patterns Detected

`length() > 0` anti-patterns, new `Process.sleep`, missing `@spec`, unsafe map access, high-risk file modifications

Docs: [Quality DNA](.claude/quality-dna/README.md) | [Guardian](apps/prismatic_safety/lib/prismatic_safety/quality_floor_guardian.ex)

---

## Stack-Based Conversation Mode

**P0 ABSOLUTE ENFORCEMENT** | ALL Claude interactions - NO EXCEPTIONS

### Implementation Status (2026-01-31 - VERIFIED)

| Component | Status | Location | Lines |
|-----------|--------|----------|-------|
| **Stack GenServer** | ✅ IMPLEMENTED | `apps/prismatic_claude/lib/prismatic_claude/stack_conversation.ex` | 1,128 |
| **Frame Storage** | ✅ IMPLEMENTED | ETS-backed with disk persistence (`.claude/stack-conversation/`) | - |
| **Command Handlers** | ✅ IMPLEMENTED | All 6 commands operational via GenServer calls | - |
| **Telemetry** | ✅ IMPLEMENTED | `:prismatic_claude, :stack_conversation, *` events | - |

**Note**: The StackConversation GenServer is an OTP-compliant implementation. It is NOT automatically invoked by Claude sessions -- it provides the programmatic infrastructure for stack-based conversation tracking. Claude session integration requires the application to be running.

### Mandatory Frame Structure

Every response MUST track: Frame ID, User Input Summary (1-2 lines), Assistant Output Summary (1-3 lines), Key Assumptions, Key Decisions

### Stack Control Commands (✅ ALL IMPLEMENTED)

| Command | Function | Authority | Implementation |
|---------|----------|-----------|----------------|
| `/stack` | Display all frames | Universal | `StackConversation.get_stack/0` |
| `/frame N` | Show frame N details | Universal | `StackConversation.get_frame/1` |
| `/pop N` | Remove last N frames | DESTRUCTIVE | `StackConversation.pop/1` |
| `/fork N` | Branch from frame N | DESTRUCTIVE | `StackConversation.fork/2` |
| `/checkpoint <name>` | Mark current frame | Persistent | `StackConversation.checkpoint/2` |
| `/goto <name>` | Restore to checkpoint | State Control | `StackConversation.goto/1` |

### Behavioral Rules (NON-NEGOTIABLE)

- ✅ **Frame Immutability**: Once created, frames cannot be modified
- ✅ **Stack-Only Context**: Active state defined ONLY by current stack
- ✅ **No Cross-Branch Merging**: Never merge knowledge across branches
- ✅ **Explicit State Dependencies**: If request depends on popped frame: "That information is no longer in the active stack"
- ✅ **Reconstruction Limits**: Explain what cannot be recovered when ambiguous

**Authority**: COSMIC CLEARANCE | **Bypass**: NONE

---

## ∇∞ NABLA INFINITY + ADDICTION PRESERVATION

**Epistemic Framework** | 3NL Level 3 Integration | COSMIC CLEARANCE
**Core Principle**: Reality is not a democracy. Evidence is not optional. Contradictions are not embarrassments.

### Addiction Preservation Foundation

**Addiction preservation**: Platform's commitment to preserving contradictory signals, maintaining evidence plurality, and refusing to "smooth over" inconvenient truths. Like addiction recovery, this requires constant vigilance against human tendency to rationalize, dismiss, or cherry-pick evidence.

### 7 Non-Negotiable Axioms (DNA LEVEL)

| Axiom | Enforcement | Violation Response |
|-------|-------------|-------------------|
| Signal Plurality | HARD - Minimum 2 signals for belief | BLOCKED until additional signals |
| Contradiction Preservation | HARD - Preserve both sides, never discard | BLOCKED until contradictions acknowledged |
| Absence Informative | SOFT - Missing signals tracked as data | WARNING logged, investigation triggered |
| Time Decay | HARD - Mandatory timestamps on beliefs | BLOCKED until timestamps provided |
| Unknown Valid | HARD - "I don't know" is legitimate state | BLOCKED until uncertainty acknowledged |
| Source Independence | SOFT - Independent sources weighted higher | WARNING logged, bias assessment required |
| Provenance Mandatory | HARD - All beliefs must be traceable | BLOCKED until provenance provided |

### Trinity Gate (ALL 3 MUST PASS)

**NO CLAIM ESTABLISHED WITHOUT TRINITY PASSAGE**

1. **Structural Consistency** (Graph Theory) - Belief network forms valid DAG
2. **Logical Consistency** (Rule-Based) - Propositions follow logical rules
3. **Formal Necessity** (Modal Logic + Lean4) - Claims proven in formal systems

### Confidence Thresholds + Trinity Gate Requirements

| Context | τ | Trinity Gate |
|---------|---|-------------|
| Critical Decisions | 0.95 | MANDATORY |
| Standard Operations | 0.80 | MANDATORY |
| Exploratory Analysis | 0.60 | RECOMMENDED |
| Research Queries | 0.50 | OPTIONAL |

### Enforcement Protocol (NON-BYPASSABLE)

| Level | Trigger | Response | Authority |
|-------|---------|----------|-----------|
| **E1** | Single axiom soft violation | Warning + correction request | Agent |
| **E2** | Single axiom hard violation | BLOCK + rejection | System |
| **E3** | Trinity Gate failure | HALT + review required | Supreme |
| **E4** | Multiple axiom violations | Investigation + audit | Cosmic |

### Integration with NO MERCY, NO DOUBTS

**Transition Protocol**:
```
EXPLORATION (∇∞: maps uncertainty, preserves contradictions)
        ↓
    confidence ≥ 0.95 AND trinity_gate.passed AND axioms_compliant
        ↓
EXECUTION (decisive action, complete delivery, NO MERCY enforcement)
```

### Anti-Patterns (FORBIDDEN)

| Pattern | Description | Enforcement |
|---------|-------------|-------------|
| Cherry Picking | Selecting only supporting evidence | E2 BLOCK |
| False Certainty | Claims without adequate proof | E2 BLOCK |
| Contradiction Burial | Hiding inconvenient contradictions | E3 HALT |
| Single Source Truth | Believing without plurality | E2 BLOCK |
| Reasoning Opacity | Decisions without traceable provenance | E2 BLOCK |

Docs: [Addiction Preservation Doctrine](.aiad/doctrine/addiction-preservation.doctrine.md) | [NABLA Doctrine](.aiad/doctrine/nabla-infinity.doctrine.md) | [Integration Guide](.aiad/guides/NABLA-AIAD-INTEGRATION-GUIDE.md)

---

## Quality Domains (ALL PERFECT ✅)

```
✅ Dialyzer: 0 violations        ✅ Credo: 0 violations
✅ Compilation: 0 violations     ✅ DateTime Precision: 0 violations
✅ Guard Functions: 0 violations ✅ @impl Coverage: 0 violations (709)
✅ Memory Safety: 0 violations   ✅ Performance: 0 violations
✅ Regression Prevention: 0      ✅ Timing Patterns: 0 violations
✅ TODO Management: 0 violations ✅ Typespec Coverage: 0 violations
✅ Unsafe Map Access: 0 violations
```

**Nuclear Cache Fix**: `rm -rf _build/dev/lib/prismatic_claude/ebin && rm -rf priv/plts/dialyzer.plt`

---

## Forbidden Patterns Enforcement

**Automated detection and blocking** of mocks, stubs, placeholders, and hardcoded values.

| Category | Scope | Severity | Patterns |
|----------|-------|----------|----------|
| **Mocks** | lib/ | BLOCK | `Mox.defmock` |
| **Stubs** | lib/ | BLOCK | `raise "not implemented"`, `raise :not_implemented` |
| **Placeholders** | all | BLOCK | `# PLACEHOLDER`, `# STUB`, `# MOCK`, `# FIXME`, `# HACK`, `# WORKAROUND`, `# XXX` |
| **Naive** | lib/ | BLOCK | `# naive`, `# temporary`, `# quick and dirty` |
| **Localhost** | lib/ | WARN | `"http://localhost..."` (non-config) |
| **Test Skips** | test/ | WARN | `@tag :skip` without issue reference |

**Commands**:

```bash
mix quality.forbidden_patterns             # Full codebase scan
mix quality.forbidden_patterns --count-only # Machine-readable count
mix quality.forbidden_patterns --category mocks  # Filter by category
```

**Enforcement**: Pre-commit hook (Phase 8) + `mix quality.gates` integration
**Whitelisted**: `lib/mix/tasks/quality/`, `prismatic_credo/`, `config/`, `garden/`, `deps/`, `_build/`
**Policy**: [forbidden-patterns-enforcement.policy.md](.aiad/policies/forbidden-patterns-enforcement.policy.md)

---

## ⚠️ MANDATORY REQUIREMENTS (P0 - ABSOLUTE)

### 0. Stack-Based Conversation Mode Protocol

**ALL SESSIONS** must: Initialize Frame 0 at start, create immutable frame per response, process `/stack|frame|pop|fork|checkpoint` commands, maintain active stack only (no cross-frame contamination)

### 0.1 Universal Autonomous Evolution Protocol

**EVERY LLM SESSION** must trigger platform improvement:

| Phase | Command | Authority | Implementation |
|-------|---------|-----------|----------------|
| Session Start | `mix autoheal.baseline && mix autoevolve status` | MANDATORY | `SessionLifecycle.trigger(:session_start)` |
| Pre-Command | `mix quality.gates.check --fast` | BLOCKING | `SessionLifecycle.trigger(:pre_command)` |
| Post-Command | `mix autoevolve.scan --quick` | AUTOMATIC | `SessionLifecycle.trigger(:post_command)` |
| Session End | `mix autoheal.cycle && mix autoevolve.mega` | MANDATORY | `SessionLifecycle.trigger(:session_end)` |

**Implementation Status** (2026-01-31 - VERIFIED):

| Component | Status | Location | Lines |
|-----------|--------|----------|-------|
| **Session Lifecycle GenServer** | ✅ IMPLEMENTED | `apps/prismatic_claude/lib/prismatic_claude/session_lifecycle.ex` | 905 |
| **Default Hooks** | ✅ IMPLEMENTED | `apps/prismatic_claude/lib/prismatic_claude/session_hooks.ex` | 522 |
| **Event System** | ✅ IMPLEMENTED | Telemetry events: `[:prismatic_claude, :session_lifecycle, *]` | - |
| **Circuit Breaker** | ✅ IMPLEMENTED | Auto-opens after 3 failures, auto-resets after 60s | - |
| **Hook Registration** | ✅ IMPLEMENTED | Priority-based (0-100), enable/disable per hook | - |

**Architecture Note**: SessionLifecycle delegates to SessionHooks for default hook implementations. Hooks execute mix tasks in isolated processes with timeout protection. The circuit breaker pattern prevents cascading failures from flaky mix tasks.

**Hook**: `.aiad/hooks/mandatory-evolution.hook.yaml`

### 0.1 Automatic Startup Context Protocol

**ON FIRST USER MESSAGE**:

1. Execute `mix autoheal.baseline`
2. Check `.claude/session-context/` for latest session
3. Load most recent session context
4. Execute `mix autoevolve status --brief`
5. Display brief debrief (200-300 words)
6. Recommend 3-5 next steps
7. Wait for user directive

### 0.5 MANDATORY GitLab Session Tracking

- ✅ Automatic issue creation on session start
- ✅ Real-time progress tracking
- ✅ NO BYPASS FLAGS
- ❌ Session BLOCKED if tracking fails

```bash
export GITLAB_TOKEN="glpat-xxx"
export GITLAB_PROJECT_ID="korczis/prismatic-platform"
```

### 1. Context Management Protocol

- Load latest context at start
- Auto-save every 30 minutes
- Final save: `.claude/session-context/YYYY-MM-DD-{description}-session.md`
- Include: objectives, actions, files modified, deliverables, decisions, next steps
- **Parallel-Safe**: Check for latest session before saving

### 2. Agent Usage

**Supreme**: `/orchestrate` (10x efficiency), `/archer-supreme`, `/supreme-coordinator`
**Specialists**: 531 AIAD agents across 16 domains ([AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md))

### 2.5 AIAD Standard Integration

**Components**: Agents, Commands, Pipelines, Policies, Adapters
**Coverage**: 531 agents (100%), 214 commands (100%), 101 workflows
**Auto-indexing**: `./.aiad/bin/aiad index`

### 2.6 MCP Auto-Loading

**14+ servers**: prismatic-mcp (P1, 27 tools), context7, filesystem, github, postgres, memory
**Setup**: `./scripts/setup-mcp-servers.sh`

### 2.7 Quality Debt Elimination

**Pre-commit BLOCKS unless**:

1. ✅ Session QDP quota met
2. ✅ Quality gates pass (`mix quality.gates`)
3. ✅ All tests pass
4. ✅ Zero compilation warnings

**Current**: 0 QDP (COMPLETE ELIMINATION)

### 3. TailwindCSS-First

**✅ REQUIRED**: TailwindCSS utilities + Flowbite components only
**❌ FORBIDDEN**: Inline styles, custom CSS

### 3.5 Git Trees (MANDATORY) ✅ IMPLEMENTED

**ALL codebase exploration MUST use Git Trees** (~100x faster)

```bash
# Mix Task (requires compilation)
mix git_trees              # Repository statistics
mix git_trees list [path]  # List files in path
mix git_trees find <regex> # Find by pattern
mix git_trees elixir       # Elixir files only
mix git_trees apps         # List applications with file counts
mix git_trees recent [N]   # Recently modified files
mix git_trees size         # Largest files
mix git_trees duplicates   # Find duplicate filenames
mix git_trees --type=test  # Filter by type (ex, exs, elixir, ts, js, md, yaml, json, test, lean)
mix git_trees --format=json # JSON output

# Shell Script (instant, no compilation)
./scripts/git-trees.sh stats         # Repository statistics (~80ms)
./scripts/git-trees.sh list [path]   # List files
./scripts/git-trees.sh find <regex>  # Find by pattern
./scripts/git-trees.sh apps          # List applications
./scripts/git-trees.sh elixir        # Elixir files only
./scripts/git-trees.sh count [path]  # Count files by extension
./scripts/git-trees.sh size          # Largest files
./scripts/git-trees.sh recent [N]    # Recently modified
```

**Performance**: `git ls-tree` ~80ms vs `find/ls -R` ~500ms+ for 35,000 files
**Enforcement**: All agents MUST use `mix git_trees` or `./scripts/git-trees.sh`
**Docs**: `mix git_trees --help` | `./scripts/git-trees.sh help`

### 4. Zero-Warning + Credo + Static Analysis

```bash
mix compile --warnings-as-errors --force  # ZERO warnings
mix credo --strict                         # ALL checks
mix quality.gates                          # Static analysis
mix test --cover                           # 100% coverage
```

### 4.5 Page Load Performance Standard (P0 - ABSOLUTE)

**ALL pages on prismatic-prod.fly.dev MUST load under 250ms.** Server-side render time MUST be under 100ms. No exceptions, no bypass.

| Metric | Hard Limit | Enforcement |
|--------|-----------|-------------|
| **Total page load** | < 250ms | BLOCKING - merge rejected |
| **Server-side render** | < 100ms | BLOCKING - merge rejected |
| **LiveView mount** | < 150ms | BLOCKING - merge rejected |
| **LiveView handle_event** | < 50ms | BLOCKING - merge rejected |
| **Health check** | < 10ms | BLOCKING - merge rejected |

**Enforcement**: `mix performance.check` (exit code 1 = violation), Benchee tests required for new LiveView pages, CI/CD gate, production telemetry alerts at P95 > 200ms.
**Policy**: [page-load-performance.policy.md](.aiad/policies/page-load-performance.policy.md)
**Violation**: V3 (250-500ms) = BLOCK MERGE, V4 (>500ms) = REJECT + ROLLBACK

### 5-8. Additional Requirements

- **Navigation Protection**: Never break `phx-click` dropdowns
- **Testing Rule**: Run verification workflow after EVERY change
- **TODO Tracking**: `.claude/todos/YYYY/MM/DD/`
- **Reporting Protocol**: `.claude/reports/`

---

## Elixir/OTP Best Practices (ENFORCED)

**MANDATORY POLICY**: All Elixir code MUST comply with [Elixir Best Practices Policy](.aiad/policies/elixir-best-practices.policy.md)
**Enforcement Agent**: [Elixir Architect](.aiad/agents/elixir-architect.agent.md)

### Absolute Rules

| Rule | Enforcement |
|------|-------------|
| **OTP First** | Every state has own process, no shared mutable state |
| **Process Topology** | Supervision tree documented before code |
| **Functional Purity** | Side-effects only at system edges |
| **Naming Standards** | No Manager/Handler/Utils/Helper |
| **Error Handling** | `{:ok, _}` / `{:error, _}` everywhere |
| **No Magic Macros** | Macros only for boilerplate |

### Quick Checklist

```
□ Process for every stateful entity
□ Supervision tree documented
□ Functions are pure (side-effects at edges)
□ {:ok, _} / {:error, _} pattern
□ No forbidden naming (Manager, Handler, Utils)
□ Could NOT be written same way in Node.js
```

### Meta-Rule
>
> **If the same solution could be written identically in Node.js, it's WRONG.**

---

## Architecture

**Stack**: Elixir 1.19+/Phoenix umbrella | LiveView/Flowbite/TailwindCSS | PostgreSQL/ETS/Redis/Meilisearch/KuzuDB | Ollama

```
apps/
├── prismatic_storage_core/  # Traits, protocols, behaviors
├── prismatic/               # Main API, coordination
├── prismatic_api/           # Auto-introspecting OpenApiSpex REST API (port 4004)
├── prismatic_web/           # LiveView dashboards (port 4000)
├── prismatic_agents/        # 370 agents runtime
├── prismatic_storage_*/     # Adapters (ETS, Ecto, Meilisearch, KuzuDB)
```

---

## Prismatic DD - Client/Loader Pipeline

**Status**: Implemented | **Route**: `/hub/dd/pipeline` | **App**: `prismatic_dd`

Two-phase PostgreSQL-backed entity loading pipeline with self-registering sources:

| Component | Purpose |
|-----------|---------|
| **Source Behaviour** | `use PrismaticDd.Source` + `register_source/1` macro + `@after_compile` → ETS |
| **SourceRegistry** | ETS-backed GenServer, sub-ms lookups by slug/group |
| **Client** | Fetch phase - downloads raw data → `dd_fetch_records` |
| **Loader** | Load phase - normalize + upsert → `dd_entities` + `dd_relationships` |
| **Scheduler** | Configurable periodic fetch+load per group (1h-168h intervals) |
| **Repo** | DD-specific Ecto ops: upsert, diff detection, batch insert |

**Registered Sources**: ForbesCz (~100), Parliament (~200), Senate (~81), LocalGov (~200)

**PostgreSQL Tables**: `dd_entities`, `dd_relationships`, `dd_fetch_records`, `dd_load_runs`, `dd_entity_attributes` (all UUID PKs, JSONB attributes)

**Usage**:

```elixir
{:ok, run} = PrismaticDd.Client.fetch_group(:forbes)   # Fetch raw data
{:ok, run} = PrismaticDd.Loader.load_group(:forbes)     # Normalize + persist
PrismaticDd.Scheduler.trigger(:forbes)                   # Full pipeline
PrismaticDd.Scheduler.pause()                            # Pause scheduler
{:ok, status} = PrismaticDd.Scheduler.status()           # Schedule info
```

**Docs**: [DD CLAUDE.md](apps/prismatic_dd/CLAUDE.md)

---

## Prismatic Perimeter - EASM MVP (M46)

**Status**: MVP Complete | **Milestone**: M46 | **Route**: `/perimeter`

External Attack Surface Management competing with BitSight, Black Kite, SecurityScorecard:

| Feature | Description |
|---------|-------------|
| **Security Ratings** | A-F grades with numeric scores (300-900) |
| **Asset Discovery** | Domains, IPs, certificates, cloud resources, services |
| **Compliance** | NIS2 Directive (EU 2022/2555), ZKB 264/2025 Sb. (Czech) |
| **Risk Scoring** | Evidence-based scoring with confidence levels |
| **Dashboard** | LiveView real-time monitoring at `/perimeter` |

**Routes**:

- `/perimeter` - Main dashboard with overview metrics
- `/perimeter/assets` - Asset inventory with filtering
- `/perimeter/compliance` - Detailed compliance assessment
- `/perimeter/easm` - Advanced EASM dashboard

**Usage**:

```elixir
# Discover attack surface
{:ok, surface} = PrismaticPerimeter.discover("example.com")

# Get security rating
{:ok, rating} = PrismaticPerimeter.security_rating("example.com")
# => %{grade: :B, score: 780, industry_percentile: 72}

# Assess compliance
{:ok, assessment} = PrismaticPerimeter.assess_compliance("example.com", [:nis2, :zkb])
```

**Docs**: [Perimeter CLAUDE.md](apps/prismatic_perimeter/CLAUDE.md)

---

## Prismatic API - Auto-Introspecting REST Gateway

**Status**: In Development | **Port**: 4004 | **Route**: `/api/v1/:app/:action`

Standalone Phoenix app that automatically discovers all public functions across all `Prismatic*` facade modules via Elixir introspection (`Code.fetch_docs/1`, `Code.Typespec.fetch_specs/1`, `Module.__info__/1`) and exposes them as a fully documented OpenAPI 3.0 REST API. Zero manual configuration.

| Feature | Description |
|---------|-------------|
| **Auto-Discovery** | Boot-time scan of all Prismatic* facade modules, ETS-cached |
| **Type Mapping** | Elixir @spec AST -> OpenAPI JSON Schema (automatic) |
| **Generic Dispatch** | Single controller resolves `{app, action}` -> `module.function(args)` |
| **OpenApiSpex 3.0** | Full spec with SwaggerUI at `/api/swaggerui` |
| **Auth** | Inherits `PrismaticWeb.Plugs.APIAuth` + RBAC |

**Routes**:

- `/api/v1/health` - Health check
- `/api/v1/endpoints` - List all discovered endpoints
- `/api/v1/:app/:action` - Generic dispatch (GET for 0-2 params, POST otherwise)
- `/api/openapi` - OpenAPI 3.0 JSON spec
- `/api/swaggerui` - Interactive Swagger UI

**Usage**:

```bash
# Health check
curl http://localhost:4004/api/v1/health

# List all discovered endpoints
curl http://localhost:4004/api/v1/endpoints

# Call any Prismatic facade function
curl -X POST http://localhost:4004/api/v1/perimeter/discover \
  -H "Content-Type: application/json" \
  -d '{"domain": "example.com"}'

# Get OpenAPI spec
curl http://localhost:4004/api/openapi
```

**Architecture**:

```
Scanner → Registry (ETS) → DispatchController → safe_apply(Module, :function, args) → JSON
           ↓
    TypeMapper → OpenApiSpex Schema
           ↓
    ApiSpec → SwaggerUI
```

**Docs**: [API CLAUDE.md](apps/prismatic_api/CLAUDE.md)

---

## Prismatic Promo Site - Public Landing Page

**Status**: Live | **URL**: https://korczis.github.io/prismatic-promo | **Source**: [GitHub](https://github.com/korczis/prismatic-promo)
**Content**: 2,381 pages | 51 sections | Academic quality standards | TailwindCSS 3.4 + Flowbite 2.3 + Alpine.js | Global glossary hover cards

| Component | Technology |
|-----------|------------|
| **Generator** | Zola 0.22.1 (local) / 0.19.2 (CI) |
| **Styling** | TailwindCSS 3.4 + Flowbite 2.3 |
| **Interactivity** | Alpine.js 3.13.5 (filtering, registry, search) |
| **Hosting** | GitHub Pages + GitLab Pages (dual) |
| **CI/CD** | GitHub Actions + GitLab CI |

### Content Quality Enhancement

**Agent**: [promo-content-enhancer](.aiad/agents/promo-content-enhancer.agent.md)
**Tooling**: `mix promo.enhance` (quality analysis), `mix promo.glossary_data` (hover card data)

```bash
# Analyze content quality across all sections
mix promo.enhance

# Filter by section
mix promo.enhance --section architecture

# Generate glossary hover card data (601 entries)
mix promo.glossary_data

# Preview without writing
mix promo.glossary_data --dry-run --verbose

# Build and verify
cd sites/promo && zola build
```

**Quality Standards** (per file):

| Criterion | Threshold | Points |
|-----------|-----------|--------|
| Word count | 1,500+ words | 50/100 |
| Section structure | 8+ `##` sections | 25/100 |
| Frontmatter `[extra]` | 5+ keys | 15/100 |
| Cross-references | 3+ `@/` links | 10/100 |
| **PASS threshold** | **75/100** | |

**Zola Constraints** (MANDATORY for section `_index.md` files):

- **NO** `[taxonomies]` block -- use `[extra]` for tags/categories
- **NO** `date` or `updated` fields in root frontmatter -- use `[extra].date_created`
- **ALL** `@/path/file.md` links must point to existing files (build fails otherwise)
- Page files (non-index) support `date`, `[taxonomies]`, and full Zola frontmatter

### Content Sections

| Section | Files | Status |
|---------|-------|--------|
| **agents** | 427 | Content present, enhancement in progress |
| **commands** | 217 | Content present, enhancement in progress |
| **glossary** | 601 | Enhanced with hover cards, all entries have descriptions |
| **osint** | 106 | High quality (many already 1,500+ words) |
| **apps** | 88 | Content present, index enhanced |
| **technologies** | 45 | Content present, enhancement in progress |
| **capabilities** | 17 | Index enhanced to academic quality |
| **architecture** | 13 | Index enhanced to academic quality |
| **teams** | 7 | Content present |
| **registry** | 3 | Content present |
| **faq** | 1 | Content present |

### Local Development

```bash
cd sites/promo
npm install                    # Install TailwindCSS + dependencies
npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css
zola serve                     # http://127.0.0.1:1111
zola build                     # Build to public/ (~240s, 2,381 pages)
```

### Security Notes

- **NO source code** from main platform is exposed
- **NO secrets** or API keys in promo site
- **Separate repository** for deployment - complete isolation from private codebase
- Templates contain only public marketing content

---

## Key Commands

**Development**: `/orchestrate`, `/code`, `/fix`, `/test`, `/refactor`, `/optimize`, `/svihadlo`, `/lean`
**Evolution (HARDCODED)**: `/autoheal.baseline`, `/autoheal.cycle`, `/autoevolve.status`, `/autoevolve.mega`, `/quality.gates.check`
**Intelligence**: `/investigate`, `/email-osint`, `/google-hacking`, `/ghost-recon`, `/delta-force`, `/navy-seal`
**Perimeter**: `/perimeter`, `/perimeter/assets`, `/perimeter/compliance`, `/perimeter/easm`
**API**: `/prismatic-api status`, `/prismatic-api endpoints`, `/prismatic-api rescan`, `/prismatic-api spec`
**Color-Team Security**: `/color-team status`, `/red-team scenario`, `/blue-team posture`, `/purple-team closure`, `/white-verify`
**Promo Site**: `mix promo.enhance`, `mix promo.glossary_data`, `zola build`, `zola serve`
**Crisis**: `/emergency`, `/archer-supreme`
**Local AI**: `/ollama status|models|install|config|test|optimize`
**Livebook**: `just livebook`, `just livebook-distributed`, `just livebook-osint`, `just livebook-agents`, `just livebook-security`, `mix livebook create|start|validate`

**Full catalog**: [COMMAND_REGISTRY.md](.claude/COMMAND_REGISTRY.md)

---

## SEADF Framework

**7 Subsystems**: Scanner, Pipeline, Quality Guardian, Knowledge Sync, Cross-Domain Innovator, Autonomous Reporter, Enhanced Healing (5-level)

```bash
mix seadf status --verbose
mix seadf evolve ecosystem
mix seadf heal quality_guardian
```

---

## GARDEN - Legacy Knowledge

**22 repos | 3,050+ files | 55+ patterns | 20+ years**

| Tier | Key Repos |
|------|-----------|
| T1 Production | sig (OSINT), prismatic (AI) |
| T2 Active | kuzu-ex, crisstal, code-weaver |
| T3 Libraries | simple_geocoder, job-processor |
| T4 Archive | prismatic-legacy (1,302 files) |
| T5 R&D | comtesse (Rust), prismatic-scrapper |

**Value**: 250+ OSINT providers, Blackboard system, KuzuDB SDK, 55+ patterns
**Commands**: `/gardener status|sync|cultivate`, `/garden-explore`, `/garden-extract`
**Docs**: [Guide](.aiad/guides/GARDEN-MASTER-INTEGRATION-GUIDE.md) | [Patterns](.aiad/patterns/garden-patterns.library.md)

---

## Production Infrastructure

**Deploy**: GitLab CI/CD + Fly.io | Staging: prismatic-staging.fly.dev | Prod: prismatic-prod.fly.dev

### GitLab CI YAML Patterns (MANDATORY)

**10-Level Nesting Limit** - GitLab rejects deeper nesting

| Pattern | Status |
|---------|--------|
| `- command` | ✅ REQUIRED |
| `- 'cmd; cmd'` | ✅ REQUIRED |
| `- \|` (literal) | ❌ FORBIDDEN |
| `- >-` (folded) | ❌ FORBIDDEN |
| `<< EOF` (heredoc) | ❌ FORBIDDEN |

**Complex Logic**: Extract to scripts (`scripts/*.sh`)

---

## GitLab Milestone Strategic Intelligence

**Total Assets**: 20 milestones | 6 ACTIVE | 14 CLOSED | 102+ issues
**Critical Path**: MVP Prismatic Perimeter → Czech Registry → AI Drift MVP
**Strategic Authority**: ARCHER SUPREME Analysis (2026-01-28)

### Active Milestones (P0-P2 Priority)

**TIER 1: CRITICAL PRODUCTION (P0)**

- **MS-6250432**: MVP Prismatic Perimeter (Due: 2026-01-31) - P0 Security (#1259), Monitoring (#1274), Validation (#1276)
- **MS-6253645**: SPARKLINE NEXT Contract Lock (Due: 2026-01-16) - P0 Canonicalization (#1232), Contract Tests (#1233)

**TIER 2: FEATURE DEVELOPMENT (P1)**

- **MS-6255888**: Vision Analysis Implementation (Due: 2025-02-15) - Safety-Critical Vision Core
- **MS-6250279**: Czech Registry Autocrawler (Due: 2026-02-15) - 3NL OSINT Adapters

**TIER 3: ADVANCED FEATURES (P2)**

- **MS-6284157**: AI Drift MVP (Due: 2026-03-11) - HR Decision Monitoring
- **MS-6251342**: Hawkeye Security & Compliance (Ongoing) - OWASP, GDPR, RBAC

### Execution Phases

| Phase | Duration | Focus | Key Deliverables |
|-------|----------|-------|------------------|
| **Emergency Stabilization** | 2 weeks | P0 Critical | Security, Monitoring, MVP Validation |
| **Foundation Architecture** | 2-4 weeks | P0-P1 | SPARKLINE, Contracts, Quality 68→80 |
| **Feature Development** | 4-8 weeks | P1 | Vision Analysis, Dashboard, Architecture |
| **Integration & Production** | 8-12 weeks | P1-P2 | Registry, Production, Testing |

**Documentation**: [GitLab Strategic Analysis](.claude/session-context/2026-01-28-archer-supreme-gitlab-milestone-strategic-analysis-session.md)

---

## Current Platform State

**Quality**: 100/100 | 13/13 domains | 0 warnings | 0 debt | Trinity COMPLIANT
**Codebase**: 115 umbrella apps | 530 agents | 214 commands | ~2.8M LOC | 48,124 total files
**Evolution**: Gen 19 Ecosystem Expansion | 0.9995 fitness | 13-layer Trinity Gate | 4 OSS packages

---

## Documentation

| Resource | Path |
|----------|------|
| Knowledge Index | `.claude/KNOWLEDGE_INDEX.md` |
| Agent Registry | `.claude/AGENT_REGISTRY.md` |
| AIAD Standard | `.aiad/README.md` |
| Session Context | `.claude/session-context/` |
| Workflows | `.claude/workflows/` |
| Architecture | `docs/architecture/` |

---

## Testing

**121 tests**: Phase 1 (36 Workflow/Step), Phase 2 (41 Storage/Web/Agent), Phase 3 (44 E2E)

```elixir
use PrismaticStorage.AdapterContractTest, adapter_module: MyAdapter
```

---

## Contributing

**Agent**: `.aiad/agents/*.agent.md` with `agent-spec` → `./.aiad/bin/aiad index`
**Command**: `.aiad/commands/*.cmd.md` with `command-spec`

---

## ABSOLUTE ENFORCEMENT v6.0

**Auto QDP Elimination + Evolve**:

```bash
git commit -m "feature: new functionality"
# → Auto QDP scan → Auto elimination → Auto /evolve → Authorized
```

**Authority**: ABSOLUTE SUPREME | Zero Exceptions | 100% Automation

---

*Built with precision. Ready for the future.*
*Version 8.0.0 | Claude Opus 4.6 | 2026-02-21*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
