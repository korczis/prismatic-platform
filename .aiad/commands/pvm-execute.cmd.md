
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

**MANDATORY FIRST ACTION** (binding for `/pvm-execute`):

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


# /pvm-execute - Execute PVM Programs

**Command**: `/pvm-execute`
**Agent**: `pvm-executor`
**Domain**: Execution
**Version**: 1.0.0
**Created**: 2025-11-19

## Command Specification

```yaml
command-spec:
  name: "pvm-execute"
  description: "Execute compiled PVM programs with high performance, fault tolerance, and real-time monitoring"
  agent: "pvm-executor"
  domain: "execution"
  version: "1.0.0"

  # Command Parameters
  parameters:
    - name: "program"
      type: "file_path"
      required: true
      description: "Path to compiled PVM program file"
      validation: "must_exist"

    - name: "mode"
      type: "enum"
      required: false
      default: "parallel"
      values: ["sequential", "parallel"]
      description: "Execution mode for performance optimization"

    - name: "optimization"
      type: "enum"
      required: false
      default: "aggressive"
      values: ["none", "basic", "aggressive"]
      description: "Runtime optimization level"

    - name: "trace"
      type: "boolean"
      required: false
      default: false
      description: "Enable execution tracing for debugging"

    - name: "profile"
      type: "boolean"
      required: false
      default: false
      description: "Enable performance profiling"

    - name: "output"
      type: "string"
      required: false
      description: "Output file for execution results"

  # Performance Characteristics (STEROIDS MODE)
  performance:
    instruction_dispatch: "<1μs"
    throughput: ">100k ops/sec"
    parallel_speedup: "5-10x"
    fault_recovery: "<10ms"

  # Execution Options
  execution_options:
    fault_tolerance: true
    checkpoint_frequency: 100
    memory_pooling: true
    branch_prediction: true

  # Integration Points
  integrations:
    - "pvm-tracer"                    # Real-time tracing
    - "ir-pvm-profiler"              # Performance monitoring
    - "mycelium-orchestrator"         # Multi-agent coordination

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

### Basic Execution
```bash
/pvm-execute program.pvm
```

### High-Performance Execution
```bash
/pvm-execute program.pvm --mode parallel --optimization aggressive --profile
```

### Debug Execution with Tracing
```bash
/pvm-execute program.pvm --trace --output results.json
```

## Command Arguments

### Required Arguments
- **`<program>`**: Path to compiled PVM program

### Optional Flags
- **`--mode <type>`**: Execution mode (sequential, parallel)
- **`--optimization <level>`**: Optimization level (none, basic, aggressive)
- **`--trace`**: Enable execution tracing
- **`--profile`**: Enable performance profiling
- **`--output <path>`**: Output file path
- **`--no-fault-tolerance`**: Disable fault tolerance
- **`--checkpoints <n>`**: Checkpoint frequency (default: 100)

## Execution Modes

### Sequential Mode
- **Use Case**: Debugging, small programs
- **Performance**: Baseline (1x)
- **Memory**: Minimal usage
- **Features**: Full tracing support

### Parallel Mode (Default)
- **Use Case**: Production workloads
- **Performance**: 5-10x speedup
- **Memory**: Optimized pooling
- **Features**: Automatic parallelization

## Performance Optimizations

### Steroids Mode (Automatic)
```yaml
optimizations:
  instruction_dispatch_table: true   # O(1) operation lookup
  memory_pooling: true               # Pre-allocated memory pools
  branch_prediction: true            # Optimize hot paths
  fault_tolerance: true              # <10ms recovery time
```

## Success Criteria

- ✅ **Execution Success**: Program completes without errors
- ✅ **Performance**: Meets throughput and latency targets
- ✅ **Reliability**: Fault tolerance and recovery work correctly
- ✅ **Monitoring**: Accurate metrics and tracing data

---

**Command Status**: ✅ **PRODUCTION READY**
**Integration**: ✅ **AIAD COMPATIBLE**
**Performance**: 🚀 **STEROIDS ENABLED**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
