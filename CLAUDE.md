# CLAUDE.md - Prismatic Platform

**Version**: 8.0.0 (GENERATION 19 ECOSYSTEM EXPANSION)
**Last Updated**: 2026-02-21
**Platform Statistics**: 535 AIAD agents | 219 AIAD commands | 135 apps | ~2.8M LOC | Quality 100/100 (PERFECT) | Gen 19 Ecosystem Expansion (0.9995 fitness) | 4 OSS packages | 13-layer Trinity Gate | 127 OSINT tools (Self-Registering)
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
**Evolution**: Gen 1→19, 0.9995 apex fitness, 535 agents, 13-layer Trinity Gate, 127 OSINT tools via Self-Registering UI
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

**100 Interactive Livebooks** across 10 domains (OSINT, Storage, AI, Academy, Quality, Performance, Security, API, Data Analysis, Platform Admin)
**Commands**: `just livebook`, `just livebook-distributed`, `just livebook-osint`, `just livebook-agents`, `just livebook-security`
**Full details**: [Livebook Ecosystem](.claude/docs/livebook-ecosystem.md) | [Ecosystem Plan](docs/livebook/COMPREHENSIVE_ECOSYSTEM_PLAN.md)

---

## Prismatic Academy - Interactive Learning Platform

**Status**: Production Ready | **Route**: `/academy` | **Architecture**: Metaprogramming + ETS Registry

Revolutionary interactive learning platform demonstrating platform capabilities through real-world cases involving conflicting signals, incomplete information, and measurable decision-making outcomes. Features self-registering topic architecture with cross-system integration.

| Component | Description |
|-----------|-------------|
| **20 Topic Modules** | Self-registering via metaprogramming across 6 categories (OSINT, Security, AI/ML, Data Science, Decision Science, Crisis Management) |
| **3 Integration Modules** | GlossaryIntegration (92/100), LabsIntegration (88/100), UnifiedNavigation (85/100) for cross-system orchestration |
| **ETS Registry** | Sub-millisecond topic access via 3 ETS tables (topics, interconnections, search_index) |
| **Multi-Lab Orchestration** | Cross-lab session management with result chaining across playbook/blackboard/jupyter/lean types |
| **Unified Progress Tracking** | Cross-system progress visualization spanning Academy, Labs, and Glossary |
| **Evidence-Based Learning** | Real-time confidence tracking with Chart.js visualization and decision recording |

### Core Categories & Featured Topics

| Category | Count | Featured Topics |
|----------|-------|-----------------|
| **OSINT & Intelligence** | 4 | Signal Synthesis (GRACE framework), Social Media OSINT (RESPECT framework), Network Intelligence |
| **Security & Defense** | 4 | Advanced Threat Hunting (HUNTER framework), API Security Analysis, AI/ML Security Defense |
| **Data Science & Analytics** | 4 | Advanced Data Analysis, Uncertainty Quantification, Dimensionality Reduction, Distribution Drift |
| **AI & Machine Learning** | 4 | Feature Attribution, Probability Calibration, Sensitivity Analysis |
| **Decision Science** | 2 | Multi-Criteria Aggregation, Decision Integrity Frameworks |
| **Crisis Management** | 2 | Cognitive Load Crisis Management, Compliance Automation |

### Integration Architecture

```
Academy Topics ←→ GlossaryIntegration ←→ 601 Glossary Terms
       ↕                                        ↕
LabsIntegration ←→ UnifiedNavigation ←→ Context Engine
       ↕                                        ↕
Labs Execution ←→ Progress Tracker ←→ Recommendation Engine
```

**API Integration**: All Academy functions auto-discovered by Prismatic API at `/api/v1/academy/*`
**LiveView Dashboard**: Interactive filtering, sorting, pagination with Alpine.js components
**Test Coverage**: 100% with 35+ test files covering unit, integration, and performance scenarios

**Docs**: [Academy CLAUDE.md](apps/prismatic_academy/CLAUDE.md) | [API Reference](apps/prismatic_api/CLAUDE.md)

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

## ARCHER SUPREME Anti-Shortcut Doctrine (COSMIC CLEARANCE)

**NEW (2026-03-01)**: ABSOLUTE PROHIBITION of shortcuts | **Authority**: COSMIC CLEARANCE

**NEVER EVER** introduce shortcuts in ANY form:
- ❌ Placeholders, mocks, stubs in lib/
- ❌ Hardcoded values (use config/env)
- ❌ TODO/FIXME/XXX in lib/ code
- ❌ "Naive" or "temporary" implementations
- ❌ `raise "not implemented"` patterns

**TASK LIMITS**: Maximum 15 minutes per task | Prefer 3-layer nesting
**TRANSITIVE FIXING**: Fix ANY shortcuts discovered in touched code BEFORE completing primary task

**Doctrine**: [archer-supreme-anti-shortcut.doctrine.md](.aiad/doctrine/archer-supreme-anti-shortcut.doctrine.md)
**Enforcement**: Pre-commit hooks, Quality Floor Guardian, Agent validation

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

**20 agents** across **6 color teams** (Gray/Red/Blue/Purple/White/Black) | Epistemic security through adversarial-defensive synthesis
**Authorization**: CTF challenges, defensive security research, authorized penetration testing ONLY | Simulation-only with synthetic data
**Commands**: `/color-team status`, `/red-team scenario`, `/blue-team posture`, `/purple-team closure`
**Full details**: [Color-Team Security](.claude/docs/color-team-security.md) | [Agents](.aiad/agents/) | [Red Team Safety](.aiad/policies/red-team-safety.policy.md)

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

## Epistemic Verification System

**Location**: `apps/prismatic/lib/prismatic/epistemic/`
**Status**: Production | **Integration**: Trinity Gate Layer 12

The platform's comprehensive epistemic verification system ensures evidence-based decision validation with complete traceability and integrity enforcement.

### Core Components

| Component | Purpose | Location |
|-----------|---------|----------|
| **VerdictSchema** | Structured epistemic verdicts with evidence chains | `epistemic/verdict_schema.ex` |
| **VerdictArtifactEnforcer** | 9-check evidence chain validation system | `epistemic/verdict_artifact_enforcer.ex` |
| **ReasoningTrace** | Reasoning chain tracking and validation | `epistemic/reasoning_trace.ex` |
| **EpistemicIR** | Intermediate representation for evidence | `formal/epistemic_ir.ex` |

### VerdictArtifactEnforcer - 9-Check Validation System

**Purpose**: Complete evidence chain integrity validation for epistemic verdicts

**Nine Validation Checks**:
1. **Confidence Bounds** - Ensures 0.0-1.0 range validation
2. **Evidence Presence** - Requires non-empty evidence
3. **Evidence Count Threshold** - Sufficient evidence for confidence level
4. **Source Diversity** - Multiple sources for high-confidence verdicts
5. **Temporal Consistency** - Evidence timestamps precede verdict
6. **Provenance Chain** - Complete source tracking required
7. **Decision Coherence** - Decision alignment with confidence
8. **Artifact Integrity** - SHA-256 hash validation via ArtifactContract
9. **Assertion Linking** - Valid artifact references via AssertionContract

**Enforcement Levels**:
- `:strict` - Blocks on any violations (autonomous implementations, security-critical)
- `:standard` - Blocks on errors/critical (general platform operations) **[DEFAULT]**
- `:permissive` - Reports only (UI interactions, development)

### Integration Points

**Trinity Bridge Integration**:
```elixir
verdict = VerdictSchema.from_trinity_bridge(result, 0.85)
case VerdictArtifactEnforcer.enforce(verdict, level: :strict) do
  {:ok, %{status: :passed}} -> proceed_with_verdict(verdict)
  {:error, %{violations: violations}} -> handle_violations(violations)
end
```

**Platform Components**:
- **Trinity Gate Layer 12**: Contract compliance verification
- **Autoevolve**: Implementation validation with strict enforcement
- **OSINT**: Intelligence assessment with standard enforcement
- **LLM Orchestrator**: Reasoning chain validation
- **Quality Gates**: Evidence chain integrity checks
- **CI/CD**: Pre-commit epistemic contract enforcement

### Mix Task Integration

**Command**: `mix epistemic.enforce_contracts`

```bash
# Standard validation on recent verdicts
mix epistemic.enforce_contracts --recent

# Strict enforcement on all verdicts for CI/CD
mix epistemic.enforce_contracts --all --level strict --format json

# JUnit output for test reporting
mix epistemic.enforce_contracts --format junit --output-file results.xml
```

**CI/CD Integration**:
- Pre-commit hook Phase 11: `mix epistemic.enforce_contracts --recent --level=standard`
- GitLab CI: `mix epistemic.enforce_contracts --all --level=strict --format=json`

### Documentation

- **[Integration Guide](docs/architecture/verdict-artifact-enforcer-integration.md)** - Comprehensive integration patterns
- **[Usage Examples](docs/examples/verdict-artifact-enforcer-examples.md)** - Practical implementation examples
- **[Prismatic Core CLAUDE.md](apps/prismatic/CLAUDE.md)** - Technical implementation details

---

## ∇∞ NABLA INFINITY + ADDICTION PRESERVATION

**Epistemic Framework** | 7 Non-Negotiable Axioms | 13-layer Trinity Gate (Structural + Logical + Formal Consistency)
**Core**: Signal Plurality, Contradiction Preservation, Provenance Mandatory, Time Decay, Unknown Valid
**Trinity Gate**: ALL 3 must pass (Graph DAG + Rule-Based + Modal Logic/Lean4) before any claim is established
**Transition**: EXPLORATION (∇∞) → confidence ≥0.95 AND trinity_gate.passed → EXECUTION (NM/ND)
**Full details**: [NABLA Infinity](.claude/docs/nabla-infinity.md) | [Doctrine](.aiad/doctrine/nabla-infinity.doctrine.md) | [Integration Guide](.aiad/guides/NABLA-AIAD-INTEGRATION-GUIDE.md)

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
**Specialists**: 535 AIAD agents across 16 domains ([AGENT_REGISTRY.md](.claude/AGENT_REGISTRY.md))

### 2.5 AIAD Standard Integration

**Components**: Agents, Commands, Pipelines, Policies, Adapters
**Coverage**: 535 agents (100%), 219 commands (100%), 101 workflows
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

### 4. Unified Credo+NMND Enforcement + Static Analysis

**Status**: Production Ready | **Authority**: COSMIC CLEARANCE | **Integration**: Phase 12 Git Hooks + CI/CD

The platform uses a unified Credo+NMND enforcement system that integrates NO MERCY, NO DOUBTS quality checks directly into the standard Credo workflow for seamless development experience.

```bash
mix compile --warnings-as-errors --force  # ZERO warnings
mix credo --strict                         # Unified Credo+NMND checks
mix quality.gates                          # Additional static analysis
mix test --cover                           # 100% coverage
```

**NMND-Specific Checks** (Integrated into Credo):
```bash
# Quick NMND enforcement (git hooks)
mix credo --strict --only EnumRandomInProduction,RandInProduction,IoPutsInProduction,ModuleNaming

# Full analysis with JSON output (CI/CD)
NO_COLOR=1 mix credo --strict --format json

# CI/CD enforcement script
.gitlab-ci/scripts/credo-nmnd-enforcement.sh enforce
```

**NMND Violation Types**:
- **EnumRandomInProduction**: Detects `Enum.random/1` → Use hash-based deterministic selection
- **RandInProduction**: Detects `:rand.uniform/1` → Use seeded generator or deterministic logic
- **IoPutsInProduction**: Detects `IO.puts/1` → Remove debug prints from production code
- **ModuleNaming**: Enforces domain-specific naming → Rename using business terminology

**Architecture**: 4 custom Credo checks integrated into `.credo.exs` with optimized AST caching, telemetry integration, and performance-optimized execution (~30s for NMND-only, ~98s for full analysis).

**Documentation**: [Migration Guide](.claude/docs/CREDO-NMND-MIGRATION-GUIDE.md) | [Architecture](.claude/docs/CREDO-NMND-ARCHITECTURE.md) | [Operations](.claude/docs/CREDO-NMND-OPERATIONS.md) | [Integration Summary](.claude/docs/CREDO-NMND-INTEGRATION-SUMMARY.md)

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
**NEW (v2.0.0)**: COMPREHENSIVE DEVELOPMENT STANDARDS - Every new Elixir file MUST have:
- ✅ ALL public functions fully implemented (zero stubs/mocks/placeholders)
- ✅ COMPLETE documentation (@moduledoc + @doc for all public functions)
- ✅ WORKING doctests for all public functions
- ✅ TYPE specifications (@spec) for all public functions
- ✅ BENCHMARKS for performance-critical functions
- ✅ README.md in every lib/ directory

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
ARCHITECTURE & OTP:
□ Process for every stateful entity
□ Supervision tree documented
□ Functions are pure (side-effects at edges)
□ {:ok, _} / {:error, _} pattern
□ No forbidden naming (Manager, Handler, Utils)
□ Could NOT be written same way in Node.js

FILE STANDARDS (v2.0.0 - NEW):
□ ALL public functions fully implemented (no stubs)
□ EVERY public function has @doc + @spec
□ EVERY public function has working doctests
□ Performance-critical functions have benchmarks
□ EVERY lib/ directory has README.md
□ Zero TODO/FIXME/XXX in lib/ code
□ 100% documentation coverage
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

**Status**: Live | **URL**: https://korczis.github.io/prismatic-promo | 2,381 pages | 51 sections
**Stack**: Zola 0.22.1 + TailwindCSS 3.4 + Flowbite 2.3 + Alpine.js | GitHub Pages + GitLab Pages
**Tooling**: `mix promo.enhance` (quality), `mix promo.glossary_data` (hover cards), `cd sites/promo && zola build`
**Zola Constraints**: `_index.md` files: NO `[taxonomies]`, NO `date` in root frontmatter; ALL `@/path/file.md` links must exist
**Full details**: [Promo Site](.claude/docs/promo-site.md) | [Agent](.aiad/agents/promo-content-enhancer.agent.md)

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
**Codebase**: 135 umbrella apps | 535 agents | 219 commands | ~2.8M LOC | 43,998 total files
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
