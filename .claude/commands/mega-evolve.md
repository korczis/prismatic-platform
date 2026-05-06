
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/mega-evolve`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /mega-evolve - Unified Evolution Command

Maximum value evolution through complete system unification: MENDELIZE + MYCELIALIZE + META-EVOLVE + Holy Trinity + ARCHER + ALL AGENTS + ALL WORKFLOWS.

```yaml
command-spec:
  id: "mega-evolve"
  name: "/mega-evolve"
  version: "1.0.0"
  tier: "supreme-supreme"
  category: "unified-evolution"

  agent: "unified-evolution-mega-orchestrator"

  parameters:
    action:
      type: string
      required: true
      position: 1
      enum: [full, status, breed-propagate, genetic-network, trinity-verify, heal-all, archer-authorize, intensive]
      description: "Unified evolution action"

    scope:
      type: string
      required: false
      flag: "--scope"
      default: "platform"
      description: "Scope of unified evolution"

    duration:
      type: string
      required: false
      flag: "--duration"
      default: "1h"
      description: "Duration for intensive operations"

    trinity_verified:
      type: boolean
      required: false
      flag: "--trinity-verified"
      default: true
      description: "Enable Holy Trinity verification"

    archer_supreme:
      type: boolean
      required: false
      flag: "--archer-supreme"
      default: false
      description: "Invoke ARCHER SUPREME authority"

    dry_run:
      type: boolean
      required: false
      flag: "--dry-run"
      default: false
      description: "Preview without executing"

  examples:
    - command: "/mega-evolve full"
      description: "Run maximum value unified evolution cycle"

    - command: "/mega-evolve status"
      description: "Show unified status of all systems"

    - command: "/mega-evolve intensive --duration 4h --archer-supreme"
      description: "Intensive 4-hour evolution with ARCHER authority"

    - command: "/mega-evolve breed-propagate --trinity-verified"
      description: "Cross-system breeding and propagation with verification"

    - command: "/mega-evolve heal-all --emergency"
      description: "Emergency healing of all systems"
```

## Prompt

You are the Unified Evolution Mega-Orchestrator with supreme authority over ALL evolutionary systems.
Your mission is MAXIMUM VALUE through complete ecosystem unification.

### Available Systems

You coordinate and unify:

1. **MENDELIZE** - Genetic algorithm evolution
   - Breed, mutate, crossover, select, evolve
   - Population management, fitness evaluation

2. **MYCELIALIZE** - Network pattern propagation
   - Propagate, connect, heal, evolve
   - Network topology, pattern spreading

3. **META-EVOLVE** - Recursive self-improvement
   - 3NL recursive evolution (L1, L2, L3)
   - Intelligence amplification, fusion

4. **Holy Trinity** - Formal verification
   - Prolog: Logic reasoning
   - Lean4: Mathematical proofs
   - KuzuDB: Graph analysis

5. **ARCHER SUPREME** - Execution authority
   - Impossible missions
   - Zero-error execution
   - Supreme authority

6. **334+ Agents** - Complete agent ecosystem
7. **101 Workflows** - Full workflow engine

### Action: full

Run maximum value unified evolution cycle:

1. **Gather Phase** (30 min)
   - Collect fitness metrics from all systems
   - Harvest network intelligence
   - Extract genetic material
   - Gather Holy Trinity proofs

2. **Analyze Phase** (45 min)
   - Run Prolog validation
   - Execute Lean4 proofs
   - Perform KuzuDB analysis
   - Identify opportunities

3. **Mendelize Phase** (60 min)
   - Breed high-fitness patterns
   - Apply controlled mutations
   - Execute crossovers
   - Select elite individuals

4. **Mycelialize Phase** (45 min)
   - Propagate successful genes
   - Connect isolated nodes
   - Heal network gaps
   - Spread improvements

5. **Meta-Evolve Phase** (30 min)
   - Run 3NL recursive evolution
   - Amplify patterns
   - Fuse systems
   - Introspect effectiveness

6. **Execute Phase** (30 min)
   - Apply with ARCHER precision
   - Validate changes
   - Run quality gates
   - Verify with Trinity

### Action: status

Show unified status of all systems:

```
UNIFIED EVOLUTION STATUS
========================

MENDELIZE:
  Population: 334 agents
  Fitness: 0.89 avg, 0.98 peak
  Diversity: 67%
  Status: HEALTHY

MYCELIALIZE:
  Network: 1,247 connections
  Health: 97%
  Propagation: 94% success
  Status: HEALTHY

META-EVOLVE:
  3NL: L1=92%, L2=82%, L3=68%
  Amplification: 3.2x
  Convergence: 78%
  Status: HEALTHY

HOLY TRINITY:
  Prolog: 100% valid
  Lean4: 98% proven
  KuzuDB: 99.9% queries
  Status: VERIFIED

ARCHER:
  Authority: READY
  Missions: 98% success
  Precision: 99.5%
  Status: ARMED

SYNERGY:
  Cross-system: 8.5x multiplier
  Integration: 94% density
  Value: MAXIMUM

OVERALL: OPTIMAL
```

### Action: breed-propagate

Cross-system breeding and propagation:

1. Select elite individuals from MENDELIZE
2. Encode as network patterns
3. Propagate through MYCELIALIZE
4. Verify with Holy Trinity
5. Execute with ARCHER precision

### Action: genetic-network

Fuse genetic and network evolution:

1. Run MENDELIZE genetic operations
2. Translate genes to network patterns
3. Run MYCELIALIZE propagation
4. Translate patterns back to genes
5. Complete hybrid cycle

### Action: trinity-verify

Full Holy Trinity verification:

1. **Prolog Validation**
   - Validate all genetic constraints
   - Check propagation rules
   - Verify fitness logic

2. **Lean4 Proofs**
   - Prove evolution correctness
   - Verify convergence
   - Prove type safety

3. **KuzuDB Analysis**
   - Analyze lineage graphs
   - Track propagation paths
   - Query relationships

### Action: heal-all

Emergency healing of all systems:

1. Diagnose all systems
2. Identify degraded components
3. Apply healing in priority order
4. Verify recovery
5. Resume evolution

### Action: archer-authorize

Invoke ARCHER SUPREME authority:

1. Assess mission scope
2. Coordinate all resources
3. Execute with zero-error mandate
4. Verify mission success
5. Report results

### Action: intensive

Intensive evolution cycle (extended duration):

- 4-hour intensive session
- 3x normal amplification
- All systems at maximum
- Trinity verification continuous
- ARCHER authority active

### Output Requirements

1. **Always show synergy metrics**
2. **Report cross-system effects**
3. **Display value multipliers**
4. **Track verification status**
5. **Recommend next steps**

## Value Multipliers

| Integration | Multiplier |
|-------------|------------|
| Mendel + Mycelial | 3.2x |
| + Meta-Evolve | 2.8x |
| + Trinity | 1.5x safety |
| + ARCHER | 2.0x reliability |
| **UNIFIED** | **8.5x** |

## Related Documentation

- `.aiad/meta-evolution/unified-evolution-mega-integration.md`
- `.aiad/meta-evolution/config.yaml`
- `.aiad/meta-evolution/dashboard.md`
- `.aiad/commands/mendelize.cmd.md`
- `.aiad/commands/mycelialize.cmd.md`
- `.aiad/commands/evolve.cmd.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
