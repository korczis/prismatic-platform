# .aiad/ - AI-Assisted Development Standard

> **UNIVERSAL GOVERNING DOCTRINE: 22-PILLAR ENFORCEMENT** | **COSMIC CLEARANCE** | **ALL SESSIONS MANDATORY** | **ZERO EXCEPTIONS**
>
> **22 PILLARS**: 3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE+BURL+CDUP+TEAM
>
> **Core**: [3NL](../docs/reports/archive/UNIVERSAL_PROJECT_INSTRUCTIONS_3NL.md) + [NMND](doctrine/no-mercy-no-doubts.doctrine.md) + [NWB](../CLAUDE.md#no-way-back-nwb---permanent-solution-doctrine) + [FLLM](policies/flowbite-llm-compliance.policy.md) + [M5M](policies/m5m-universal-enforcement.policy.md) + [NCLB](policies/nclb-universal-enforcement.policy.md)
> **Engineering**: [TACH](policies/tach-testing-doctrine.policy.md) + [ZERO](policies/zero-runtime-error-prevention.policy.md) + [PERF](policies/perf-performance-enforcement.policy.md) + [SEAL](policies/seal-security-enforcement.policy.md) + [DEPS](policies/deps-dependency-hygiene.policy.md) + [DOCS](policies/docs-documentation-standard.policy.md) + [OTEL](policies/otel-observability-enforcement.policy.md) + [GITL](policies/gitl-traceability-doctrine.policy.md) + [KNOW](../CLAUDE.md#know-knowledge)
>
> All AIAD components operate under absolute 19-pillar doctrine enforcement. Every component MUST comply or be rejected.
>
> **References**: [Platform CLAUDE.md](../CLAUDE.md) | [AGENTS.md](../AGENTS.md) | [ARCHER SUPREME](doctrine/archer-supreme-anti-shortcut.doctrine.md)

**Version**: 7.2.0 (19-PILLAR DOCTRINE ENFORCEMENT)
**Status**: Production Ready (Generation 18+ Full Autonomy + 19-Pillar Doctrine + COSMIC CLEARANCE)
**Last Updated**: 2026-04-28
**Achievement**: 93 umbrella apps, 552 agents, 228 AIAD commands, pre-commit (8 blocking pillars per mix.exs:481), CI (17 pillars via mix check.doctrines; CZE via bash hook), 15,240 source files, 6,248 test files
**Doctrine**: **[NO MERCY, NO DOUBTS v2.0.0](doctrine/no-mercy-no-doubts.doctrine.md)** + **[Addiction Preservation v1.0.0](doctrine/addiction-preservation.doctrine.md)** + **[ARCHER SUPREME Anti-Shortcut](doctrine/archer-supreme-anti-shortcut.doctrine.md)** - Absolute execution with epistemological integrity

### Garden Integration
**116 repositories** | **~3,050+ files** | **20+ years history** | **55+ patterns** | **14 extractable components**

### Epistemological Foundation
**ADDICTION PRESERVATION v1.0.0** - All AIAD components operate under rigorous epistemological constraints ensuring evidence-based decision making, contradiction preservation, and formal verification protocols. See: [Doctrine](doctrine/addiction-preservation.doctrine.md)

---

## NO MERCY, NO DOUBTS

**ALL AIAD TOOLING OPERATES UNDER THIS DOCTRINE** | **Sig Nihl Classification: L3** | **[Full Doctrine](doctrine/no-mercy-no-doubts.doctrine.md)** | **[Enforcement Policy](policies/no-mercy-no-doubts-enforcement.policy.md)**

> *"Reality has memory. And no sense of humor. Systems don't care about intentions. They respond only to execution."*

### Core Principles

| Principle | Meaning |
|-----------|---------|
| **NO MERCY** | Zero tolerance for errors that return. Hardness toward mistakes, not people. A system that doesn't survive the hammer won't survive reality. |
| **NO DOUBTS** | End hesitation when data is sufficient. Turning off internal noise when you already have the data. Hesitation is fear dressed as deliberation. |

### Architectural Integration: Nabla/Prismatic

```
┌─────────────────────────────────────────────────────────┐
│  ∇ NABLA (∞)           │  NO MERCY / NO DOUBTS          │
│  ─────────────         │  ─────────────────────          │
│  • Maps uncertainty    │  • Control regime              │
│  • Parallel hypotheses │  • Collapse point              │
│  • Exploration mode    │  • Execution trigger           │
├─────────────────────────────────────────────────────────┤
│  EXPLORATION ──────────────────────────► EXECUTION       │
│  (Nabla)              [NM/ND Cut-off]      (Action)     │
└─────────────────────────────────────────────────────────┘
```

**NM/ND = The point where probabilities collapse into action.**

- **Nabla** gives Prismatic depth (exploration, hypotheses, uncertainty modeling)
- **NM/ND** gives Prismatic spine (boundaries, decisions, execution)

*Without a spine, even the smartest organism is just a pile of nerves.*

### Enforcement Block

Every agent, command, workflow, fragment, and policy MUST include:

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

### Mantras

| Phase | Mantra |
|-------|--------|
| **Pre-Execution** | *"I will execute without mercy. I will act without doubt."* |
| **During Execution** | *"No shortcuts. No compromises. No excuses."* |
| **Post-Execution** | *"Verified. Validated. Victorious."* |

### Evidence: Platform Results

| Metric | Status | Source |
|--------|--------|--------|
| Health Score | Run `mix health.score` for current value | `Prismatic.NCLB.HealthScore` |
| Platform Truth | Run `mix truth.report` for all metrics | `Prismatic.NCLB.PlatformTruth` |
| Compilation Warnings | Some remain (cross-app deps) | `mix compile --warnings-as-errors` |
| Doctrine Enforcement | 8 pillars blocking at pre-commit (via `mix check.precommit`), 17 pillars in CI, CZE via bash hook | `.githooks/pre-commit`, `mix check.doctrines`, `.githooks/pre-commit.d/44-cze-language-check` |

**Run `mix truth.report` for dynamically computed metrics. Do not hand-maintain values here.**

**Documentation**: [doctrine/no-mercy-no-doubts.doctrine.md](doctrine/no-mercy-no-doubts.doctrine.md) | [policies/no-mercy-no-doubts-enforcement.policy.md](policies/no-mercy-no-doubts-enforcement.policy.md) | [fragments/no-mercy-no-doubts.frag.md](fragments/no-mercy-no-doubts.frag.md)

**Compliance Check**: Use `/nmnd-status` to verify doctrine compliance across the ecosystem.

---

## ARCHER SUPREME ANTI-SHORTCUT DOCTRINE (COSMIC CLEARANCE)

**NEW (2026-03-01)**: ABSOLUTE prohibition of shortcuts | **Authority**: ARCHER SUPREME Directive

**ZERO TOLERANCE**:
- ❌ Placeholders, mocks, stubs in lib/
- ❌ Hardcoded values (localhost, IPs, URLs)
- ❌ TODO/FIXME/XXX in lib/ code
- ❌ "Naive" or "temporary" implementations
- ❌ `raise "not implemented"` patterns

**BANNED CODE PATTERNS** (enforced by pre-commit hooks):
- ❌ `String.to_atom/1` → use `String.to_existing_atom/1` or allowlist
- ❌ `rescue _` / `rescue _ ->` → catch specific exception types
- ❌ `:erlang.binary_to_term(data)` → use `binary_to_term(data, [:safe])`
- ❌ `Process.sleep` in GenServers → use `receive do after N -> :ok end`
- ❌ `length(list) == 0` / `> 0` → use `list == []` / `list != []` (O(1) vs O(n))
- ❌ `Repo.all(query)` without limit → always add `|> limit(N)`
- ❌ `fragment("col = '#{val}'")` → use `fragment("col = ?", ^val)`
- ❌ `Code.eval_string(user_input)` → use controlled execution

**ENFORCEMENT**:
- 15-minute maximum task duration (auto-split larger tasks)
- 3-layer preferred nesting structure
- Transitive fixing: fix shortcuts in touched code BEFORE completing primary task
- Pre-commit hooks, Quality Floor Guardian, Agent validation

**Doctrine**: [archer-supreme-anti-shortcut.doctrine.md](doctrine/archer-supreme-anti-shortcut.doctrine.md)

---

## 3NL (THREE-NESTED-LOOPS) UNIVERSAL ARCHITECTURE (MANDATORY ALL SESSIONS)

**Version**: 1.0.0 | **Authority**: COSMIC CLEARANCE | **Classification**: UNIVERSAL ENFORCEMENT
**Scope**: ALL AIAD components + ALL AI sessions | **Integration**: [Universal Instructions](../docs/reports/archive/UNIVERSAL_PROJECT_INSTRUCTIONS_3NL.md)

### 3NL Architecture Mandate

**EVERY AIAD COMPONENT AND AI SESSION MUST OPERATE ALL THREE LAYERS SIMULTANEOUSLY**

```yaml
3nl_architecture:
  L1_LOGIC_LAYER:
    description: "Formal verification, AIAD compliance, quality gates"
    components:
      - trinity_bridge_validation
      - formal_proof_systems
      - aiad_standard_compliance
      - quality_gates_enforcement
    enforcement_level: "MANDATORY"

  L2_NEURAL_LAYER:
    description: "AI coordination, mycelial network, agent orchestration"
    components:
      - agent_coordination
      - mycelial_network_propagation
      - consciousness_traits
      - evolution_cycles
    enforcement_level: "MANDATORY"

  L3_LINGUISTIC_LAYER:
    description: "Stack-based conversation, context management, protocols"
    components:
      - stack_based_conversation
      - frame_immutability
      - context_management
      - universal_llm_protocols
    enforcement_level: "MANDATORY"
```

### Cross-Layer Integration Protocol

**3NL FUSION REQUIREMENTS**:

```yaml
3nl_fusion_requirements:
  cross_layer_validation:
    L1_L2: "Formal proofs ↔ Agent decisions"
    L2_L3: "Agent outputs ↔ Communication"
    L1_L3: "Logic validation ↔ Stack operations"
    enforcement: "REAL_TIME_MANDATORY"

  doctrine_integration:
    nmnd_enforcement:
      L1: "Zero tolerance formal violations"
      L2: "Complete agent execution"
      L3: "Immutable frame discipline"

    nwb_enforcement:
      L1: "Permanent formal architecture"
      L2: "Irreversible neural evolution"
      L3: "Immutable conversation history"

  universal_compliance:
    all_sessions: "3NL architecture MANDATORY"
    all_agents: "Must operate across all layers"
    all_commands: "Cross-layer validation required"
    all_workflows: "3NL integration enforced"
```

### AIAD Component 3NL Requirements

**EVERY AIAD COMPONENT MUST SPECIFY 3NL INTEGRATION**:

```yaml
# Example: .aiad/agents/example.agent.md
3nl_compliance:
  version: "1.0.0"
  enforcement_level: "mandatory"

  L1_logic_integration:
    formal_verification: true
    quality_gates: "100/100"
    trinity_bridge: "enforced"

  L2_neural_integration:
    agent_coordination: true
    mycelial_propagation: true
    consciousness_awareness: true

  L3_linguistic_integration:
    stack_conversation: true
    frame_tracking: true
    protocol_compliance: "universal"

  cross_layer_fusion: "real_time"
  doctrine_compliance: "3NL+NMND+NWB"
```

### 3NL Validation Commands

```bash
# Universal 3NL validation
mix 3nl.validate --comprehensive    # Validate all layers integration
mix 3nl.status --cross-layer        # Show 3NL architecture status
mix 3nl.enforce --mandatory         # Enforce 3NL compliance

# Layer-specific validation
mix 3nl.logic --formal-verification # L1 logic layer validation
mix 3nl.neural --agent-coordination # L2 neural layer validation
mix 3nl.linguistic --stack-mode     # L3 linguistic layer validation

# Integration validation
mix 3nl.fusion --real-time          # Cross-layer integration check
mix 3nl.doctrine --nmnd-nwb         # Doctrine compliance verification
```

### Mandatory Pre-Session 3NL Initialization

**ALL AI SESSIONS MUST START WITH**:

```yaml
3nl_session_protocol:
  initialization:
    - "Initialize 3NL architecture (L1+L2+L3)"
    - "Load NMND+NWB doctrine enforcement"
    - "Verify cross-layer integration"
    - "Confirm universal compliance"

  validation:
    - "L1: Formal verification systems online"
    - "L2: Agent coordination network active"
    - "L3: Stack-based conversation enabled"
    - "Integration: All layers synchronized"

  enforcement:
    - "Session-level 3NL compliance monitoring"
    - "Real-time doctrine violation detection"
    - "Automatic rejection for non-compliance"
```

**Full Architecture**: [UNIVERSAL_PROJECT_INSTRUCTIONS_3NL.md](../docs/reports/archive/UNIVERSAL_PROJECT_INSTRUCTIONS_3NL.md)
**Session Integration**: MANDATORY for Claude, ChatGPT, Gemini, Local AI
**Bypass**: NONE | **Exceptions**: NONE | **Authority**: COSMIC CLEARANCE

---

## LLM INTERACTION ENFORCEMENT PROTOCOL (LIEP)

**Version**: 1.0.0 | **Authority**: COSMIC CLEARANCE | **Classification**: MANDATORY ENFORCEMENT
**Scope**: ALL AIAD components (agents, commands, pipelines, policies, adapters)

### AIAD Component Requirements
Every AIAD component MUST specify LIEP compliance requirements:

```yaml
liep_compliance:
  version: "1.0.0"
  enforcement_level: mandatory
  zero_ambiguity: required
  role_separation: explicit
  sequential_discipline: enforced
  structured_output: schema_validated
  formal_efficiency: no_shortcuts
```

### Core Enforcement Rules
1. **Zero Ambiguity**: All instructions explicit and verifiable (no "should probably", "might want to")
2. **Role Separation**: Clear LLM/human/system role boundaries with explicit handoffs
3. **Sequential Discipline**: Strict phase gates and completion criteria
4. **Structured Output**: Machine-parseable formatted responses with compliance verification
5. **Formal Efficiency**: Maximum efficiency through structure, NOT shortcuts

### Quality Gates Integration
LIEP compliance is enforced through quality gates as Domain 14:

```bash
mix quality.liep_compliance      # Validate LIEP compliance
mix quality.liep_enforce --fix   # Auto-fix LIEP violations
mix liep.validate                # Full platform validation
mix liep.report --format json    # Compliance reporting
```

### Mandatory Compliance Verification
**EVERY LLM RESPONSE** with AIAD components must include:

```markdown
## LIEP Compliance Verification
- [ ] Zero ambiguity requirement: [VERIFICATION_METHOD]
- [ ] Role separation maintained: [HANDOFF_DOCUMENTATION]
- [ ] Sequential discipline followed: [PHASE_GATE_LOG]
- [ ] Structured output provided: [SCHEMA_VALIDATION]

**LIEP Compliance**: ✅ VERIFIED | **Protocol Version**: 1.0.0
```

### Pre-commit Integration
```yaml
# .githooks/pre-commit phase
liep_validation:
  phase: 12
  command: mix liep.validate
  blocking: true
  description: "LIEP Protocol Compliance Validation"
```

**Full Protocol**: [protocols/llm-interaction-enforcement-protocol.md](protocols/llm-interaction-enforcement-protocol.md)
**Bypass**: NONE | **Exceptions**: NONE | **Authority**: COSMIC CLEARANCE

---

## COMPREHENSIVE ELIXIR DEVELOPMENT STANDARDS v2.0.0

**NEW ENFORCEMENT (2026-03-01)** | **Authority**: ABSOLUTE SUPREME

**Every new Elixir file** must comply with ALL requirements:

| Requirement | Enforcement |
|-------------|-------------|
| **Complete Implementation** | No stubs, mocks, or placeholders in lib/ |
| **Full Documentation** | @moduledoc + @doc for all public functions |
| **Working Doctests** | Real examples that pass `mix test --only doctests` |
| **Type Specifications** | @spec for all public functions |
| **Benchmark Coverage** | Performance-critical functions benchmarked |
| **Directory READMEs** | Every lib/ directory has README.md |

**Policy**: [elixir-best-practices.policy.md](policies/elixir-best-practices.policy.md)
**Validation**: Pre-commit hooks, CI/CD gates, Quality Floor Guardian
**Tools**: `scripts/validate-benchmarks.sh`, `mix docs.coverage`, `mix dialyzer`

---

## 🧠 STACK-BASED CONVERSATION MODE (AIAD CORE CAPABILITY)

**ALL AIAD-COMPLIANT TOOLS MUST SUPPORT STACK-BASED CONVERSATION MODE**

### Universal Stack Mode Integration

**MANDATORY AIAD CAPABILITY - ABSOLUTE ENFORCEMENT**

Every AIAD-compliant AI tool MUST implement stack-based conversation mode:

```yaml
# .aiad/agents/example.agent.md
capabilities:
  stack_mode:
    enabled: true
    frame_tracking: mandatory
    control_commands: ["stack", "frame", "pop", "fork", "checkpoint", "goto"]
    enforcement_level: "blocking"
    fail_policy: "loud"
```

| Integration Point | Requirement | Implementation | Authority |
|------------------|-------------|---------------|-----------|
| **Frame Creation** | Every interaction = immutable frame | ID + summaries + decisions + assumptions | MANDATORY |
| **Stack Control** | Support all /stack commands | Process BEFORE normal replies | MANDATORY |
| **State Isolation** | Active context = current stack only | No cross-frame knowledge bleeding | BLOCKING |
| **Fail-Loud Policy** | Ambiguity → stop and explain | Clear error messages and recovery | MANDATORY |

### AIAD Stack Mode Specification

```yaml
aiad_stack_mode:
  version: "1.0.0"
  classification: "P0_ABSOLUTE"
  authority: "COSMIC_CLEARANCE"

  frame_structure:
    frame_id: "incremental_integer"
    user_intent: "1-2_line_summary"
    assistant_output: "1-3_line_summary"
    assumptions: "key_assumptions_introduced"
    decisions: "decisions_or_conclusions"

  control_commands:
    stack: "display_all_frames_with_summaries"
    frame: "show_full_details_of_frame_n"
    pop: "remove_last_n_frames_revert_state"
    fork: "branch_from_frame_n_discard_subsequent"
    checkpoint: "mark_current_frame_with_name"
    goto: "restore_to_named_checkpoint"

  enforcement_rules:
    frame_immutability: true
    stack_only_context: true
    no_cross_branch_merging: true
    explicit_state_dependencies: true
    reconstruction_limits: true
```

### Primary Goals

**AIAD Stack Mode optimizes for**:
- 🎯 **Epistemic Clarity**: Transparent reasoning progression
- 🔄 **Backtracking**: Return to any previous conversation state
- 🌳 **Alternative Paths**: Explore different reasoning branches
- 📊 **Decision Auditability**: Complete trace of all decisions
- 🧠 **Non-Linear Thinking**: Graph-based rather than stream-based conversation

## 🧬 MANDATORY AUTONOMOUS EVOLUTION

**EVERY LLM SESSION MUST TRIGGER PLATFORM IMPROVEMENT**

### Universal Autoheal + Autoevolve Integration

**NO EXCEPTIONS - NO BYPASS FLAGS - ABSOLUTE ENFORCEMENT**

| Trigger Point | Action | Implementation | Authority |
|---------------|--------|---------------|-----------|
| **Session Start** | Auto-heal scan + baseline | `mix autoheal.baseline` | MANDATORY |
| **Pre-Command** | Quality gate check | `mix quality.gates.check` | BLOCKING |
| **Post-Command** | Evolution trigger | `mix autoevolve.cycle` | AUTOMATIC |
| **Session End** | Healing + Evolution report | `mix autoheal + autoevolve` | MANDATORY |

### LLM-Agnostic Protocol

**ALL LLMs (Claude, ChatGPT, Gemini, etc.) MUST:**

1. **Auto-trigger on startup**: Load platform state, run health check, set baseline
2. **Monitor during work**: Track quality metrics, detect improvement opportunities
3. **Auto-evolve on changes**: Every code change triggers autonomous improvement cycle
4. **Mandatory session completion**: Cannot end without autoheal + autoevolve execution

### Implementation Hooks

```yaml
# .aiad/hooks/mandatory-evolution.hook.yaml
hooks:
  session_start:
    - action: autoheal.baseline
      blocking: true
    - action: autoevolve.status
      blocking: false

  pre_command:
    - action: quality.gates.check
      blocking: true

  post_command:
    - action: autoevolve.opportunity_scan
      blocking: false
    - action: autoheal.monitor
      blocking: false

  session_end:
    - action: autoheal.cycle
      blocking: true
    - action: autoevolve.mega_cycle
      blocking: true
```

### Enforcement Commands

| Command | Purpose | Usage |
|---------|---------|-------|
| `/autoheal` | Autonomous healing cycle | Automatic trigger |
| `/autoevolve` | Evolution + mycelial propagation | Automatic trigger |
| `/mega-evolve` | Full unified improvement | Session completion |
| `/orchestrate evolve + heal` | Combined orchestration | Universal trigger |

**Documentation**: [AutoHeal Integration](guides/AUTOHEAL-MANDATORY-INTEGRATION.md) | [AutoEvolve Protocol](protocols/AUTOEVOLVE-UNIVERSAL-PROTOCOL.md)

---

## What is AIAD?

**AIAD** (AI-Assisted Development) is a **vendor-neutral, polyglot standard** for defining AI agent behaviors, commands, and workflows in a machine-readable format that **includes mandatory autonomous improvement cycles**.

It enables:
- ✅ **One manifest, many tools** - Works with Claude Code, Zed, Aide, etc.
- ✅ **Non-intrusive integration** - No modification of host tool configs
- ✅ **Deterministic builds** - Same input → same output
- ✅ **Human & machine readable** - Markdown with embedded specs
- ✅ **Mandatory evolution** - Every session improves the platform
- ✅ **Autonomous healing** - Self-repairing infrastructure
- ✅ **Stack-based conversation** - Frame-based epistemic architecture
- ✅ **Non-linear reasoning** - Graph-based conversation exploration

---

## 📦 Quick Links

| Document | Description |
|----------|-------------|
| **[QUICKSTART.md](QUICKSTART.md)** | Get started in 5 minutes |
| **[SPEC.md](SPEC.md)** | Complete technical specification |
| **[docs/INDEXER-USAGE.md](docs/INDEXER-USAGE.md)** | Indexer usage guide |
| **[docs/TESTING.md](docs/TESTING.md)** | Testing guide |
| **[guides/HOLY-TRINITY-INTEGRATION-GUIDE.md](guides/HOLY-TRINITY-INTEGRATION-GUIDE.md)** | Holy Trinity formal verification |
| **[schemas/](schemas/)** | JSON Schema definitions |
| **[examples/](examples/)** | Reference manifests |

---

## 🏗️ Architecture

```
.aiad/
├── manifest.toml            # Project configuration
├── schemas/                 # JSON Schema validation
├── agents/                  # AI agent specifications (289 agents)
│   ├── gardener-supreme.agent.md    # Garden orchestrator (NEW)
│   ├── garden-explorer.agent.md     # Deep exploration (NEW)
│   ├── garden-extractor.agent.md    # Code extraction (NEW)
│   ├── garden-analyzer.agent.md     # Pattern analysis (NEW)
│   ├── consolidation-architect-v2.agent.md
│   └── ...
├── commands/                # Slash command definitions (144 commands)
│   ├── gardener.cmd.md      # Garden orchestration (NEW)
│   ├── garden-*.cmd.md      # Garden operations (NEW)
│   ├── evolve.cmd.md
│   └── ...
├── workflows/               # Multi-step workflows (24 workflows)
│   ├── garden-cultivation.workflow.md   # Full cultivation (NEW)
│   ├── garden-extraction.workflow.md    # Code extraction (NEW)
│   ├── garden-inspiration.workflow.md   # Pattern discovery (NEW)
│   └── ...
├── pipelines/               # Multi-step pipelines (37 pipelines)
│   └── estimation.pipe.md
├── knowledge/               # Knowledge bases
│   ├── garden-knowledge-base.kb.md  # Garden KB (NEW)
│   └── ...
├── patterns/                # Transformation pattern libraries
│   ├── garden-patterns.library.md   # 55+ patterns (NEW)
│   ├── unsafe-map-access-transformations.md
│   └── map-access-safety.md
├── fragments/               # Reusable prompt fragments
│   ├── garden-repos.frag.md           # 22 repos catalog (NEW)
│   ├── garden-search-patterns.frag.md # Search patterns (NEW)
│   ├── garden-extractable-components.frag.md # Components (NEW)
│   └── ...
├── prompts/                 # Prompt templates
│   ├── garden-inspire.prompt.md     # Inspiration (NEW)
│   ├── garden-compare.prompt.md     # Comparison (NEW)
│   └── ...
├── coordination/            # Squad coordination protocols
│   └── parallel-squad-deployment.md
├── quality/                 # QDP enforcement framework
│   └── qpd-enforcement.md
├── policies/                # Quality & security policies
│   ├── quality.md
│   └── security.md
├── adapters/                # Tool integration configs
│   ├── claude.yaml
│   ├── zed.yaml
│   └── aide.yaml
├── guides/                  # Integration guides
│   ├── HOLY-TRINITY-INTEGRATION-GUIDE.md  # Formal verification (NEW)
│   └── GARDEN-MASTER-INTEGRATION-GUIDE.md
└── bootstrap/               # Startup specifications
    ├── hooks.md
    └── checks.md
```

---

## 🔱 Holy Trinity (Formal Verification)

**Status**: Production Ready | **14th Quality Domain**

The AIAD Holy Trinity is a three-pillar formal verification framework ensuring mathematical correctness across all AIAD entities.

### Components

| Pillar | Technology | Purpose | Level |
|--------|------------|---------|-------|
| **Lean4** | Theorem Prover | Formal proofs | Critical |
| **Prolog** | Logic Engine | Inference rules | High |
| **KuzuDB** | Graph Database | Structural validation | Medium |
| **Monte Carlo** | Property Testing | Edge case verification | Basic |

### Quick Commands

```bash
# Check system status
mix trinity.status

# Generate verification infrastructure
mix trinity.generate Agent my-agent

# Validate compliance
mix trinity.validate --strict

# Quality domain check
mix quality.trinity
```

### Verification Levels

- **Critical**: `formal-*`, `supreme-*`, `epistemic-*` → Full Trinity (Lean4 + Prolog + KuzuDB + Monte Carlo)
- **High**: `*-commander`, `*-coordinator` → Prolog + KuzuDB + Monte Carlo
- **Medium**: `*-specialist` → KuzuDB + Monte Carlo
- **Basic**: All others → Monte Carlo only

**Documentation**: [HOLY-TRINITY-INTEGRATION-GUIDE.md](guides/HOLY-TRINITY-INTEGRATION-GUIDE.md)

---

## 🚀 Quick Start

### 1. Create manifest

```toml
# .aiad/manifest.toml
[project]
name = "My Project"
version = "0.1.0"

[autoload]
enabled = true

write_back = false
```

### 2. Create an agent

```markdown
# .aiad/agents/hello.agent.md

# Hello Agent

\`\`\`agent-spec yaml
id: "hello.v1"
version: "1.0.0"
roles: ["greeting"]
\`\`\`
```

### 3. Create a command

```markdown
# .aiad/commands/hello.cmd.md

# /hello Command

\`\`\`command-spec yaml
id: "hello"
name: "/hello"
agent: "hello.v1"
\`\`\`
```

### 4. Use in AI assistant

```bash
/hello
```

Your AI assistant will automatically load `.aiad/` and recognize the command!

---

## 📚 Core Concepts

### Manifest

**Single source of truth** for project configuration.

```toml
[project]
name = "Project Name"
version = "1.0.0"

[autoload]
enabled = true
priority = ["aiad", "claude", "agents"]

[adapters]
enabled = ["claude", "zed", "aide"]
```

### Agents

**AI behavior specifications** in human-readable markdown with machine-readable specs.

```yaml
id: "estimator.v1"
version: "1.0.0"
roles: ["estimation", "planning"]
inputs: ["backlog/**/*.md"]
outputs: ["reports/estimate/**/*.md"]
```

### Commands

**Slash command definitions** that trigger agents.

```yaml
id: "estimate"
name: "/estimate"
agent: "estimator.v1"
parameters:
  - name: "backlog_path"
    type: "string"
    required: true
```

### Pipelines

**Multi-step workflows** for complex operations.

```yaml
steps:
  - id: "parse"
    action: "Parse backlog"
  - id: "analyze"
    action: "Analyze complexity"
    condition: "parse.success"
```

---

## 🔧 Tool Integration

### Claude Code

Automatically detects `.aiad/` on startup:
1. Loads `manifest.toml`
2. Indexes agents/commands/pipelines
3. Exports to `.claude/aiad-index.json`
4. Makes commands available

### Zed

Integrates via `.zed/aiad-index.json`:
1. Read AIAD specs
2. Integrate into Zed Assistant
3. Available in command palette

### Aide

Integrates via `.aide/aiad-index.json`:
1. Load agent definitions
2. Map to Aide workflows
3. Enable AIAD commands

---

## 📊 Status

### Current Phase: Living Evolution Methodology (W10 Complete) ✅

- ✅ **W1-W9**: Foundation Complete (see archive)
  - Full spec, schemas, indexer, loader, bootstrap, adapters, bridge, doctor, sync
  - **Total**: ~15,000+ LOC implementation

- ✅ **W10**: Living Evolution Methodology (COMPLETE - 2025-11-29)
  - ✅ W10.1: Cosmic Cascade integration (9.4x efficiency proven)
  - ✅ W10.2: Parallel squad coordination framework (4x throughput)
  - ✅ W10.3: QDP-based quality enforcement (unified measurement)
  - ✅ W10.4: UnsafeMapAccess transformation patterns (48% automation)
  - ✅ W10.5: Session learning integration (propagation workflow)
  - ✅ W10.6: Consolidation Architect V2 (exponential efficiency)
  - **Total**: ~5,000 LOC new documentation + patterns
  - **Achievement**: 762 violations eliminated, 1,524 QDP reduced, zero regressions
  - **Efficiency**: 9.4x vs baseline (381 QDP/hour)

- ✅ **Orchestrator Production Integration** (COMPLETE - 2025-11-26)
  - ✅ Production-certified 23,376 LOC orchestration system
  - ✅ Event sourcing with complete audit trail
  - ✅ Deterministic execution (same input → same output)
  - ✅ IR.Engine + PVM executor integration
  - ✅ 4/4 integration tests passing with REAL components
  - **Total**: 11,010 LOC implementation + 7,547 LOC tests + 4,819 LOC docs

- ✅ **Language-Specific Best Practices** (COMPLETE - 2025-11-11)
  - ✅ Polyglot quality enforcement across 5 languages
  - **Total**: 8 documentation files, 2 automation scripts

### Next Phases ⏳

- ⏳ **W11**: Production deployment (CI/CD, monitoring, dashboards)
- ⏳ **W12**: Advanced automation (auto-transformation engine)
- ⏳ **W13**: Cross-platform sync (multi-editor real-time coordination)

### Usage

```bash
# Index all entities
./.aiad/bin/aiad index

# Output:
✓ Indexed 2 agent(s)
✓ Indexed 2 command(s)
✓ Indexed 1 pipeline(s)
Duration: 32ms

# Run health check (W8)
./.aiad/bin/aiad-doctor

# Output:
=== AIAD Health Check ===
✅ Overall Status: HEALTHY
Duration: 75ms

Summary:
  Total Checks: 5
  ✓ Healthy: 5

Check Results:
✓ Bridge: Bridge integration working
✓ Manifest: Manifest valid
✓ Entities: All entities valid
✓ Structure: All required directories present
✓ Performance: Performance metrics (excellent)

# Language-specific quality enforcement (NEW)
./.aiad/tools/lint-all.sh                # Lint all languages
./.aiad/tools/lint-all.sh --language=elixir  # Lint specific language
./.aiad/tools/check-best-practices.sh elixir  # Check Elixir best practices
```

---

## 🧪 Examples

### Estimation Workflow

**Agent**: Analyze backlog and estimate work
**Command**: `/estimate backlog/`
**Pipeline**: Parse → Analyze → Calculate → Report

**Usage**:
```bash
/estimate backlog/sprint-1.md --detailed
```

**Output**:
- `reports/estimate/summary.md`
- `reports/estimate/breakdown.md`
- `reports/estimate/risks.md`
- `reports/estimate/summary.json`

### Planning Workflow

**Agent**: Create project roadmap
**Command**: `/plan reports/estimate/`
**Pipeline**: Load estimates → Build dependencies → Generate roadmap

**Usage**:
```bash
/plan reports/estimate/ --graph
```

**Output**:
- `plans/roadmap.md`
- `plans/dependencies.mermaid`
- `plans/critical-path.md`

---

## 🛡️ Security

### Read-Only by Default

All AIAD operations are **read-only** unless explicitly enabled:

```toml
write_back = false  # Default
```

### No Code Execution

AIAD **does not execute code**. It only:
- Parses metadata
- Validates schemas
- Generates indexes

### Path Restrictions

- All paths must be within project
- No absolute paths
- No symlinks outside project

---

## 🚨 MANDATORY REQUIREMENTS (P0 - ABSOLUTE)

### Progressive Quality Debt Elimination (ENFORCED)

**ALL AIAD operations MUST eliminate quality debt using progressive scaling**

Every AI agent session must:
1. ✅ **Scan** for TODOs and static analysis violations
2. ✅ **Calculate** total Quality Debt Points (QDP)
3. ✅ **Apply** adaptive scaling quota based on total QDP
4. ✅ **Eliminate** required debt items before task completion
5. ✅ **Verify** all quality gates pass
6. ✅ **Document** elimination in project logs

**Quota Rules**:
- **>500 QDP**: Eliminate 30 QDP per session (Crisis Phase)
- **300-500 QDP**: Eliminate 20 QDP per session (Aggressive Phase)
- **150-300 QDP**: Eliminate 15 QDP per session (Accelerated Phase)
- **75-150 QDP**: Eliminate 10 QDP per session (Standard Phase)
- **<75 QDP**: Eliminate ALL remaining (Final Push Phase)

### Regression Test Enforcement (ENFORCED)

**ALL bug fixes MUST include comprehensive regression tests**

Before fixing any issue:
1. ✅ **Create failing test** reproducing the issue
2. ✅ **Implement comprehensive coverage**
3. ✅ **Add to CI/CD pipeline**
4. ✅ **Verify prevention of future regressions**

**See**: [Quality Policy](policies/quality.md) for complete requirements

---

## 📖 Documentation

| Document | Description |
|----------|-------------|
| [QUICKSTART.md](QUICKSTART.md) | 5-minute setup guide |
| [SPEC.md](SPEC.md) | Complete technical specification |
| [agents/README.md](agents/README.md) | Agent creation guide |
| [commands/README.md](commands/README.md) | Command definition guide |
| [pipelines/README.md](pipelines/README.md) | Pipeline authoring guide |
| [policies/quality.md](policies/quality.md) | Quality standards |
| [policies/security.md](policies/security.md) | Security requirements |
| [policies/elixir-best-practices.policy.md](policies/elixir-best-practices.policy.md) | **NEW v2.0.0**: Comprehensive Elixir development standards |
| [bootstrap/hooks.md](bootstrap/hooks.md) | Startup sequence |
| [bootstrap/checks.md](bootstrap/checks.md) | Preflight checks |

---

## 🤝 Contributing

AIAD is designed to be **community-driven** and **vendor-neutral**.

### Add Your Agent

1. Create `.agent.md` file in `agents/`
2. Include machine-readable `agent-spec` block
3. Document usage and examples
4. Run indexer to update registry

### Add Your Command

1. Create `.cmd.md` file in `commands/`
2. Include `command-spec` block
3. Reference an agent
4. Test with AI assistant

---

## 📜 License

AIAD standard is **open** and **vendor-neutral**.

Individual implementations may have their own licenses.

---

## 🔗 Links

- **GitHub**: https://github.com/aiad-dev
- **Docs**: https://aiad.dev/docs
- **Discord**: https://discord.gg/aiad
- **Spec**: [SPEC.md](SPEC.md)

---

## 📞 Support

- **Issues**: https://github.com/aiad-dev/aiad/issues
- **Email**: support@aiad.dev
- **Chat**: Discord #help

---

---

## Living Evolution Methodology

### Overview

AIAD now implements the **Living Evolution Methodology** - a proven approach achieving **9.4x efficiency** through systematic automation, parallel coordination, and session learning propagation.

### Key Components

```yaml
living_evolution_components:
  parallel_squad_coordination:
    description: "4-squad deployment for 4x throughput"
    squads: ["ALPHA", "BRAVO", "CHARLIE", "DELTA"]
    protocol: ".aiad/coordination/parallel-squad-deployment.md"

  qpd_enforcement:
    description: "Quality Debt Points measurement and elimination"
    framework: ".aiad/quality/qpd-enforcement.md"
    adaptive_scaling: true

  pattern_libraries:
    description: "Validated transformation patterns"
    libraries:
      - ".aiad/patterns/unsafe-map-access-transformations.md"
      - ".aiad/patterns/map-access-safety.md"

  session_learning:
    description: "Capture and propagate session learnings"
    workflow: "Phase 1: Capture > Phase 2: Analyze > Phase 3: Propagate > Phase 4: Validate"

  consolidation_v2:
    description: "Elite consolidation with proven 9.4x efficiency"
    agent: ".aiad/agents/consolidation-architect-v2.agent.md"
```

### Usage

```bash
# Full cosmic cascade evolution
/evolve --methodology cosmic-cascade --parallel-squads --efficiency-target 9.4

# Living evolution with session learning
/evolve --mode full --session-learning --qpd-tracking

# Analyze QDP status
/evolve --mode analyze --qpd-tracking --scope credo
```

### Proven Results

| Metric | Achievement |
|--------|-------------|
| Violations Eliminated | 762 (53.4% reduction) |
| QDP Reduced | 1,524 points |
| Efficiency Multiplier | 9.4x vs baseline |
| QDP/Hour | 381 |
| Automation Rate | 48% |
| Regressions | 0 |

---

## Architecture Visualizations (2026-03-11)

**Location**: `.claude/graphs/` | **Guide**: [Graphs README](../claude/graphs/README.md)

| Graph | Description |
|-------|-------------|
| **[AIAD-Claude Architecture](../.claude/graphs/aiad-claude-architecture.mmd)** | Core architecture overview of `.aiad/` and `.claude/` infrastructure |
| **[AIAD-Claude Complete](../.claude/graphs/aiad-claude-complete-architecture.mmd)** | Comprehensive 130+ component, 50+ relationship architecture diagram |

**Covers**: Registry Core, 282 Agents, 138 Commands, Quality System, Logic Engine, Doctrine, Meta-Evolution, Modular Modules, 200+ Skills, Knowledge Management, Intelligence Operations, Workflow Orchestration, Specialized Systems

---

**Built with precision. Designed for portability. Proven with 9.4x efficiency.**

*Last Updated: 2026-03-11*
*Version: 3.4.0*
*Status: Production Ready (Living Evolution Methodology)*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
