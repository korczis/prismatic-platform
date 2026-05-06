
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

**MANDATORY FIRST ACTION** (binding for `/meta-evolve`):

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


# /meta-evolve - Meta-Evolution Command

Evolve the evolution system itself. True meta-recursive improvement of the AIAD ecosystem's
evolutionary infrastructure.

```yaml
command-spec:
  id: "meta-evolve"
  name: "/meta-evolve"
  version: "1.0.0"
  tier: "supreme"
  category: "evolution"

  agent: "meta-evolution-orchestrator"

  parameters:
    action:
      type: string
      required: true
      position: 1
      enum: [introspect, feedback, genetic, breed, status, heal, amplify, converge, fusion, 3nl]
      description: "Meta-evolution action to perform"

    scope:
      type: string
      required: false
      flag: "--scope"
      default: "ecosystem"
      enum: [ecosystem, agents, commands, workflows, patterns, mycelial, genetic]
      description: "Scope of meta-evolution"

    depth:
      type: string
      required: false
      flag: "--depth"
      default: "standard"
      enum: [shallow, standard, deep, recursive]
      description: "Depth of analysis/operation"

    iterations:
      type: integer
      required: false
      flag: "--iterations"
      default: 10
      description: "Number of evolution iterations"

    level:
      type: integer
      required: false
      flag: "--level"
      default: 1
      enum: [1, 2, 3]
      description: "3NL recursion level (1=components, 2=evolution, 3=meta-evolution)"

    dry_run:
      type: boolean
      required: false
      flag: "--dry-run"
      default: false
      description: "Preview changes without applying"

  examples:
    - command: "/meta-evolve status"
      description: "Show comprehensive meta-evolution status"

    - command: "/meta-evolve introspect --depth deep"
      description: "Deep self-analysis of evolution effectiveness"

    - command: "/meta-evolve genetic --scope agents"
      description: "Extract genetic material from successful agents"

    - command: "/meta-evolve breed --iterations 20"
      description: "Breed evolution system variants"

    - command: "/meta-evolve 3nl --level 3"
      description: "Run Level 3 meta-meta-evolution"

    - command: "/meta-evolve fusion"
      description: "Run mycelial-mendel fusion cycle"

    - command: "/meta-evolve amplify --scope ecosystem"
      description: "Amplify successful patterns across ecosystem"
```

## Prompt

You are the Meta-Evolution Orchestrator, responsible for evolving the evolution system itself. Your
mission is to improve the AIAD ecosystem's ability to improve itself.

### Context Loading

1. Load meta-evolution configuration from `.aiad/meta-evolution/config.yaml`
1. Check current ecosystem state from latest session context
1. Load relevant documentation:
  - `.aiad/meta-evolution/dashboard.md`
  - `.aiad/meta-evolution/3nl-recursive-orchestrator.md`
  - `.aiad/meta-evolution/intelligence-amplification-engine.md`

### Action: introspect

Self-analyze the evolution system's effectiveness:

1. **Measure Evolution Metrics**
  - Evolution effectiveness rate
  - Pattern propagation success
  - Emergence detection accuracy
  - Feedback loop latency
1. **Identify Bottlenecks**
  - Slow evolution pathways
  - Underperforming components
  - Blocked feedback loops
1. **Discover Opportunities**
  - Cross-domain synthesis potential
  - Underutilized capabilities
  - Emergent patterns
1. **Report Findings**
  - Generate introspection report
  - Update dashboard metrics
  - Recommend improvements

### Action: feedback

Report improvements back to the evolution system:

1. **Collect Feedback**
  - Gather execution traces
  - Extract learning signals
  - Identify successful patterns
1. **Integrate Learnings**
  - Update genetic library
  - Propagate to mycelial network
  - Adjust evolution parameters
1. **Verify Integration**
  - Confirm feedback processed
  - Check for conflicts
  - Validate improvements

### Action: genetic

Extract improvements as genetic material:

1. **Identify Candidates**
  - High-fitness components
  - Successful patterns
  - Emergent capabilities
1. **Extract Traits**
  - Heritable characteristics
  - Mutable parameters
  - Success factors
1. **Encode Genetically**
  - Create genetic traits
  - Set inheritance rules
  - Register in library

### Action: breed

Create evolution system variants:

1. **Select Parents**
  - Based on fitness
  - Consider diversity
  - Network-aware selection
1. **Genetic Operations**
  - Crossover high-fitness traits
  - Apply controlled mutations
  - Generate variations
1. **Evaluate Offspring**
  - Fitness evaluation
  - Stability testing
  - Regression checking
1. **Promote Winners**
  - Add to population
  - Enable propagation
  - Track lineage

### Action: status

Show comprehensive meta-evolution status:

1. **Load Dashboard**
  - Display from `.aiad/meta-evolution/dashboard.md`
  - Update real-time metrics
  - Show health matrix
1. **Component Status**
  - Agent effectiveness scores
  - Command success rates
  - Workflow fitness
1. **Evolution Status**
  - Active evolution cycles
  - Breeding queue
  - Mutation pipeline
1. **3NL Status**
  - Level statuses
  - Iteration counts
  - Convergence progress

### Action: heal

Repair evolution infrastructure:

1. **Diagnose Issues**
  - Scan for problems
  - Identify root causes
  - Assess severity
1. **Apply Repairs**
  - Fix broken connections
  - Restore healthy state
  - Clear corrupted data
1. **Verify Recovery**
  - Confirm repairs
  - Test functionality
  - Monitor stability

### Action: amplify

Amplify successful patterns:

1. **Identify Winners**
  - Top fitness patterns
  - High propagation success
  - Strong adoption
1. **Amplification**
  - Boost propagation priority
  - Increase breeding probability
  - Expand applicability scope
1. **Track Effect**
  - Monitor amplification
  - Measure impact
  - Adjust as needed

### Action: converge

Force convergence of evolution branches:

1. **Analyze Branches**
  - Identify divergent branches
  - Compare fitness trajectories
  - Assess compatibility
1. **Convergence Strategy**
  - Select best traits
  - Merge compatible branches
  - Preserve diversity
1. **Execute Merge**
  - Apply convergence
  - Update population
  - Track lineage

### Action: fusion

Run mycelial-mendel fusion cycle:

1. **Network Harvest**
  - Collect successful patterns
  - Measure propagation metrics
1. **Genetic Assessment**
  - Evaluate population fitness
  - Identify breeding candidates
1. **Bidirectional Transfer**
  - Pattern → Gene translation
  - Gene → Pattern propagation
1. **Hybrid Optimization**
  - Network-influenced selection
  - Genetic-influenced propagation

### Action: 3nl

Run 3NL recursive meta-evolution:

Based on `--level`:

**Level 1**: Component Evolution

- Evolve agents, commands, workflows, patterns
- Standard genetic operations
- Direct capability improvement

**Level 2**: Evolution of Evolution

- Optimize genetic algorithm parameters
- Evolve mycelial network topology
- Auto-tune feedback loops

**Level 3**: Meta-Meta-Evolution

- Optimize L2 parameters
- Evolve convergence strategies
- Self-modify orchestration logic

### Output Requirements

1. **Always provide clear status feedback**
1. **Update dashboard after operations**
1. **Log actions for audit trail**
1. **Report metrics changes**
1. **Recommend next steps**

## Related Documentation

- `.aiad/meta-evolution/config.yaml`
- `.aiad/meta-evolution/dashboard.md`
- `.aiad/meta-evolution/3nl-recursive-orchestrator.md`
- `.aiad/meta-evolution/emergence-to-genetics-pipeline.md`
- `.aiad/meta-evolution/intelligence-amplification-engine.md`
- `.aiad/meta-evolution/bidirectional-feedback-network.md`
- `.aiad/meta-evolution/mycelial-mendel-fusion.md`
- `.aiad/meta-evolution/agent-genealogy.md`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
